test_that("cleaning candidates contain only saved extra-whitespace cell findings", {
  repo<-new_test_repo()
  f<-cleaning_fixture(repo,'id,place,name,notes\n001," coast ","Gadus morhua",plain\n002,"North  Sea"," Pecten maximus ",plain\n003,   ,ordinary,plain\n')
  p<-cleaning_test_preview(repo,f,c(1L,2L))
  expect_equal(p$entries$row_number,c(1L,2L))
  expect_equal(p$entries$original_header,c("place","name"))
  expect_true(all(p$entries$status=="Trimmed"))
  expect_true(all(nzchar(p$entries$finding_id)))
  flagged<-cleaning_whitespace_findings(repo,f$run)
  expect_true(all(p$entries$finding_id%in%flagged$finding_id))
})

test_that("an output budget never authorises cleaning cells absent from Results", {
  repo<-new_test_repo()
  v<-register_input(write_fixture('place\n" coast "\n" bay "\n'),list(),repo)
  cfg<-make_config(repo,v$version_id)
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","capped-results",families="structure",max_output_rows=1L)
  execute_validation_run(repo$root,run$operation_id,"test")
  table<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
  p<-prepare_whitespace_cleaning(repo,v$version_id,cfg$config_id,table$table_id,0L,validation_id=run$operation_id)
  expect_equal(p$changes$row_number,1L)
  applied<-apply_whitespace_cleaning(repo,p,"tester","capped-cleaning")
  cleaned<-read_validation_tables(repo,applied$version_id,applied$config_id)$tables[[1]]
  expect_identical(cleaned$data[[1]],c("coast"," bay "))
})

test_that("individual finding selection changes only approved cells in the same column", {
  repo<-new_test_repo();f<-cleaning_fixture(repo,'id,place\n001," coast "\n002," bay "\n')
  all<-cleaning_test_preview(repo,f,1L)
  chosen<-all$entries$finding_id[1]
  p<-prepare_whitespace_cleaning(repo,f$v$version_id,f$cfg$config_id,f$table$table_id,1L,
    validation_id=f$run,finding_ids=chosen)
  expect_equal(nrow(p$changes),1L)
  applied<-apply_whitespace_cleaning(repo,p,"tester","one-finding")
  cleaned<-read_validation_tables(repo,applied$version_id,applied$config_id)$tables[[1]]
  expect_identical(cleaned$data[[2]],c("coast"," bay "))
  expect_identical(get_input(repo,applied$version_id)$metadata$cleaning$changes[[1]]$finding_id,chosen)
  expect_error(prepare_whitespace_cleaning(repo,f$v$version_id,f$cfg$config_id,f$table$table_id,1L,
    validation_id=f$run,finding_ids="not-a-finding"),"finding|selection",ignore.case=TRUE)
})

test_that("a run without saved whitespace findings cannot produce corrections", {
  repo<-new_test_repo()
  v<-register_input(write_fixture('place\n" coast "\n'),list(),repo)
  cfg<-make_config(repo,v$version_id)
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","no-structure-run",families="duplicates")
  execute_validation_run(repo$root,run$operation_id,"test")
  table<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
  p<-prepare_whitespace_cleaning(repo,v$version_id,cfg$config_id,table$table_id,0L,validation_id=run$operation_id)
  expect_equal(nrow(p$changes),0L)
  expect_error(apply_whitespace_cleaning(repo,p,"tester","unflagged"),"No changes")
})

test_that("a large candidate set permits a small selection while application retains its quota", {
  count<-100001L
  schema<-new_validation_table("version_large","resource_large","place")
  table<-list(status="complete",settings_pending=FALSE,table_id=schema$table_id,resource_id=schema$resource_id,
    schema=schema,data=data.frame(place=rep(" coast ",count)),record_ids=paste0(schema$table_id,":row:",seq_len(count)),
    parser=default_parser("large.csv"))
  preparation<-list(version_id=schema$version_id,config_id="configuration_large",config_hash="large-context",
    workspace_revision=0L,configuration=list(),tables=list(table),resources=list())
  findings<-data.frame(finding_id=paste0("finding-",seq_len(count)),table_id=schema$table_id,resource_id=schema$resource_id,
    row_number=seq_len(count),column_position=0L,original_value=" coast ")
  selected<-cleaning_preview_from_preparation(preparation,schema$table_id,0L,"run_large",findings,finding_ids="finding-1")
  expect_equal(nrow(selected$changes),1L)
  expect_equal(selected$changes$row_number,1L)
  all<-cleaning_preview_from_preparation(preparation,schema$table_id,0L,"run_large",findings)
  repo<-new_test_repo()
  expect_error(apply_whitespace_cleaning(repo,all,"tester","too-many"),"100,000|quota")
  expect_equal(nrow(list_inputs(repo)),0L)
})
