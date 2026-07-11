/* Adapted from Step3_flows.sas (section "Add investor history", lines 66-94):
   tracks how many consecutive quarters an institution has reported holdings,
   resetting the run whenever a quarter is skipped. Their original reads
   n_now (built from fswork.v1_holdingsall / fswork.own_basic, FactSet-licensed
   libraries this bundle can't reach), so we mock a small investor-quarter table
   with the same key columns (factset_entity_id, quarter) their PROC SORT+DATA
   step operates on. The retain/first.-group logic and the quarter_add continuity
   test are copied verbatim from Step3_flows.sas -- functions.sas is %include'd
   for quarter_add exactly as the original script does. */

proc fcmp outlib=work.myfuncs.lionshares;
			function quarter_add(q,x);
				myear = int(q/100);
				mquarter = mod(q,10);
				years = floor(x/4);
				quarters = (x - 4 * years);
				if mquarter + quarters > 4 then result = (myear + years + 1)*100 + (mquarter + quarters - 4);
				else result = (myear + years)*100+(mquarter + quarters);
			return(result);
			endsub;
	run;
quit;
options cmplib=work.myfuncs;

data n_now;
	length factset_entity_id $8;
	input factset_entity_id $ fsym_id $ quarter n;
	datalines;
05K2VT-E AAPL001-S 202401 1000
05K2VT-E MSFT001-S 202401 500
05K2VT-E AAPL001-S 202402 1050
05K2VT-E MSFT001-S 202402 500
05K2VT-E AAPL001-S 202403 1100
05K2VT-E AAPL001-S 202501 1500
0010VG-E AAPL001-S 202404 200
0010VG-E AAPL001-S 202501 210
0010VG-E AAPL001-S 202502 220
;
run;

/*Unique investor-quarter -- verbatim from Step3_flows.sas*/
proc sort data=n_now
          out=inv_qtr nodupkey;
    by factset_entity_id quarter;
run;

/*investor history length, at least one year of history to compute flow or not necessary?*/
/* verbatim from Step3_flows.sas */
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

proc print data=inst_hist_q noobs; title 'Investor-quarter consecutive-history length (Step3_flows.sas)'; run;
