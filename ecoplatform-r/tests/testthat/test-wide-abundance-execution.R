test_that("wide worker freezes rules and saves sample-level evidence with original replicas", {
  repo<-new_test_repo();f<-wide_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","wide",0L,families=c("duplicates","scientific_duplicates"))
  execute_validation_run(repo$root,op$operation_id,"wide-worker")
  expect_equal(get_validation_run(repo,op$operation_id)$frozen$scientific_duplicate_rules$version,"scientific-duplicates-1.5")
  records<-query_validation_details(repo,op$operation_id,"scientific_duplicates",status="matching")$records
  expect_length(records,1L);expect_equal(unlist(records[[1]]$row_numbers),c(1,2))
  expect_match(records[[1]]$reason,"wide",ignore.case=TRUE)
  expect_equal(records[[1]]$comparison$layout,"wide")
  expect_true(verify_input(repo,f$v$version_id)$ok)
  conflict<-query_validation_details(repo,op$operation_id,"scientific_duplicates",status="conflicting")$records[[1]]
  expect_match(scientific_duplicate_original_display(conflict),"TaxonA")
})

test_that("wide comparisons without replica fields disclose that distinction is unavailable", {
  repo<-new_test_repo();f<-wide_fixture(repo)
  r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="duplicate_check")
  d<-wide_comparison();d$table_id<-r$preparation$tables[[1]]$table_id
  d$replica_presence<-"none";d$columns$replica<-NULL;d$columns$context<-3L
  cfg<-save_scientific_duplicate_declarations(repo,r,list(d),"tester",TRUE)
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","wide-no-replica",0L,families="scientific_duplicates")
  execute_validation_run(repo$root,op$operation_id,"wide-no-replica-worker")
  record<-query_validation_details(repo,op$operation_id,"scientific_duplicates",status="matching")$records[[1]]
  expect_match(record$reason,"No replica information",fixed=TRUE)
})

test_that("wide findings respect whole-group budgets and parser retirement", {
  repo<-new_test_repo();f<-wide_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","wide-budget",0L,
    families="scientific_duplicates",max_output_rows=2L)
  execute_validation_run(repo$root,op$operation_id,"wide-budget-worker")
  s<-get_validation_summary(repo,op$operation_id)$scientific_duplicate_counts
  expect_equal(s$saved_members,2L);expect_equal(s$omitted_findings,2L)
  expect_equal(s$matching_groups,1L);expect_equal(s$conflicting_groups,1L)
  parsers<-f$cfg$parsers;rid<-f$v$resource_ids[[1]];parsers[[rid]]$quote<-""
  cfg<-save_configuration(repo,f$v$version_id,parsers=parsers,metadata=f$cfg$metadata,
    actor_id="tester",expected_revision=f$cfg$revision)
  expect_equal(scientific_duplicate_comparisons(cfg)[[1]]$status,"stale")
})
