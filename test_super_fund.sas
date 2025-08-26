proc sql;
create table australian_super as 
select *
from fswork.inst_country_weight
where factset_entity_id='06PKY7-E'
order by quarter, sec_country;

proc sql;
create table australian_super_holding as 
select *
from fswork.v1_holdingsall_aug
where factset_entity_id='06PKY7-E'
and sec_country='AU';

proc sql; 
create table australian_super_info as 
select *
from factset.edm_standard_entity where factset_entity_id='06PKY7-E';

proc sql; 
select distinct sec_country 
from fswork.v1_holdingsall_aug
where factset_entity_id='06PKY7-E';


proc sql;
create table super as 
select *
from factset.edm_standard_entity
where upcase(entity_proper_name) contains 'SUPER'
and iso_country='AU';

proc sql; 
select * from super where upcase(entity_proper_name) contains 'UNISUPER';

proc sql; 
create table unisuper_countries as 
select unique(sec_country)
from fswork.v1_holdingsall_aug
where factset_entity_id in ('05K3RH-E','0B5RK7-E');

proc sql; 
create table unisuper_countries_weight as 
select *
from fswork.inst_country_weight
where factset_entity_id in ('05K3RH-E','0B5RK7-E')
order by quarter, sec_country;

