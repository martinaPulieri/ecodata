test_that("simple dates require explicit full dates and preserve ambiguous or invalid text", {
  for(value in c("2024/03/07","2024-3-7","2024.03.07"))expect_equal(cleaning_date_value(value)$cleaned_value,"2024-03-07")
  expect_equal(cleaning_date_value("2024/02/29")$cleaned_value,"2024-02-29")
  expect_equal(cleaning_date_value("21/03/2024",date_order="DMY")$cleaned_value,"2024-03-21")
  for(value in c("03/04/2024","21/03/2024","07/03/24","2024-03","2024","2024-03-07T10:30:00Z",
    "2024-03-07/2024-03-08","2023/02/29","1900/02/29","2024/04/31","0000/01/01"," 2024/03/07 ","","NA"))
    expect_null(cleaning_date_value(value)$cleaned_value,info=value)
  expect_null(cleaning_date_value("2024-03-07")$cleaned_value)
  expect_equal(cleaning_date_value("03/04/2024",date_order="MDY")$cleaned_value,"2024-03-04")
})

test_that("confirmed DMY cleaning preserves unselected formats and repeated-round declarations", {
  repo<-new_test_repo();f<-date_cleaning_fixture(repo)
  p<-prepare_date_cleaning(repo,f$v$version_id,f$cfg$config_id,f$table$table_id,f$run)
  p<-cleaning_select_findings(p,p$changes$finding_id[p$changes$row_number==4])
  result<-apply_date_cleaning(repo,p,"tester","date-dmy-partial")
  cfg<-get_configuration(repo,result$config_id)
  expect_equal(cfg$validation_spec$date_mappings[[2]]$declared_pattern,"dmy-slash")
  expect_length(cfg$metadata$date_cleaning$cells,1L)
  execute_validation_run(repo$root,result$operation_id,"date-dmy-revalidation")
  out<-get_validation_result(repo,result$operation_id)
  expect_true(out$status%in%c("completed","completed_with_limitations"))
  cal<-out$families$calendar$mappings[[2]]$rows
  expect_equal(cal[[4]]$status,"valid_date")
  expect_equal(cal[[11]]$status,"valid_date")
  expect_equal(cal[[11]]$original_values$value,"29/02/2024")
  table<-read_validation_tables(repo,result$version_id,result$config_id)$tables[[1]]
  second<-prepare_date_cleaning(repo,result$version_id,result$config_id,table$table_id,result$operation_id)
  expect_equal(nrow(second$changes),4L)
  again<-apply_date_cleaning(repo,second,"tester","date-round-two")
  execute_validation_run(repo$root,again$operation_id,"date-round-two-revalidation")
  full<-get_validation_result(repo,again$operation_id)
  expect_equal(full$families$calendar$mappings[[2]]$rows[[4]]$status,"valid_date")
  expect_equal(full$families$calendar$mappings[[1]]$rows[[1]]$status,"valid_date")
  # Same ISO text in an unselected cell must not inherit another cell's approval.
  expect_equal(full$families$calendar$mappings[[1]]$rows[[10]]$status,"not_assessed")
  final<-read_validation_tables(repo,again$version_id,again$config_id)$tables[[1]]$data
  expect_equal(final$eventDate[5],"03/04/2024")
  expect_equal(get_input(repo,again$version_id)$metadata$cleaning$round,2L)
})

test_that("omitted saved date rows cannot be converted by a fresh scan", {
  repo<-new_test_repo();f<-date_cleaning_fixture(repo)
  run<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","capped-date-assessments",families="dates",max_output_rows=11L)
  execute_validation_run(repo$root,run$operation_id,"test")
  p<-prepare_date_cleaning(repo,f$v$version_id,f$cfg$config_id,f$table$table_id,run$operation_id)
  expect_equal(nrow(p$changes),3L)
  result<-apply_date_cleaning(repo,p,"tester","saved-date-scope")
  values<-read_validation_tables(repo,result$version_id,result$config_id)$tables[[1]]$data$collectionDate
  expect_equal(values[4],"21/03/2024")
  expect_equal(values[11],"29/02/2024")
})

test_that("explicit date roles cannot authorise changing protected identifiers", {
  repo<-new_test_repo();v<-register_input(write_fixture('occurrenceID\n2024/03/07\n'),list(),repo)
  table<-new_validation_table(v$version_id,v$resource_ids[1],"occurrenceID")
  m<-new_date_mapping(table,"bad-date-key","sampling_date",c(value=0L),"user","tester","Conflicting role",TRUE)
  cfg<-make_config(repo,v$version_id,validation_spec=new_validation_spec(list(m),pattern_version="date-patterns-1.3"))
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","protected-date",families="dates")
  execute_validation_run(repo$root,run$operation_id,"test")
  p<-prepare_date_cleaning(repo,v$version_id,cfg$config_id,table$table_id,run$operation_id)
  expect_equal(nrow(p$changes),0L)
  expect_match(p$blocked$reason,"Protected identifier",fixed=TRUE)
})

test_that("date previews use only saved assessments and apply just selected date cells", {
  repo<-new_test_repo();f<-date_cleaning_fixture(repo)
  p<-prepare_date_cleaning(repo,f$v$version_id,f$cfg$config_id,f$table$table_id,f$run)
  expect_equal(nrow(p$changes),5L)
  expect_equal(p$changes$cleaned_value,c("2024-03-07","2024-03-07","2024-12-31","2024-03-21","2024-02-29"))
  expect_equal(nrow(p$blocked),5L)
  selected<-cleaning_select_findings(p,p$changes$finding_id[1])
  result<-apply_date_cleaning(repo,selected,"tester","date-cleaning-apply")
  data<-read_validation_tables(repo,result$version_id,result$config_id)$tables[[1]]$data
  source<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)$tables[[1]]$data
  expect_equal(data$eventDate[1],"2024-03-07")
  expect_identical(data$eventDate[-1],source$eventDate[-1])
  expect_identical(data$collectionDate,source$collectionDate)
  expect_true(verify_input(repo,f$v$version_id)$ok)
  execute_validation_run(repo$root,result$operation_id,"date-cleaned-validation")
  rows<-DBI::dbGetQuery(repo$con,"SELECT status,record_json FROM validation_rows WHERE operation_id=? AND family='dates'",params=list(result$operation_id))
  if(!nrow(rows)){out<-get_validation_result(repo,result$operation_id);stop(paste("Date revalidation:",out$families$dates$error,utils::tail(get_validation_run(repo,result$operation_id)$progress$message,1)))}
  records<-lapply(rows$record_json,decode_json)
  fixed<-Filter(function(r)r$row_number==1&&r$mapping_id=="event",records)[[1]]
  ambiguous<-Filter(function(r)r$row_number==5&&r$mapping_id=="event",records)[[1]]
  expect_equal(fixed$status,"recognised")
  expect_equal(ambiguous$status,"ambiguous")
  expect_equal(ambiguous$original_values$value,"03/04/2024")
})
