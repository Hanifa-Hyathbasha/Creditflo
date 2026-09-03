
DECLARE @pi_practice_id         char(4) 
DECLARE    @pi_enc_id uniqueidentifier 
DECLARE    @pi_person_id uniqueidentifier  
DECLARE    @pi_used_by_optik char(1) = 'N'  
DECLARE    @pi_optik_order_id uniqueidentifier = null 

 --exec ng_get_financial_summ_details @pi_practice_id='0003', @pi_enc_id='6d1dbbd4-e5dd-43d2-bd1c-b688b44998e2', @pi_person_id='ee02fd89-6a96-4562-a251-0bd658a52584', 
 --@pi_used_by_optik='N', @pi_optik_order_id='' 

 --select TOP 5 * from patient_encounter WHERE YEAR(ENC_TIMESTAMP)='2026'   ORDER BY ENC_TIMESTAMP DESC 
--SELECT TOP 5 * FROM charges  ORDER BY CREATE_TIMESTAMP DESC  WHERE SOURCE_ID='B0E33516-EBEA-4B93-B77C-89B572F7DCC7'
SET @pi_enc_id='0FD1EC75-0536-433C-A144-4F2F6D41C4EE'
SET @pi_person_id='B895145B-E566-46DB-8DD8-884BBAF933E1'
SET @pi_practice_id='0001'
--SET @pi_optik_order_id=''



CREATE TABLE #tmpFinSummDetails (  
                  seq_nbr smallint NULL,  
                  begin_date_of_service varchar(8) NULL,  
                  service_item_id varchar(13) NULL,  
                  amt numeric(19, 2) NULL,  
                  paid_amt numeric(19, 2) NULL,  
                  adj_amt numeric(19, 2) NULL,  
                  cob1_amt numeric(19, 2) NULL,  
                  cob2_amt numeric(19, 2) NULL,  
                  cob3_amt numeric(19, 2) NULL,  
                  pat_amt numeric(19, 2) NULL,  
                  zero numeric(19, 2) NULL,  
                  chargestotal  numeric(19, 2) NULL,   
                  status char(1) NULL,  
                  am_description varchar(40)NULL,  
                  outsource_date char(8) NULL,  
                  create_age varchar(8) NULL,--create_age datetime NULL,QC 64910  
                  other_id_number int NULL,  
                  optik_order_id varchar (36) null,  
                  order_type varchar (50) null,  
                  charge_id uniqueidentifier null  
                    
)  
  
DECLARE @InsertStatement1 varchar(5000)  
DECLARE @InsertStatement2 varchar(5000)  
SET @InsertStatement1 =   
'INSERT INTO #tmpFinSummDetails(seq_nbr,begin_date_of_service,service_item_id,amt,paid_amt, adj_amt, cob1_amt,  
                                                                     cob2_amt,cob3_amt,pat_amt,zero,chargestotal,status,am_description,outsource_date,  
                                                                     create_age, other_id_number, optik_order_id, order_type, charge_id)  
                              SELECT ch.seq_nbr, ch.begin_date_of_service, ch.service_item_id,  ch.amt, sum(td.paid_amt), sum(td.adj_amt),   
                              ch.cob1_amt,ch.cob2_amt, ch.cob3_amt, ch.pat_amt,0,    
                              sum(isnull(ch.cob1_amt,0) + isnull(ch.cob2_amt,0) + isnull(ch.cob3_amt,0) + isnull(ch.pat_amt,0)),    
                              ch.status,am.description, ch.outsource_date, datediff(dd,ch.credit_date,getdate()) '     
                                    SET @InsertStatement1 = @InsertStatement1 + ', opk.other_id_number , order_id, order_type, ch.charge_id '   
  
            SET @InsertStatement1 = @InsertStatement1 +   'FROM charges ch  '  
  
            SET @InsertStatement1 = @InsertStatement1 + ' LEFT OUTER JOIN   
                                                                                                      (select  other_id_number, order_id, ''Eyeglass'' as order_type, practice_id, enc_id from opk_eyegls  
                        union  
                                                                                                      select  other_id_number, order_id, ''Contacts'' as order_type, practice_id, enc_id from opk_contax  
                                                                                                            union  
                                                                                                      select  other_id_number, order_id, ''Access'' as order_type, practice_id, enc_id from opk_access  
                                                                                                      ) opk  
                                                                                                  
                                                                                                ON ch.practice_id = opk.practice_id   
                                                                                                AND ch.source_id = opk.enc_id AND ch.optik_order_id = opk.order_id  '   
  
                        SET @InsertStatement1 = @InsertStatement1 +   ' LEFT OUTER JOIN agency_mstr am ON ch.outsource_agency_id = am.agency_id    
                              LEFT OUTER JOIN trans_detail td ON ch.charge_id = td.charge_id   
                                                      and td.practice_id = '''   
                              SET @InsertStatement1 = @InsertStatement1 +   CONVERT(varchar(25), @pi_practice_id) + '''  
                                                      AND td.source_type = ''V'' '  
                                                        
                                                IF (@pi_used_by_optik = 'N') OR ( @pi_optik_order_id IS NOT NULL )  
                                                BEGIN  
                                                      SET @InsertStatement1 = @InsertStatement1 + ' AND td.post_ind = ''Y'' '  
                                                      SET @InsertStatement1 = @InsertStatement1 + ' AND td.source_id = ''' + CONVERT(varchar(1000),@pi_enc_id) + ''''  
                                                END  
                                
                              SET @InsertStatement1 = @InsertStatement1 + ' WHERE ch.practice_id = '''   
                              SET @InsertStatement1 = @InsertStatement1 + CONVERT(varchar(25), @pi_practice_id) + '''  
                                                AND ch.person_id = '''   
                              SET @InsertStatement1 = @InsertStatement1 + CONVERT(varchar(1000), @pi_person_id) + ''' '  
                                
                                                IF (@pi_used_by_optik = 'N') OR ( @pi_optik_order_id IS NOT NULL )  
                                                BEGIN  
                                                      SET @InsertStatement1 = @InsertStatement1 + ' AND ch.source_id = ''' + CONVERT(varchar(1000),@pi_enc_id) + ''''  
                                                END  
                                                 
                               SET @InsertStatement1 = @InsertStatement1 + ' AND ch.source_type = ''V'' AND ch.status <> ''A''   
                               GROUP BY   
                                 
                              ch.seq_nbr, ch.begin_date_of_service, ch.service_item_id, amt, cob1_amt, cob2_amt,  cob3_amt, pat_amt,   
                              ch.practice_id, ch.charge_id, ch.status, am.description, ch.outsource_date, datediff(dd,ch.credit_date,getdate())    
                        '  
                                    SET @InsertStatement1 = @InsertStatement1 + ', opk.other_id_number  , order_id, order_type '   
  
  
EXEC (@InsertStatement1)  
SET @InsertStatement2 =   
                        ' INSERT INTO #tmpFinSummDetails(seq_nbr,begin_date_of_service,service_item_id,amt,paid_amt, adj_amt, cob1_amt,  
                                                                     cob2_amt,cob3_amt,pat_amt,zero,chargestotal,status,am_description,outsource_date,  
                                                                     create_age,other_id_number, optik_order_id, order_type, charge_id)  
                        SELECT      ch.seq_nbr,ch.begin_date_of_service, ch.service_item_id,ch.amt, sum(td.paid_amt), sum(td.adj_amt),   
                        ch.cob1_amt,ch.cob2_amt, ch.cob3_amt, 0, ch.pat_amt,    
                        sum(isnull(ch.cob1_amt,0) + isnull(ch.cob2_amt,0) + isnull(ch.cob3_amt,0) + isnull(ch.pat_amt,0)),    
                        ch.status, am.description, ch.outsource_date,   
                        datediff(dd,ch.credit_date,getdate()) '  
                          
                                    SET @InsertStatement2 = @InsertStatement2 + ', opk.other_id_number , order_id, order_type, ch.charge_id '   
                                      
                        SET @InsertStatement2 = @InsertStatement2 + 'FROM charges ch  '  
  
                              SET @InsertStatement2 = @InsertStatement2 + ' LEFT OUTER JOIN   
                                                                                                      (select  other_id_number, order_id, ''Eyeglass'' as order_type, practice_id, enc_id from opk_eyegls  
                                                                                                            union  
                                                                                                      select  other_id_number, order_id, ''Contacts'' as order_type, practice_id, enc_id from opk_contax  
                                                                                                            union  
                                                                                                      select  other_id_number, order_id, ''Access'' as order_type, practice_id, enc_id from opk_access  
                                                                                                      ) opk  
                                                                                                  
                                                                                                ON ch.practice_id = opk.practice_id   
                                                                                                AND ch.source_id = opk.enc_id AND ch.optik_order_id = opk.order_id  '   
  
                        SET @InsertStatement2 = @InsertStatement2 + ' LEFT OUTER JOIN trans_detail td ON ch.charge_id = td.charge_id   
                                                AND td.practice_id = '''   
                        SET @InsertStatement2 = @InsertStatement2 +   CONVERT(varchar(25),  @pi_practice_id) + '''   
                                                AND td.source_type = ''V'' '   
                                                  
                        IF (@pi_used_by_optik = 'N') OR ( @pi_optik_order_id IS NOT NULL )  
                                    BEGIN  
                                          SET @InsertStatement2 = @InsertStatement2 + ' AND td.post_ind = ''Y'' '  
                                          SET @InsertStatement2 = @InsertStatement2 + ' AND td.source_id = ''' + CONVERT(varchar(1000),@pi_enc_id) + ''' '  
                                    END  
                              
                        SET @InsertStatement2 = @InsertStatement2 +  'LEFT OUTER JOIN agency_mstr am ON ch.outsource_agency_id = am.agency_id    
                              WHERE ch.practice_id =  '''   
                        SET @InsertStatement2 = @InsertStatement2 +   CONVERT(varchar(1000),  @pi_practice_id) + '''    
                                          AND ch.person_id =  '''   
                        SET @InsertStatement2 = @InsertStatement2 +   CONVERT(varchar(1000),  @pi_person_id) + ''' '  
                          
                        IF (@pi_used_by_optik = 'N') OR ( @pi_optik_order_id IS NOT NULL )  
                                    BEGIN  
                                          SET @InsertStatement2 = @InsertStatement2 + ' AND ch.source_id = ''' + CONVERT(varchar(1000),@pi_enc_id) + ''''  
                                    END  
                          
                        SET @InsertStatement2 = @InsertStatement2 + ' AND ch.source_type = ''V''   
                                          AND ch.status = ''A''    
                              GROUP BY ch.seq_nbr, ch.begin_date_of_service, ch.service_item_id, amt, cob1_amt,  cob2_amt, cob3_amt, pat_amt,   
                        ch.practice_id, ch.charge_id, ch.status, am.description, ch.outsource_date, datediff(dd,ch.credit_date,getdate())  
                        '  
                                    SET @InsertStatement2 = @InsertStatement2 + ', opk.other_id_number  , order_id, order_type '   
  
  
EXEC (@InsertStatement2)  
  
IF @pi_used_by_optik = 'Y'  
      BEGIN  
            ALTER TABLE #tmpFinSummDetails ADD pat_paid_amt numeric(19,2) NULL  
              
            UPDATE #tmpFinSummDetails SET pat_paid_amt = a.pat_pmt_amt  
              FROM   
              (select td.charge_id charge_id, sum(isnull(td.paid_amt,0)) pat_pmt_amt from #tmpFinSummDetails, trans_detail td, transactions tr where td.trans_id = tr.trans_id  
              and tr.source = 'P' and tr.type = 'C'   
              and #tmpFinSummDetails.optik_order_id = td.optik_order_id  
              and #tmpFinSummDetails.charge_id = td.charge_id group by td.charge_id  
              ) a  
              where #tmpFinSummDetails.charge_id = a.charge_id  
  
    ALTER TABLE #tmpFinSummDetails ADD pat_paid_adj numeric(19,2) NULL  
             
           UPDATE #tmpFinSummDetails SET pat_paid_adj = a.adj_amt  
              FROM   
              (select td.charge_id charge_id,   
              sum(isnull(td.adj_amt, 0)) as adj_amt from #tmpFinSummDetails, trans_detail td, transactions tr where td.trans_id = tr.trans_id  
              and tr.source = 'P' and tr.type = 'A'   
              and #tmpFinSummDetails.optik_order_id = td.optik_order_id  
              and #tmpFinSummDetails.charge_id = td.charge_id group by td.charge_id  
              ) a  
              where #tmpFinSummDetails.charge_id = a.charge_id  
  
      END  
       
--Do the Final Select  
IF @pi_used_by_optik = 'Y'  
BEGIN  
      SELECT   
            other_id_number, sd.seq_nbr, sim.description, sd.service_item_id,  
            sd.amt as [Total],        
            isnull(sd.cob1_amt, 0) + isnull(sd.cob2_amt, 0) + isnull(sd.cob3_amt, 0) as [COB Amount],  
            sd.pat_amt as [Patient Amt],  
     isnull(-sd.pat_paid_adj, 0) as [Patient Adj],  
            isnull(-sd.pat_paid_amt, 0) as [Patient Paid Amt],  
            isnull(sd.pat_amt, 0) + isnull(sd.pat_paid_amt, 0) + isnull(sd.pat_paid_adj, 0) as [Patient Balance],  
            cast(sd.optik_order_id as uniqueidentifier) as order_id, sd.charge_id  
      FROM #tmpFinSummDetails sd inner join opk_order_billing_det bd on ( sd.charge_id = bd.charge_id )         
      inner join service_item_mstr sim on ( sim.service_item_id = bd.service_item_id )         
      inner join practice_misc p on (p.service_item_lib_id = sim.service_item_lib_id )     
      where sd.optik_order_id IS NOT NULL  
      ORDER BY 1 DESC, 2 ASC         
        
      return  
        
END  
  
      SELECT seq_nbr,begin_date_of_service,service_item_id,amt,paid_amt, adj_amt, cob1_amt,cob2_amt,cob3_amt,pat_amt,zero,  
                chargestotal,status,am_description,outsource_date,create_age,other_id_number  
      FROM #tmpFinSummDetails  
      ORDER BY 1, 2 DESC, 3  
  
      --Drop the temp tables  
      DROP TABLE #tmpFinSummDetails  
 