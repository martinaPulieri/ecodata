test_that("automatic content and its partition are frozen and saved with missing-content disclosure", {
  repo<-new_test_repo();f<-sample_fixture(repo)
  cmp<-scientific_duplicate_comparisons(f$cfg)[[1]]
  expect_equal(cmp$content_mode,"all_remaining");expect_equal(unlist(cmp$columns$values),7:10)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","sample-content",0L,families="scientific_duplicates")
  execute_validation_run(repo$root,op$operation_id,"sample-worker")
  expect_equal(get_validation_run(repo,op$operation_id)$frozen$scientific_duplicate_rules$version,"scientific-duplicates-1.5")
  records<-query_validation_details(repo,op$operation_id,"scientific_duplicates",status="matching")$records
  expect_length(records,1L);expect_equal(unlist(records[[1]]$row_numbers),c(1,2))
  expect_match(records[[1]]$reason,"remaining content",fixed=TRUE)
  expect_match(records[[1]]$reason,"missing",ignore.case=TRUE)
  expect_false(grepl("4 taxon columns",records[[1]]$reason,fixed=TRUE))
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("confirmed sample identity can assess conflicts without invented replica fields", {
  repo<-new_test_repo();f<-sample_fixture(repo)
  r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="duplicate_check")
  d<-sample_comparison();d$table_id<-r$preparation$tables[[1]]$table_id
  d$replica_presence<-"none";d$columns$replica<-NULL
  expect_error(cfg<-save_scientific_duplicate_declarations(repo,r,list(d),"tester",TRUE),NA)
  if(exists("cfg")){
    op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","sample-no-rep",0L,families="scientific_duplicates")
    execute_validation_run(repo$root,op$operation_id,"sample-no-rep-worker")
    records<-query_validation_details(repo,op$operation_id,"scientific_duplicates",status="conflicting")$records
    expect_true(length(records)>0L)
    expect_match(records[[1]]$reason,"No replica information",fixed=TRUE)
  }
})
