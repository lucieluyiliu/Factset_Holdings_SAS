/* Adapted from Step1C_fund_characteristics.sas: the fund-level HHI and active-share
   calculations (sections #4 and #5). Their originals compute fund_weight from
   fswork.v1_holdingsmf/fswork.fund_aum/fswork.sec_mktcap (a FactSet-licensed
   library this bundle can't reach), so we mock a small fund_weight table with the
   same columns (factset_fund_id, fsym_id, quarter, weight, mktweight) their SQL
   selects from, and keep the two PROC SQL aggregations byte-for-byte identical to
   Step1C's fswork.fund_hhi / fswork.fund_activeness statements. */

data fund_weight;
	length factset_fund_id $8 fsym_id $8;
	input factset_fund_id $ fsym_id $ quarter weight mktweight;
	datalines;
FD00001A AAPL001-S 202501 0.28 0.19
FD00001A MSFT001-S 202501 0.22 0.17
FD00001A NVDA001-S 202501 0.20 0.06
FD00001A AMZN001-S 202501 0.15 0.05
FD00001A GOOG001-S 202501 0.15 0.04
FD00002B AAPL001-S 202501 0.19 0.19
FD00002B MSFT001-S 202501 0.17 0.17
FD00002B NVDA001-S 202501 0.06 0.06
FD00002B AMZN001-S 202501 0.05 0.05
FD00002B GOOG001-S 202501 0.53 0.04
FD00001A AAPL001-S 202502 0.30 0.20
FD00001A MSFT001-S 202502 0.25 0.18
FD00001A NVDA001-S 202502 0.20 0.07
FD00001A AMZN001-S 202502 0.15 0.05
FD00001A GOOG001-S 202502 0.10 0.03
;
run;

/*#4. HHI index of all funds -- verbatim from Step1C_fund_characteristics.sas*/
proc sql;
create table fund_hhi as
select quarter, factset_fund_id, sum(weight**2) as hhi
from fund_weight
group by quarter, factset_fund_id;
quit;

/*#5. Activeness of all institutions -- verbatim from Step1C_fund_characteristics.sas*/
proc sql;
create table fund_activeness as
select  quarter,factset_fund_id, sum(abs(weight-mktweight))/2 as activeshare
from fund_weight a
group by quarter,factset_fund_id;
quit;

proc sql;
create table fund_characteristics as
select a.factset_fund_id, a.quarter, a.hhi, b.activeshare
from fund_hhi a, fund_activeness b
where a.factset_fund_id=b.factset_fund_id and a.quarter=b.quarter
order by factset_fund_id, quarter;
quit;

proc print data=fund_characteristics noobs; title 'Fund HHI and active share (Step1C_fund_characteristics.sas #4/#5)'; run;
