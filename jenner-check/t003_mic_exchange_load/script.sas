/* Adapted from Step1A_institution_holdings.sas: the mic_exchange load step.
   Their original reads 'D:/factset_holdings/mic_exchange.csv' via INFILE; here
   the same INPUT/INFORMAT/FORMAT statements read a 25-row sample of the actual
   mic_exchange.csv this repo ships at its root, inlined as DATALINES so the
   bundle is self-contained (no external file, no upload beyond script text). */
data mic_exchange;
informat ISO $2. ;
informat MIC_EXCHANGE_CODE $6.;
format ISO $2. ;
format MIC_EXCHANGE_CODE $6.;
input
ISO$
MIC_EXCHANGE_CODE$;
datalines;
DE CGEE
SG SMEX
US NFSD
GR AAPA
UA XPRI
GB RBCT
GB TSRE
GB CHIO
FR MLES
GB NEXD
HU RBHU
GB EQSL
FR ALXP
GB RBSX
DK SNSI
RU SPIM
AU ASXV
NL FLTR
US AATS
ES XDPA
GB IPXW
DE CBKA
TW ROCO
CA CAND
GB TSFI
;
run;

/* jenner-check addition: exercise mic_exchange the way Step1A does downstream --
   it's joined against a securities table on mic_exchange_code to attach an
   exchange-listing ISO to each security (see Step1A's equity_secs table). We
   mock a small securities table with the same join key and shape. */
data securities_sample;
	length fsym_id $8 issue_type $2 mic_exchange_code $6;
	input fsym_id $ issue_type $ mic_exchange_code $;
	datalines;
NFSD001-S EQ NFSD
AATS001-S EQ AATS
CGEE001-S EQ CGEE
ASXV001-S EQ ASXV
CAND001-S EQ CAND
ZZZZ999-S EQ ZZZZ
;
run;

proc sql;
create table equity_secs_sample as
select t1.fsym_id, t1.issue_type, t2.iso as ex_country, t1.mic_exchange_code
from securities_sample t1, mic_exchange t2
where t1.mic_exchange_code = t2.mic_exchange_code;
quit;

proc print data=mic_exchange(obs=10) noobs; title 'mic_exchange.csv sample (mic_exchange.csv, this repo)'; run;
proc print data=equity_secs_sample noobs; title 'securities joined to exchange country via mic_exchange (Step1A_institution_holdings.sas pattern)'; run;
