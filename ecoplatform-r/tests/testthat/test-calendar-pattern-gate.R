test_that("disabled declared patterns cannot produce saved calendar verdicts", {
  repo<-new_test_repo();f<-calendar_fixture(repo)
  cfg<-get_configuration(repo,f$cfg$config_id);spec<-cfg$validation_spec
  spec$enabled_patterns<-as.list(setdiff(unlist(spec$enabled_patterns),"dmy-slash"))
  f$cfg<-save_configuration(repo,f$v$version_id,parsers=cfg$parsers,metadata=cfg$metadata,
    validation_spec=spec,expected_revision=cfg$revision,actor_id="tester")
  saved_id<-calendar_run(repo,f,"disabled-declared-pattern")
  expect_equal(query_validation_details(repo,saved_id,"dates")$records[[1]]$status,"unrecognised")
  r<-query_validation_details(repo,saved_id,"calendar")$records[[1]]
  expect_equal(r$status,"not_assessed")
  expect_equal(r$assessment$calendar_status,"not_assessed")
  expect_equal(r$assessment$format_status,"not_assessed")
  expect_match(r$assessment$explanation,"disabled",ignore.case=TRUE)
  expect_equal(get_validation_summary(repo,saved_id)$calendar_counts$impossible_date,0)
  expect_equal(get_validation_summary(repo,saved_id)$calendar_counts$valid_date,0)
})

test_that("conflicting frozen date-order declarations cannot bypass lexical matching", {
  repo<-new_test_repo();f<-calendar_fixture(repo)
  cfg<-get_configuration(repo,f$cfg$config_id);spec<-cfg$validation_spec
  spec$date_mappings[[1]]$date_order<-"MDY"
  spec$date_mappings[[1]]$date_order_evidence<-"Synthetic conflicting order"
  f$cfg<-save_configuration(repo,f$v$version_id,parsers=cfg$parsers,metadata=cfg$metadata,
    validation_spec=spec,expected_revision=cfg$revision,actor_id="tester")
  saved_id<-calendar_run(repo,f,"conflicting-date-order")
  expect_equal(query_validation_details(repo,saved_id,"dates")$records[[1]]$status,"unrecognised")
  r<-query_validation_details(repo,saved_id,"calendar")$records[[1]]
  expect_equal(r$status,"not_assessed")
  expect_equal(r$assessment$calendar_status,"not_assessed")
  expect_match(r$assessment$explanation,"declaration",ignore.case=TRUE)
})
