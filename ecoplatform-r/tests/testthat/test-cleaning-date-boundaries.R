test_that("date cleaning never removes trailing line terminators or surrounding characters", {
  for(value in c("2024/03/07\n","2024/03/07\r\n","\n2024/03/07","2024/03/07\u00a0","2024/03/07\u2028"))
    expect_null(cleaning_date_value(value)$cleaned_value,info=value)
  for(value in c("21/03/2024\n","21/03/2024\r\n"))expect_null(cleaning_date_value(value,date_order="DMY")$cleaned_value,info=value)
})

test_that("approved canonical cells do not enable a disabled legacy pattern for unselected dates", {
  repo<-new_test_repo();f<-date_cleaning_fixture(repo)
  cfg<-make_config(repo,f$v$version_id,expected_revision=f$cfg$revision,validation_spec=new_validation_spec(f$cfg$validation_spec$date_mappings,
    enabled_patterns="ymd-dash",pattern_version="date-patterns-1.3"))
  run<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","disabled-legacy-format",families="dates")
  execute_validation_run(repo$root,run$operation_id,"test")
  p<-prepare_date_cleaning(repo,f$v$version_id,cfg$config_id,f$table$table_id,run$operation_id)
  p<-cleaning_select_findings(p,p$changes$finding_id[p$changes$row_number==4])
  result<-apply_date_cleaning(repo,p,"tester","disabled-legacy-cleaning")
  execute_validation_run(repo$root,result$operation_id,"test")
  out<-get_validation_result(repo,result$operation_id)
  expect_equal(out$families$dates$mappings[[2]]$rows[[4]]$status,"recognised")
  expect_equal(out$families$calendar$mappings[[2]]$rows[[4]]$status,"valid_date")
  expect_equal(out$families$dates$mappings[[2]]$rows[[11]]$status,"unrecognised")
  expect_equal(out$families$calendar$mappings[[2]]$rows[[11]]$status,"not_assessed")
})

test_that("overlapping saved date declarations cannot authorise a cell correction", {
  repo<-new_test_repo();f<-date_cleaning_fixture(repo)
  extra<-new_date_mapping(f$table,"overlap","sampling_date",c(value=1L),"user","tester","Overlapping date declaration",TRUE,
    date_order="DMY",date_order_evidence="Confirmed overlapping order")
  cfg<-make_config(repo,f$v$version_id,expected_revision=f$cfg$revision,validation_spec=new_validation_spec(c(f$cfg$validation_spec$date_mappings,list(extra)),pattern_version="date-patterns-1.3"))
  run<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","overlap-date",families="dates")
  execute_validation_run(repo$root,run$operation_id,"test")
  p<-prepare_date_cleaning(repo,f$v$version_id,cfg$config_id,f$table$table_id,run$operation_id)
  expect_false(any(p$changes$column_position==1L))
  expect_true(any(grepl("Multiple saved date declarations",p$blocked$reason,fixed=TRUE)))
})
