/*Functions*/
/* verbatim from functions.sas: PROC FCMP definitions for quarter_add, semiyear_add, month_add */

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


/*add semi-year*/
proc fcmp outlib=work.myfuncs.lionshares;
			function semiyear_add(yyyyhh,x);
				myear = int(yyyyhh/100);
				mhalf = mod(yyyyhh,10);
				years = floor(x/2);
				halves = (x - 2 * years);
				if mhalf + halves > 2 then result = (myear + years + 1)*100 + (mhalf + halves - 2);
				else result = (myear + years)*100+(mhalf + halves);
			return(result);
			endsub;
run;
quit;

options cmplib=work.myfuncs;

/*add month*/

proc fcmp outlib=work.myfuncs.lionshares;
			function month_add(yyyymm,x);
				myear = int(yyyymm/100);
				mmonth = mod(yyyymm,100);
				years = floor(x/12);
				months = (x - 12 * years);
				if mmonth + months > 12 then result = (myear + years + 1)*100 + (mmonth + months - 12);
				else result = (myear + years)*100+(mmonth + months);
			return(result);
			endsub;
run;
quit;

/* jenner-check addition: functions.sas is a PROC FCMP library with no caller in the
   repo -- Step1A_institution_holdings.sas calls quarter_add(&eqtr,-&n2) inline (see
   its roll-forward-missing-reports section) to test whether a filer's most recent
   13F report is recent enough to roll forward. This caller exercises all three
   period-arithmetic functions the repo defines, including that exact usage. */
data period_arithmetic_check;
	length label $32;

	/* mirrors Step1A_institution_holdings.sas: quarter_add(&eqtr,-&n2), n2=3 quarters back */
	label = 'quarter_add(202501,-3)';  q_in = 202501; x_in = -3;  q_out = quarter_add(202501,-3);  output;

	label = 'quarter_add(202404,2) rollover'; q_in = 202404; x_in = 2; q_out = quarter_add(202404,2); output;

	label = 'semiyear_add(202502,1) rollover'; q_in = 202502; x_in = 1; q_out = semiyear_add(202502,1); output;
	label = 'semiyear_add(202401,1)';          q_in = 202401; x_in = 1; q_out = semiyear_add(202401,1); output;

	label = 'month_add(202412,1) rollover'; q_in = 202412; x_in = 1; q_out = month_add(202412,1); output;
	label = 'month_add(202503,7)';          q_in = 202503; x_in = 7; q_out = month_add(202503,7);  output;

	keep label q_in x_in q_out;
run;

proc print data=period_arithmetic_check noobs;
	title 'functions.sas: quarter_add / semiyear_add / month_add roll-forward checks';
run;
