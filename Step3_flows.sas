/*This script calculates quarter investor-country flow using FactSet holdings at */
/*both the institutional level and the fund level*/

/*Author: Lucie Lu, lucie.lu@unimelb.edu.au*/

%include 'D:/Dropbox/factset_holdings/auxiliaries2024.sas';
%include 'D:/Dropbox/factset_holdings/functions.sas';


/*A. FactSet institutional level flows*/

/*Temporary table that adds security location*/
proc sql;
create table n_now as 
select a.factset_entity_id, a.fsym_id, a.quarter, a.adj_holding as n, a.adj_price as p, b.iso_country
from fswork.v1_holdingsall a, fswork.own_basic b 
where a.fsym_id=b.fsym_id
order by factset_entity_id, fsym_id, quarter;

/*Previous quarter holding*/
proc sql;
create table n_prev as 
select factset_entity_id, fsym_id, 
quarter as quarter_lag, quarter_add(quarter, 1) as quarter, n as n_lag, iso_country
from n_now;

/*Previous quarter-end price from the full price table to accomondate new addition*/
proc sql; 
create table p_prev as 
select fsym_id, adj_price as p_lag, year(price_date)*100+qtr(price_date) as quarter_lag,
quarter_add(calculated quarter_lag, 1) as quarter
from factset.own_sec_prices_eq
where month(price_date) in (3, 6, 9, 12); 

proc sql;
create table holdings_union as
select 
    coalesce(a.factset_entity_id,b.factset_entity_id) as factset_entity_id,
    coalesce(a.fsym_id,b.fsym_id)                     as fsym_id,
    coalesce(a.quarter,b.quarter)                     as quarter,
    /* firm country: prefer current, else lag */
    coalesce(a.iso_country,b.iso_country)             as iso_country,
    a.n                                                as n,
    b.n_lag                                            as n_lag
from n_now a
full join n_prev b
  on a.factset_entity_id=b.factset_entity_id
 and a.fsym_id=b.fsym_id
 and a.quarter=b.quarter;
quit;


proc sql;
create table fswork.inst_ctry_flow as 
select u.factset_entity_id,
       u.quarter,
       u.iso_country,
       sum(c.p_lag * (coalesce(u.n,0) - coalesce(u.n_lag,0))) as flow_num,
       sum(c.p_lag *  coalesce(u.n_lag,0))                    as aum_lag
from holdings_union u
left join p_prev c
  on u.fsym_id=c.fsym_id
 and u.quarter=c.quarter
group by u.factset_entity_id, u.quarter, u.iso_country;
quit;




/*Add investor history*/

/*Unique investor-quarter*/
proc sort data=n_now
          out=inv_qtr nodupkey;
    by factset_entity_id quarter;
run;

/*investor history length, at least one year of history to compute flow or not necessary?*/
data inst_hist_q;
    set inv_qtr;
    by factset_entity_id quarter;

    retain len_hist prev_q;

    if first.factset_entity_id then do;
        len_hist = 1;
        prev_q   = quarter;
    end;
    else do;
        /* check if quarter is consecutive */
        if quarter = quarter_add(prev_q, 1) then
            len_hist + 1;
        else
            len_hist = 1;

        prev_q = quarter;
    end;
run;


proc sql;
create table fswork.inst_ctry_flow as
select f.*, h.len_hist
from fswork.inst_ctry_flow f
left join inst_hist_q h
  on f.factset_entity_id = h.factset_entity_id
 and f.quarter = h.quarter;
quit;


data fswork.inst_ctry_flow;
    set fswork.inst_ctry_flow;
    if aum_lag > 0 then flow = flow_num / aum_lag;
    else flow = .;
run;

proc univariate data=fswork.inst_ctry_flow;
var flow;
where len_hist>4;
histogram;
run;

/*Add investor country to flow table*/
proc sql;
create table fswork.inst_ctry_flow as 
select a.*, b.iso_country as inst_country
from fswork.inst_ctry_flow a, factset.edm_standard_entity b
where a.factset_entity_id=b.factset_entity_id;

/*short history does not entirely explain large flow*/
proc sql; 
create table china_us as select *
from fswork.inst_ctry_flow 
where iso_country='US' and inst_country='CN'
order by quarter;

/*some really large swings here*/
proc sql;
create table test as 
select a.*, b.entity_proper_name
from fswork.inst_ctry_flow a, factset.edm_standard_entity b 
where a.factset_entity_id='05QPVM-E'
and a.factset_entity_id=b.factset_entity_id
and a.iso_country='US'
order by quarter;

proc sql;
create table testmf as 
select *
from fswork.v2_holdingsmf
where factset_entity_id='05QPVM-E';

/*unique institution-destination country by quarter*/
proc sql; 
create table inst_qtr_iso as 
select distinct a.factset_entity_id, quarter, b.iso_country as sec_country, c.iso_country as inst_country
from fswork.v1_holdingsall a, fswork.own_basic b, factset.edm_standard_entity c 
where adj_holding is not null
and a.fsym_id=b.fsym_id
and a.factset_entity_id=c.factset_entity_id;

/*How many Chinese institutions per quarter*/
proc sql;
create table n_cn_inst as 
select quarter, count(*) as n_cn
from inst_qtr_iso
where inst_country='CN'
/*and sec_country='US'*/
group by quarter
order by quarter;


/*How many Chinese institutions investing in US by quarter*/
proc sql;
create table n_cn_us_inst as 
select quarter, count(distinct factset_entity_id) as n_cn
from inst_qtr_iso
where inst_country='CN'
and sec_country='US'
group by quarter
order by quarter;

/*List of Chinese factset entities with US investment*/
proc sql;
create table cn_us_inst_list as 
select distinct b.factset_entity_id, entity_proper_name, entity_sub_type
from inst_qtr_iso a, factset.edm_standard_entity b 
where inst_country='CN'
and sec_country='US'
and a.factset_entity_id=b.factset_entity_id;

proc export data= fswork.inst_ctry_flow
    outfile= 'D:\Dropbox\News-based Geoeconomic Risk\Economic outcomes\Data\inst_ctry_flow.csv'
replace;run;


/*Snapshot 2018, large outlow due to Hainan airline investment subsidiary only has 2017 holdings*/
proc sql;
create table inst_flow_2018 as 
select a.*, b.entity_proper_name 
from fswork.inst_ctry_flow a, factset.edm_standard_entity b 
where inst_country='CN'
and a.iso_country='US'
and a.factset_entity_id=b.factset_entity_id
and floor(quarter/100)=2018
order by  quarter, aum_lag desc;


/*B. Fund level flows*/

proc sql;
create table n_now as 
select a.factset_fund_id, a.fsym_id, a.quarter, a.adj_holding as n, a.adj_price as p, b.iso_country
from fswork.v1_holdingsmf a, fswork.own_basic b 
where a.fsym_id=b.fsym_id
order by factset_fund_id, fsym_id, quarter;

/*Previous quarter holding*/
proc sql;
create table n_prev as 
select factset_fund_id, fsym_id, 
quarter as quarter_lag, quarter_add(quarter, 1) as quarter, n as n_lag, iso_country
from n_now;

proc sql;
create table holdings_union as
select 
    coalesce(a.factset_fund_id, b.factset_fund_id) as factset_fund_id,
    coalesce(a.fsym_id,b.fsym_id)                     as fsym_id,
    coalesce(a.quarter,b.quarter)                     as quarter,
    /* firm country: prefer current, else lag */
    coalesce(a.iso_country,b.iso_country)             as iso_country,
    a.n                                                as n,
    b.n_lag                                            as n_lag
from n_now a
full join n_prev b
  on a.factset_fund_id=b.factset_fund_id
 and a.fsym_id=b.fsym_id
 and a.quarter=b.quarter;
quit;

proc sql;
create table fswork.fund_ctry_flow as 
select u.factset_fund_id,
       u.quarter,
       u.iso_country,
       sum(c.p_lag * (coalesce(u.n,0) - coalesce(u.n_lag,0))) as flow_num,
       sum(c.p_lag *  coalesce(u.n_lag,0))                    as aum_lag
from holdings_union u
left join p_prev c
  on u.fsym_id=c.fsym_id
 and u.quarter=c.quarter
group by u.factset_fund_id, u.quarter, u.iso_country;
quit;

/*Add investor history*/

/*Unique investor-quarter*/
proc sort data=n_now
          out=inv_qtr nodupkey;
    by factset_fund_id quarter;
run;

/*investor history length*/
data fund_hist_q;
    set inv_qtr;
    by factset_fund_id quarter;

    retain len_hist prev_q;

    if first.factset_fund_id then do;
        len_hist = 1;
        prev_q   = quarter;
    end;
    else do;
        /* check if quarter is consecutive */
        if quarter = quarter_add(prev_q, 1) then
            len_hist + 1;
        else
            len_hist = 1;

        prev_q = quarter;
    end;
run;


proc sql;
create table fswork.fund_ctry_flow as
select f.*, h.len_hist
from fswork.fund_ctry_flow f
left join fund_hist_q h
  on f.factset_fund_id = h.factset_fund_id
 and f.quarter = h.quarter;
quit;



data fswork.fund_ctry_flow;
    set fswork.fund_ctry_flow;
    if aum_lag > 0 then flow = flow_num / aum_lag;
    else flow = .;
run;

proc univariate data=fswork.fund_ctry_flow;
var flow;
where len_hist>4;
histogram;
run;

/*Add investor country to flow table, should use fund domicile to calculate investor level flow.*/

proc sql;
create table fswork.fund_ctry_flow as 
select a.*, b.fund_iso, b.entity_iso
from fswork.fund_ctry_flow a, fswork.funds b
where a.factset_fund_id=b.factset_fund_id;

proc sql;
select sum(entity_iso ne fund_iso)/sum(1) from fswork.fund_ctry_flow;


proc export data= fswork.fund_ctry_flow
    outfile= 'D:\Dropbox\News-based Geoeconomic Risk\Economic outcomes\Data\fund_ctry_flow.csv'
replace;run;


/*How many Chinese funds investing in US by quarter*/
proc sql; 
create table fund_qtr_iso as 
select distinct a.factset_fund_id, quarter, b.iso_country as sec_country, c.fund_iso
from fswork.v1_holdingsmf a, fswork.own_basic b, fswork.funds c 
where adj_holding is not null
and a.fsym_id=b.fsym_id
and a.factset_fund_id=c.factset_fund_id;

proc sql; select min(quarter)
from fund_qtr_iso
where sec_country='US'
and fund_iso='CN';


/*Earliest Chinese fund to invest in U.S. is 200804 */
proc sql;
create table n_cn_us_fund as 
select quarter, count(distinct a.factset_fund_id) as n_cn
from fund_qtr_iso 
where fund_iso='CN'
and sec_country='US'
group by quarter
order by quarter;

proc sql; 
create table cn_us_funds as 
select quarter, b.fund_name, b.entity_name, b.parent_name, b.entity_iso, fund_type
from fund_qtr_iso a, fswork.funds b
where a.factset_fund_id=b.factset_fund_id
and b.fund_iso='CN'
and sec_country='US'
order by quarter;

proc sql;
create table cn_us_fund_list as 
select distinct b.fund_name, b.entity_name, b.parent_name, b.entity_iso, fund_type
from fund_qtr_iso a, fswork.funds b
where a.factset_fund_id=b.factset_fund_id
and b.fund_iso='CN'
and sec_country='US';

proc sql;
create table cn_fund_list as 
select distinct b.fund_name, b.entity_name, b.parent_name, b.entity_iso, fund_type
from fund_qtr_iso a, fswork.funds b
where a.factset_fund_id=b.factset_fund_id
and b.fund_iso='CN'
and sec_country ne 'CN';

proc export data= cn_us_fund_list
    outfile= 'D:\Dropbox\News-based Geoeconomic Risk\Economic outcomes\Data\cn_us_fund_list.csv'
replace;run;



/*How much difference does incorporation vs entity make*/

/*Almost all funds incorporated in CN has Chinese entity*/
/*A lot of funds that have Chinese entity however, are not incorporated in China */
proc sql; 
select sum(fund_iso='CN') as n_fund_cn,  sum(entity_iso='CN') as n_entity_cn,
sum(fund_iso='CN'and entity_iso ne 'CN')/sum(fund_iso='CN') as prop_fund_entity_not_cn,
sum(fund_iso ne 'CN'and entity_iso = 'CN')/sum(fund_iso='CN') as prop_entity_fund_not_cn
from fswork.funds;


proc sql;
create table fund_entity_not_cn as 
select *
from fswork.funds 
where fund_iso='CN' and entity_iso ne 'CN';

proc sql;
create table entity_fund_not_cn as 
select *
from fswork.funds
where fund_iso ne 'CN' and entity_iso ='CN';


/*C. 13F entity flows*/

/*Temporary table that adds security location*/
proc sql;
create table n_now as 
select a.factset_entity_id, a.fsym_id, a.quarter, a.adj_holding as n, a.adj_price as p, b.iso_country
from fswork.v1_holdings13f a, fswork.own_basic b 
where a.fsym_id=b.fsym_id
order by factset_entity_id, fsym_id, quarter;

/*Previous quarter holding*/
proc sql;
create table n_prev as 
select factset_entity_id, fsym_id, 
quarter as quarter_lag, quarter_add(quarter, 1) as quarter, n as n_lag, iso_country
from n_now;

proc sql;
create table holdings_union as
select 
    coalesce(a.factset_entity_id,b.factset_entity_id) as factset_entity_id,
    coalesce(a.fsym_id,b.fsym_id)                     as fsym_id,
    coalesce(a.quarter,b.quarter)                     as quarter,
    /* firm country: prefer current, else lag */
    coalesce(a.iso_country,b.iso_country)             as iso_country,
    a.n                                                as n,
    b.n_lag                                            as n_lag
from n_now a
full join n_prev b
  on a.factset_entity_id=b.factset_entity_id
 and a.fsym_id=b.fsym_id
 and a.quarter=b.quarter;
quit;

proc sql; select unique(iso_country) from holdings_union;

proc sql;
create table fswork.inst13f_ctry_flow as 
select u.factset_entity_id,
       u.quarter,
       u.iso_country,
       sum(c.p_lag * (coalesce(u.n,0) - coalesce(u.n_lag,0))) as flow_num,
       sum(c.p_lag *  coalesce(u.n_lag,0))                    as aum_lag
from holdings_union u
left join p_prev c
  on u.fsym_id=c.fsym_id
 and u.quarter=c.quarter
group by u.factset_entity_id, u.quarter, u.iso_country;
quit;

/*Add investor history*/

/*Unique investor-quarter*/
proc sort data=n_now
          out=inv_qtr nodupkey;
    by factset_entity_id quarter;
run;

/*investor history length*/
data inst_hist_q;
    set inv_qtr;
    by factset_entity_id quarter;

    retain len_hist prev_q;

    if first.factset_entity_id then do;
        len_hist = 1;
        prev_q   = quarter;
    end;
    else do;
        /* check if quarter is consecutive */
        if quarter = quarter_add(prev_q, 1) then
            len_hist + 1;
        else
            len_hist = 1;

        prev_q = quarter;
    end;
run;


proc sql;
create table fswork.inst13f_ctry_flow as
select f.*, h.len_hist
from fswork.inst13f_ctry_flow f
left join inst_hist_q h
  on f.factset_entity_id = h.factset_entity_id
 and f.quarter = h.quarter;
quit;


data fswork.inst13f_ctry_flow;
    set fswork.inst13f_ctry_flow;
    if aum_lag > 0 then flow = flow_num / aum_lag;
    else flow = .;
run;

proc univariate data=fswork.inst13f_ctry_flow;
var flow;
where len_hist>4;
histogram;
run;

/*Add investor country to flow table*/
proc sql;
create table fswork.inst13f_ctry_flow as 
select a.*, b.iso_country as inst_country
from fswork.inst13f_ctry_flow a, factset.edm_standard_entity b
where a.factset_entity_id=b.factset_entity_id;

/*Much fewer than at the entity level*/
proc sql; 
create table china_us13f as select *
from fswork.inst13f_ctry_flow 
where iso_country='US' and inst_country='CN'
order by quarter;

/*unique institution-destination country by quarter*/
proc sql; 
create table inst13f_qtr_iso as 
select distinct a.factset_entity_id, quarter, b.iso_country as sec_country, c.iso_country as inst_country
from fswork.v1_holdings13f a, fswork.own_basic b, factset.edm_standard_entity c 
where adj_holding is not null
and a.fsym_id=b.fsym_id
and a.factset_entity_id=c.factset_entity_id;

/*How many Chinese institutions per quarter*/
proc sql;
create table n_cn_inst13f as 
select quarter, count(*) as n_cn
from inst13f_qtr_iso
where inst_country='CN'
/*and sec_country='US'*/
group by quarter
order by quarter;


/*How many Chinese institutions investing in US by quarter, why is this smaller than above?*/
proc sql;
create table n_cn_us_inst13f as 
select quarter, count(distinct factset_entity_id) as n_cn
from inst13f_qtr_iso
where inst_country='CN'
and sec_country='US'
group by quarter
order by quarter;

/*13F CN institutions*/
proc sql;
create table inst13f_cn as 
select distinct a.factset_entity_id, entity_proper_name
from inst13f_qtr_iso a, factset.edm_standard_entity b 
where a.factset_entity_id=b.factset_entity_id
and quarter=202404
and inst_country='CN';

proc sql;
create table inst13f_cn_us as 
select distinct a.factset_entity_id, entity_proper_name
from inst13f_qtr_iso a, factset.edm_standard_entity b 
where a.factset_entity_id=b.factset_entity_id
and quarter=202404
and inst_country='CN'
and sec_country='US';


proc sql;
create table inst13f_cn_nous as 
select *
from inst13f_cn
where factset_entity_id not in (select factset_entity_id from inst13f_cn_us);

proc sql; 
create table check_alibaba as 
select a.*, b.security_name, b.entity_proper_name
from fswork.v1_holdings13f a, fswork.own_basic b
where a.factset_entity_id='06ZPRF-E'
and a.fsym_id=b.fsym_id
and quarter=202404;


proc sql;
create table cn_us_inst13f as
select quarter, a.factset_entity_id, b.entity_proper_name
from inst13f_qtr_iso a, factset.edm_standard_entity b
where inst_country='CN'
and sec_country='US'
and a.factset_entity_id=b.factset_entity_id
group by quarter
order by quarter;


proc export data= fswork.inst13f_ctry_flow
    outfile= 'D:\Dropbox\News-based Geoeconomic Risk\Economic outcomes\Data\inst13f_ctry_flow.csv'
replace;run;

