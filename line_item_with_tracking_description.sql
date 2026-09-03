--exec ng_get_acct_summ @pi_practice_id='0001', @pi_guar_type='P', @pi_guar_id='B895145B-E566-46DB-8DD8-884BBAF933E1', 
-- @pi_acct_id='267A1751-D382-4435-B512-D93D6221235C', @pi_provider_id='', @pi_location_id='', @pi_payer_id='', 
-- @pi_enc_status='', @pi_start_date='', @pi_end_date='', @pi_patient_due='', @pi_tracking_desc='', @pi_unapplied_pmts_only_ind='N'

 
declare @pi_practice_id char(4)   
declare @pi_guar_type  char(1)  
declare @pi_guar_id  char(36)  
declare @pi_acct_id  char(36)  
declare @pi_provider_id varchar(4000)  
declare @pi_location_id varchar(4000)  
declare @pi_payer_id  char(36)  
declare @pi_enc_status  varchar(40)   
declare @pi_start_date  char(8) 
declare @pi_end_date  char(8)  
declare @pi_patient_due varchar(18)  
declare @pi_tracking_desc varchar(80) 
declare  @pi_unapplied_pmts_only_ind char(1) 
declare @source_type char(1)  
  
--Create temp table to store all data for final select  
BEGIN  
  
 CREATE TABLE #tmpAcctSumm (  
  line_type  char(1),  
  source_id  char(36),  
  source_type  char(1),  
  trans_id  char(36),  
  enc_status  char(1),  
  budget_ind  char(1),  
  source_date  datetime,  
  source_nbr  numeric(12),  
  source_name  varchar(121),  
  source_desc  varchar(40),  
  chg_amt   money,  
  pay_amt   money,  
  adj_amt   money,  
  line_item_bal money,  
  tracking_desc varchar(80),  
  eob_exists_ind  char(1) )  
  
END  
  
  
DECLARE @sAllSQL  VARCHAR(4000)  
DECLARE @sChargeSQL VARCHAR(45)  
DECLARE @sTransSQL VARCHAR(4000)  
DECLARE @sSQL VARCHAR(8000)  
  
SET @sAllSQL = ''  
SET @sChargeSQL = ''  
SET @sTransSQL = ''  
  
  
IF @pi_provider_id <> '' BEGIN SET @sAllSQL = ' AND v.rendering_provider_id ' + @pi_provider_id + ' ' END  
IF @pi_location_id <> '' BEGIN SET @sAllSQL = @sAllSQL + ' AND v.location_id ' + @pi_location_id + ' ' END  
IF @pi_payer_id <> '' BEGIN SET @sAllSQL = @sAllSQL + ' AND v.cob1_payer_id = ''' + @pi_payer_id + ''' ' END  
IF @pi_enc_status <> '' BEGIN SET @sAllSQL = @sAllSQL + ' AND v.enc_status ' + @pi_enc_status + ' ' END  
IF @pi_start_date <> '' BEGIN SET @sAllSQL = @sAllSQL + ' AND v.billable_timestamp >= ''' + @pi_start_date + ''' ' END  
IF @pi_end_date <> '' BEGIN SET @sAllSQL = @sAllSQL + ' AND v.billable_timestamp <= ''' + @pi_end_date + ''' ' END  
IF @pi_patient_due <> '' BEGIN SET @sChargeSQL = ' HAVING SUM(c.pat_amt) ' + @pi_patient_due END  
IF @pi_tracking_desc <> ''   
BEGIN   
 SET @pi_tracking_desc = replace(@pi_tracking_desc,'''','''''')  
 SET @sTransSQL = ' and t.tracking_desc_40 like ''%' + @pi_tracking_desc + '%'''   
END  
  
  
--Get the data for the temp table  
BEGIN  
 set @source_type = 'V'  
    set @sSQL= 'INSERT INTO #tmpAcctSumm (line_type, source_id, source_type, trans_id, enc_status, budget_ind, source_date, source_nbr, source_name, source_desc, chg_amt, pay_amt, adj_amt, line_item_bal, tracking_desc, eob_exists_ind)' +  
   ' SELECT ''E'' line_type, v.enc_id source_id, ''V'' source_type, NULL trans_id, v.enc_status enc_status, null budget_ind, v.billable_timestamp source_date, ' +  
   ' v.enc_nbr source_nbr, rtrim(p.first_name) + '' '' + rtrim(p.last_name) + '' ''+ CASE WHEN ISNULL (nickname, '''') =  ''''  THEN '''' ELSE + ''('' + (p.nickname) + '')'' END  source_name , ''Encounter'' source_desc, ' +  
   ' sum(isnull(amt,0)) chg_amt, null pay_amt, null adj_amt, ' +  
   ' sum(isnull(cob1_amt,0)) + sum(isnull(cob2_amt,0)) + sum(isnull(cob3_amt,0)) + sum(isnull(pat_amt,0)) line_item_bal, ' +  
   ' null tracking_desc, ''N'' eob_exists_ind ' +  
   'FROM patient_encounter v ' +  
   ' left join charges c on (v.practice_id = c.practice_id  AND v.person_id = c.person_id AND (v.enc_id = c.source_id AND c.source_type = '''+@source_type+''')) '+  
   ' join person p on (p.person_id = v.person_id) '+  
       'WHERE v.practice_id = ''' + @pi_practice_id + ''' ' + ' AND v.guar_type = ''' + @pi_guar_type + ''' ' +  
               ' AND v.guar_id = ''' + @pi_guar_id + ''' ' +' AND v.billable_ind = ''Y'' ' + @sAllSQL +  
   'GROUP BY v.enc_id, v.billable_timestamp, v.enc_nbr, p.first_name, p.last_name,p.nickname, v.enc_status ' + @sChargeSQL   
  
 -- insert all encounters and charges for the account  
 EXEC  (@sSQL)  
  
 --update budget_ind for perpetual budgets  
    SET @sSQL= 'UPDATE #tmpAcctSumm SET budget_ind = ''Y'' WHERE EXISTS (SELECT 1 FROM accounts a, accounts_budget ab ' +   
               'WHERE a.acct_id = ab.acct_id AND ab.active_ind = ''Y'' AND ab.budget_type = ''P'' AND ' +   
               'a.guar_id = ''' + @pi_guar_id + ''' AND a.practice_id = ''' + @pi_practice_id + ''') '  
  
 EXEC  (@sSQL)  
  
 --update budget_ind for non-perpetual budgets  
    SET @sSQL= 'UPDATE #tmpAcctSumm SET budget_ind = ''Y'' WHERE EXISTS (SELECT 1 FROM accounts a, accounts_budget ab, budget_members bm ' +   
               'WHERE a.acct_id = ab.acct_id AND ab.active_ind = ''Y'' AND ab.budget_type = ''N'' AND ' +   
               'a.guar_id = ''' + @pi_guar_id + ''' AND a.practice_id = ''' + @pi_practice_id + ''' AND #tmpAcctSumm.source_id = bm.source_id AND #tmpAcctSumm.source_type = bm.source_type AND ' +   
               'bm.budget_id = ab.budget_id) '  
  
 EXEC  (@sSQL)  
  
 -- insert all third-party encounter payments  
 EXEC  
 ('  
 INSERT INTO #tmpAcctSumm (source_id, line_type, source_nbr, source_type, trans_id, source_date, source_desc, pay_amt, tracking_desc, source_name)  
 SELECT distinct a.source_id, ''T'', a.source_nbr, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, pm.payer_name  
 FROM transactions t, tran_code_mstr tm, #tmpAcctSumm a, payer_mstr pm  
 WHERE t.practice_id = ''' + @pi_practice_id + '''   
   AND t.source_type = ''' + @source_type + '''   
   AND t.type = ''C''   
   AND t.source = ''T''   
   and t.source_id = a.source_id   
   AND t.tran_code_id = tm.tran_code_id   
   and t.payer_id = pm.payer_id ' + @sTransSQL +  
 ' ORDER BY 1 DESC  
 ')  
--print '1'  
 -- insert all third-party encounter adjustments and refunds  
 EXEC  
 ('  
 INSERT INTO #tmpAcctSumm (source_id, line_type, source_nbr, source_type, trans_id, source_date, source_desc, adj_amt, tracking_desc, source_name)  
 SELECT distinct a.source_id, ''T'', a.source_nbr, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, pm.payer_name  
 FROM transactions t, tran_code_mstr tm, #tmpAcctSumm a, payer_mstr pm  
 WHERE t.practice_id = ''' + @pi_practice_id + '''   
   AND t.source_type = ''' + @source_type + '''   
   AND (t.type = ''A'' OR t.type = ''R'')   
   AND t.source = ''T''   
   and t.source_id = a.source_id   
   AND t.tran_code_id = tm.tran_code_id   
   and t.payer_id = pm.payer_id ' + @sTransSQL +  
 ' ORDER BY 1 DESC  
 ')  
--print'2'  
 -- insert all person account (budget) payments  
 EXEC  
 ('  
 INSERT INTO #tmpAcctSumm (line_type, source_id, source_type, trans_id, source_date, source_desc, pay_amt, tracking_desc, source_name)  
 SELECT ''T'', t.source_id, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, rtrim(p.first_name) + '' '' + rtrim(p.last_name) + '' ''+ CASE WHEN ISNULL (nickname, '''') =  ''''  THEN '''' ELSE + ''('' + (p.
nickname) + '')'' END   
 FROM transactions t, tran_code_mstr tm, accounts a, person p  
 WHERE t.practice_id = ''' + @pi_practice_id + '''   
   AND (t.source_type = ''A'' OR t.source_type = ''B'')  
   AND t.type = ''C''   
   AND t.source_id = ''' + @pi_acct_id + '''   
   AND a.practice_id = t.practice_id   
   and a.acct_id = t.source_id   
   and p.person_id = a.guar_id   
   and t.tran_code_id = tm.tran_code_id ' + @sTransSQL +  
 ' ORDER BY 2 DESC  
 ')  
 -- insert all person account (budget) adjustments and refunds  
--print '3'  
 EXEC  
 ('  
 INSERT INTO #tmpAcctSumm (line_type, source_id, source_type, trans_id, source_date, source_desc, adj_amt, tracking_desc, source_name)  
 SELECT ''T'', t.source_id, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, rtrim(p.first_name) + '' '' + rtrim(p.last_name) + '' ''+ CASE WHEN ISNULL (nickname, '''') =  ''''  THEN '''' ELSE + ''('' + (p.
nickname) + '')'' END   
 FROM transactions t, tran_code_mstr tm, accounts a, person p  
 WHERE t.practice_id = ''' + @pi_practice_id + '''   
   AND (t.source_type = ''A'' OR t.source_type = ''B'')  
   AND (t.type = ''A'' OR t.type = ''R'')   
   AND t.source_id = ''' + @pi_acct_id + '''   
   AND a.practice_id = t.practice_id   
   and a.acct_id = t.source_id   
   and p.person_id = a.guar_id   
   and t.tran_code_id = tm.tran_code_id ' + @sTransSQL +  
 ' ORDER BY 2 DESC  
 ')  
END  
  
  
if @pi_guar_type = 'P'  
 begin  
  -- insert all patient encounter payments  
  EXEC  
  ('  
  INSERT INTO #tmpAcctSumm (source_id, line_type, source_nbr, source_type, trans_id, source_date, source_desc, pay_amt, tracking_desc, source_name)  
  SELECT distinct a.source_id, ''T'', a.source_nbr, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, rtrim(p.first_name) + '' '' + rtrim(p.last_name) + '' ''+ CASE WHEN ISNULL (nickname, '''') =  ''''  THEN
 '''' ELSE + ''('' + (p.nickname) + '')'' END   
  FROM transactions t, tran_code_mstr tm, #tmpAcctSumm a, patient_encounter v, person p  
  WHERE t.practice_id = ''' + @pi_practice_id + '''   
      AND t.source_type = ''' + @source_type + '''   
    AND t.type = ''C''   
    AND t.source = ''P''   
    and t.source_id = a.source_id   
    AND t.tran_code_id = tm.tran_code_id   
    and v.practice_id = ''' + @pi_practice_id + '''   
    AND v.guar_id = ''' + @pi_guar_id + '''   
    AND v.guar_type = ''' + @pi_guar_type + '''   
    and v.enc_id = t.source_id   
      AND v.billable_ind = ''Y''  
    AND p.person_id = v.person_id ' + @sTransSQL + @sAllSQL +  
  'ORDER BY 1 DESC  
  ')  
  -- insert all patient encounter adjustments and refunds  
  EXEC  
  ('  
  INSERT INTO #tmpAcctSumm (source_id, line_type, source_nbr, source_type, trans_id, source_date, source_desc, adj_amt, tracking_desc, source_name)   
  SELECT distinct a.source_id, ''T'', a.source_nbr, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, rtrim(p.first_name) + '' '' + rtrim(p.last_name) + '' '' + CASE WHEN ISNULL (nickname, '''') =  ''''  THE
N '''' ELSE + ''('' + (p.nickname) + '')'' END   
  FROM transactions t, tran_code_mstr tm, #tmpAcctSumm a, patient_encounter v, person p  
  WHERE t.practice_id = ''' + @pi_practice_id + '''   
    AND t.source_type = ''' + @source_type + '''   
    AND (t.type = ''A'' OR t.type = ''R'')   
    AND t.source = ''P''   
    and t.source_id = a.source_id   
    AND t.tran_code_id = tm.tran_code_id   
    and v.practice_id = ''' + @pi_practice_id + '''   
    AND v.guar_id = ''' + @pi_guar_id + '''   
    AND v.guar_type = ''' + @pi_guar_type + '''   
    and v.enc_id = t.source_id   
      AND v.billable_ind = ''Y''  
    AND p.person_id = v.person_id ' + @sTransSQL + @sAllSQL +  
  'ORDER BY 1 DESC  
  ')  
 end  
else  
 if @pi_guar_type = 'E'  
  BEGIN  
   set @source_type = 'I'  
   
   -- insert all invoices and charges for the account  
   EXEC   
   ('  
   INSERT INTO #tmpAcctSumm (line_type, source_id, source_type, source_date, source_nbr, source_name, source_desc, chg_amt, line_item_bal)  
   SELECT ''I'', i.invoice_id, ''I'', i.create_timestamp, i.invoice_nbr, i.description, ''Invoice'', sum(isnull(amt,0)), sum(isnull(cob1_amt,0)) + sum(isnull(cob2_amt,0)) + sum(isnull(cob3_amt,0)) + sum(isnull(pat_amt,0))  
   FROM invoices i LEFT JOIN charges c ON ( i.practice_id = c.practice_id AND i.invoice_id = c.source_id)  
   WHERE i.practice_id = ''' + @pi_practice_id + '''   
     AND i.acct_id = ''' + @pi_acct_id + '''   
     AND c.source_type = ''' + @source_type + '''   
   GROUP BY i.invoice_id, i.create_timestamp, i.invoice_nbr, i.description ' + @sChargeSQL +  
   ' ORDER BY 4 DESC, 5 DESC  
   ')  
   -- insert all invoice payments  
   EXEC  
   ('  
   INSERT INTO #tmpAcctSumm (source_id, line_type, source_nbr, source_type, trans_id, source_date, source_desc, pay_amt, tracking_desc, source_name)  
   SELECT distinct a.source_id, ''T'', a.source_nbr, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, i.description  
   FROM transactions t, tran_code_mstr tm, #tmpAcctSumm a, invoices i  
   WHERE t.practice_id = ''' + @pi_practice_id + '''   
     AND t.source_type = ''' + @source_type + '''   
     AND t.type = ''C''   
     AND t.source = ''P''   
     and t.source_id = a.source_id   
     AND i.practice_id = t.practice_id   
     and i.invoice_id = t.source_id   
     and t.tran_code_id = tm.tran_code_id ' + @sTransSQL +  
   ' ORDER BY 1 DESC  
   ')  
   -- insert all invoice adjustments and refunds  
   EXEC  
   ('  
   INSERT INTO #tmpAcctSumm (source_id, line_type, source_nbr, source_type, trans_id, source_date, source_desc, adj_amt, tracking_desc, source_name)  
   SELECT distinct a.source_id, ''T'', a.source_nbr, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, i.description  
   FROM transactions t, tran_code_mstr tm, #tmpAcctSumm a, invoices i  
   WHERE t.practice_id = ''' + @pi_practice_id + '''   
     AND t.source_type = ''' + @source_type + '''   
     AND (t.type = ''A'' OR t.type = ''R'')   
     AND t.source = ''P''   
     and t.source_id = a.source_id   
     AND i.practice_id = t.practice_id   
     and i.invoice_id = t.source_id   
     and t.tran_code_id = tm.tran_code_id ' + @sTransSQL +  
   ' ORDER BY 1 DESC  
   ')  
   -- insert all employer account payments  
   EXEC  
   ('  
   INSERT INTO #tmpAcctSumm (line_type, source_id, source_type, trans_id, source_date, source_desc, pay_amt, tracking_desc, source_name)  
   SELECT ''T'', t.source_id, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, em.name  
   FROM transactions t, tran_code_mstr tm, accounts a, employer_mstr em  
   WHERE t.practice_id = ''' + @pi_practice_id + '''   
     AND t.source_type = ''A''   
     AND t.type = ''C''   
     AND t.source_id = ''' + @pi_acct_id + '''   
     AND a.practice_id = t.practice_id   
     and a.acct_id = t.source_id   
     and em.employer_id = a.guar_id   
     and t.tran_code_id = tm.tran_code_id ' + @sTransSQL +  
   ' ORDER BY 2 DESC  
   ')  
   -- insert all employer account adjustments and refunds  
   EXEC  
   ('  
   INSERT INTO #tmpAcctSumm (line_type, source_id, source_type, trans_id, source_date, source_desc, adj_amt, tracking_desc, source_name)  
   SELECT ''T'', t.source_id, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, em.name  
   FROM transactions t, tran_code_mstr tm, accounts a, employer_mstr em  
   WHERE t.practice_id = ''' + @pi_practice_id + '''   
     AND t.source_type = ''A''   
     AND (t.type = ''A'' OR t.type = ''R'')   
     AND t.source_id = ''' + @pi_acct_id + '''   
     AND a.practice_id = t.practice_id   
     and a.acct_id = t.source_id   
     and em.employer_id = a.guar_id   
     and t.tran_code_id = tm.tran_code_id ' + @sTransSQL +  
   ' ORDER BY 2 DESC  
   ')  
   -- insert all patient encounter payments  
   EXEC  
   ('  
   INSERT INTO #tmpAcctSumm (source_id, line_type, source_nbr, source_type, trans_id, source_date, source_desc, pay_amt, tracking_desc, source_name)  
   SELECT distinct a.source_id, ''T'', a.source_nbr, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, em.name  
   FROM transactions t, tran_code_mstr tm, #tmpAcctSumm a, patient_encounter v, employer_mstr em  
   WHERE t.practice_id = ''' + @pi_practice_id + '''   
     AND (t.source_type = ''' + @source_type + ''' or t.source_type = ''V'' )  
     AND t.type = ''C''   
     AND t.source = ''P''   
     and t.source_id = a.source_id   
     AND t.tran_code_id = tm.tran_code_id   
     and v.practice_id = ''' + @pi_practice_id + '''   
     AND v.guar_id = ''' + @pi_guar_id + '''   
     AND v.guar_type = ''' + @pi_guar_type + '''   
     and v.enc_id = t.source_id   
       AND v.billable_ind = ''Y''  
     and em.employer_id = v.guar_id ' + @sTransSQL + @sAllSQL +  
   'ORDER BY 1 DESC  
   ')  
   -- insert all patient encounter adjustments and refunds  
   EXEC  
   ('  
   INSERT INTO #tmpAcctSumm (source_id, line_type, source_nbr, source_type, trans_id, source_date, source_desc, adj_amt, tracking_desc, source_name)  
   SELECT distinct a.source_id, ''T'', a.source_nbr, t.source_type, t.trans_id, t.tran_date, tm.description, isnull(t.tran_amt,0), t.tracking_desc_40, em.name  
   FROM transactions t, tran_code_mstr tm, #tmpAcctSumm a, patient_encounter v, employer_mstr em  
   WHERE t.practice_id = ''' + @pi_practice_id + '''   
     AND (t.source_type = ''' + @source_type + ''' or t.source_type = ''V'' )   
     AND (t.type = ''A'' OR t.type = ''R'')   
     AND t.source = ''P''   
     and t.source_id = a.source_id   
     AND t.tran_code_id = tm.tran_code_id   
     and v.practice_id = ''' + @pi_practice_id + '''   
     AND v.guar_id = ''' + @pi_guar_id + '''   
     AND v.guar_type = ''' + @pi_guar_type + '''   
     and v.enc_id = t.source_id   
       AND v.billable_ind = ''Y''  
     and em.employer_id = v.guar_id ' + @sTransSQL + @sAllSQL +  
   'ORDER BY 1 DESC  
   ')  
  END  
  
  
  
-- insert account (budget) credit  
exec ('INSERT INTO #tmpAcctSumm (line_type, source_id, source_type, line_item_bal)  
    select ''A'', td.source_id, ''A'', sum(isnull(adj_amt, 0) + isnull(paid_amt, 0))  
    from transactions t, trans_detail td  
    where t.practice_id = ''' + @pi_practice_id + '''   
   and td.practice_id = ''' + @pi_practice_id + '''   
   and t.trans_id = td.trans_id  
   and (system_charge_code in (''UNAPPPAY'', ''UNAPPADJ'', ''DEBIT'', ''APACREDIT'')  
     or (system_charge_code = ''CREDIT'' and td.post_ind = ''Y''))  
   and td.source_id = ''' + @pi_acct_id + '''  
   AND (t.source_type = ''A'' OR t.source_type = ''B'')  
  group by td.source_id')  
  
  
-- update the eob_exists_ind  
SET @sSQL= 'UPDATE #tmpAcctSumm SET eob_exists_ind = ''Y'' WHERE #tmpAcctSumm.trans_id in ' +  
           '(select t.trans_id from transactions t ' +   
           'inner loop join index_value iv on iv.trans_id = t.trans_id ' +  
           'and t.trans_id in (select trans_id from #tmpAcctSumm where trans_id <> ''null'') ' +  
           'and practice_id = ''' + @pi_practice_id + ''' ' +  
           'inner join document d on d.document_id = iv.document_id and d.practice_id = ''' + @pi_practice_id + ''' ' +  
           'where d.practice_id = ''' + @pi_practice_id + ''') '  
EXEC  (@sSQL)  
  
      -- as per cory get rid of the alter table statement.  
      -- and just update the eob_exists_ind column to �N� where it is <> 'Y'  
 Update #tmpAcctSumm set eob_exists_ind = 'N' where #tmpAcctSumm.eob_exists_ind <> 'Y'  ---QC 75668   
  
  
--Do the Final Select  
BEGIN  
 IF @sTransSQL = ''   
 BEGIN  
  IF @pi_unapplied_pmts_only_ind = 'Y'  
  BEGIN  
   SELECT t.line_type, t.source_id, t.source_type, t.trans_id, t.source_date, t.source_nbr, t.source_name, t.source_desc, t.chg_amt, isnull(t.chg_amt,0) as chg_amt_sort, t.pay_amt, isnull(t.pay_amt,0) as pay_amt_sort, t.adj_amt,
    isnull(t.adj_amt,0) as adj_amt_sort, t.line_item_bal, isnull(t.line_item_bal,0) as line_item_bal_sort, t.tracking_desc, t.enc_status, t.budget_ind, t.eob_exists_ind     
   FROM #tmpAcctSumm t, trans_detail td  
   WHERE t.line_type = 'T'   
   and t.source_type = 'A'   
   and t.trans_id = td.trans_id  
   and system_charge_code in ('UNAPPPAY', 'UNAPPADJ', 'DEBIT', 'APACREDIT', 'CREDIT')  
   ORDER BY source_date DESC, source_nbr DESC  
  END  
  ELSE  
  BEGIN  
   SELECT line_type, source_id, source_type, trans_id, source_date, source_nbr, source_name, source_desc, chg_amt, isnull(chg_amt,0) as chg_amt_sort, pay_amt, isnull(pay_amt,0) as pay_amt_sort, adj_amt, isnull(adj_amt,0) as adj_amt_sort, line_item_bal, is
null(line_item_bal,0) as line_item_bal_sort, tracking_desc, enc_status, budget_ind, eob_exists_ind   
   FROM #tmpAcctSumm  
   ORDER BY source_date DESC, source_nbr DESC  
  END  
 END  
 ELSE  
 BEGIN  
  SELECT line_type, source_id, source_type, trans_id, source_date, source_nbr, source_name, source_desc, chg_amt, isnull(chg_amt,0) as chg_amt_sort, pay_amt, isnull(pay_amt,0) as pay_amt_sort, adj_amt, isnull(adj_amt,0) as adj_amt_sort, line_item_bal, isn
ull(line_item_bal,0) as line_item_bal_sort, tracking_desc, enc_status, budget_ind, eob_exists_ind   
  FROM #tmpAcctSumm  
  WHERE line_type = 'T'  
  ORDER BY source_date DESC, source_nbr DESC  
 END  
  
 --Drop the temp table  
 DROP TABLE #tmpAcctSumm  
END  