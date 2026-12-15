test_that("new date runs freeze calendar rules and save separate calendar dimensions", {
  repo<-new_test_repo();f<-calendar_fixture(repo)
  id<-calendar_run(repo,f)
  run<-get_validation_run(repo,id);out<-get_validation_result(repo,id)
  expect_equal(run$frozen$calendar_rules$version,"calendar-rules-1.1")
  expect_equal(run$frozen$calendar_rules$sha256,hash_text(json_text(run$frozen$calendar_rules$snapshot)))
  expect_equal(out$contract_version,"validation-run-1.1")
  expect_true(out$calendar_validation)
  expect_equal(out$families$calendar$rules,run$frozen$calendar_rules)
  rows<-query_validation_details(repo,id,"calendar")$records
  expect_equal(vapply(rows,function(r)r$status,character(1)),c("impossible_date","valid_date","format_mismatch","missing","format_mismatch"))
  expect_equal(rows[[1]]$assessment$format_status,"matched")
  expect_equal(rows[[1]]$assessment$calendar_status,"invalid")
  expect_equal(rows[[1]]$original_values$value,"30/02/2020")
  expect_equal(rows[[1]]$row_locator,paste0(rows[[1]]$table_id,":row:1"))
  expect_match(rows[[1]]$assessment$explanation,"29 days")
  expect_equal(rows[[1]]$mapping$declared_pattern,"dmy-slash")
  expect_equal(query_validation_details(repo,id,"dates")$records[[1]]$status,"recognised")
  expect_false(out$families$dates$calendar_validation)
  summary<-get_validation_summary(repo,id)
  expect_equal(summary$calendar_counts$impossible_date,1)
  expect_equal(summary$calendar_counts$missing,1)
  expect_equal(summary$calendar_counts$format_mismatch,2)
  expect_equal(summary$calendar_counts$valid_date,1)
  expect_equal(summary$calendar_rules,run$frozen$calendar_rules)
  expect_true(verify_input(repo,f$v$version_id)$ok)
  expect_equal(DBI::dbGetQuery(repo$con,"PRAGMA user_version")[[1]],4L)
})

test_that("saved calendar output survives edits removal reopen and unavailable installed rules", {
  repo<-new_test_repo();f<-calendar_fixture(repo);id<-calendar_run(repo,f)
  saved<-get_validation_result(repo,id)
  req<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  save_date_declarations(repo,req,list(list(table_id=req$preparation$tables[[1]]$table_id,columns=c(value=0),pattern_id="ymd-dash")),"tester")
  set_workspace_state(repo,f$v$version_id,"removed",0L,"calendar-remove","tester")
  root<-repo$root;close_repository(repo);r<-open_repository(root);withr::defer(close_repository(r))
  testthat::with_mocked_bindings({
    expect_equal(get_validation_result(r,id),saved)
    expect_equal(query_validation_details(r,id,"calendar",status="impossible_date")$total,1)
    expect_equal(get_validation_summary(r,id)$calendar_counts$impossible_date,1)
  },freeze_calendar_rules=function()stop("Do not read current calendar rules"),.package="ecodata")
  expect_error(DBI::dbExecute(r$con,"UPDATE validation_rows SET status='valid_date' WHERE family='calendar'"),"immutable")
})

test_that("saved partial precision and calendar pagination preserve original source identities", {
  repo<-new_test_repo();f<-calendar_fixture(repo,"year,month\n2020,02\n2020,13\n2020,\n,\n","split-month-year",c(month=1,year=0))
  id<-calendar_run(repo,f)
  rows<-query_validation_details(repo,id,"calendar")$records
  expect_equal(vapply(rows,function(r)r$status,character(1)),c("valid_month_year","impossible_date","incomplete","missing"))
  expect_equal(rows[[1]]$assessment$precision,"month")
  expect_equal(rows[[1]]$original_values$month,"02")
  expect_null(rows[[1]]$assessment$components$day)
  f<-calendar_fixture(repo,"year\n0001\n0000\n2020\n","split-year",c(year=0))
  id<-calendar_run(repo,f,"year-saved")
  rows<-query_validation_details(repo,id,"calendar",page=2,page_size=1,status="valid_year")
  expect_equal(rows$total,2);expect_equal(rows$records[[1]]$row_number,3)
  expect_equal(get_validation_summary(repo,id)$calendar_counts$valid_year,2)
  expect_equal(query_validation_details(repo,id,"calendar")$records[[1]]$original_values$year,"0001")
})

test_that("calendar coverage never treats a row budget or disabled lexical checks as assessed", {
  repo<-new_test_repo();f<-calendar_fixture(repo)
  id<-calendar_run(repo,f,max_output_rows=1)
  expect_equal(query_validation_details(repo,id,"calendar")$total,0)
  coverage<-Filter(function(m)m$family=="calendar",get_validation_summary(repo,id)$mappings)[[1]]
  expect_equal(coverage$population_count,5);expect_equal(coverage$evaluated_rows,0)
  expect_match(coverage$reason,"quota")
  cfg<-get_configuration(repo,f$cfg$config_id);spec<-cfg$validation_spec
  spec$enabled_rules<-as.list(setdiff(unlist(spec$enabled_rules),"TMP-02"))
  f$cfg<-save_configuration(repo,f$v$version_id,validation_spec=spec,expected_revision=cfg$revision,actor_id="tester")
  id<-calendar_run(repo,f,"disabled-calendar")
  rows<-query_validation_details(repo,id,"calendar")$records
  expect_true(length(rows)>0)
  expect_true(all(vapply(rows,function(r)identical(r$assessment$calendar_status,"not_assessed"),logical(1))))
  expect_equal(get_validation_summary(repo,id)$calendar_counts$impossible_date,0)
})

test_that("legacy frozen requests and runs without dates never acquire calendar output", {
  repo<-new_test_repo();f<-calendar_fixture(repo)
  testthat::with_mocked_bindings({
    id<-calendar_run(repo,f,"legacy-calendar")
  },freeze_calendar_rules=function()NULL,.package="ecodata")
  expect_false(get_validation_result(repo,id)$calendar_validation)
  expect_null(get_validation_result(repo,id)$families$calendar)
  expect_equal(query_validation_details(repo,id,"calendar")$total,0)
  expect_null(get_validation_summary(repo,id)$calendar_rules)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","link-only",families="linkage")
  expect_null(get_validation_run(repo,op$operation_id)$frozen$calendar_rules)
})

test_that("cancellation during result staging discards both scientific families atomically", {
  repo<-new_test_repo();f<-calendar_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","calendar-cancel",families="dates")
  prepare<-prepare_validation_batches;once<-FALSE
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op$operation_id,"cancel-worker")},
    prepare_validation_batches=function(result){
      batches<-prepare(result)
      if(!once){once<<-TRUE;cancel_validation_run(repo,op$operation_id,"tester")}
      batches
    },.package="ecodata")
  expect_equal(get_validation_run(repo,op$operation_id)$status,"cancelled")
  expect_equal(query_validation_details(repo,op$operation_id,"calendar")$total,0)
  expect_equal(query_validation_details(repo,op$operation_id,"dates")$total,0)
  expect_equal(get_validation_result(repo,op$operation_id)$families$calendar$status,"cancelled")
})

test_that("a calendar insert failure rolls back every result and finalisation event", {
  repo<-new_test_repo();f<-calendar_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","calendar-rollback",families="dates")
  append<-append_validation_batches
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op$operation_id,"rollback-worker")},
    append_validation_batches=function(con,table,rows){
      if(table=="validation_rows"&&any(rows$family=="calendar"))stop("Injected calendar insert failure")
      append(con,table,rows)
    },.package="ecodata")
  run<-get_validation_run(repo,op$operation_id)
  expect_equal(run$status,"failed");expect_match(utils::tail(run$events$reason,1),"calendar insert failure")
  expect_null(get_validation_result(repo,op$operation_id))
  expect_equal(query_validation_details(repo,op$operation_id,"calendar")$total,0)
  expect_equal(query_validation_details(repo,op$operation_id,"dates")$total,0)
  expect_false(any(run$events$status%in%c("completed","completed_with_limitations")))
})

test_that("source changes during staging invalidate saved calendar rows and counts", {
  repo<-new_test_repo();f<-calendar_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","calendar-integrity",families="dates")
  prepare<-prepare_validation_batches;once<-FALSE
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op$operation_id,"integrity-worker")},
    prepare_validation_batches=function(result){
      batches<-prepare(result)
      if(!once){once<<-TRUE;writeBin(charToRaw("changed"),get_input(repo,f$v$version_id)$resources$owned_path)}
      batches
    },.package="ecodata")
  expect_equal(query_validation_details(repo,op$operation_id,"calendar")$total,0)
  expect_equal(get_validation_summary(repo,op$operation_id)$calendar_counts$impossible_date,0)
  m<-get_validation_result(repo,op$operation_id)$families$calendar$mappings[[1]]
  expect_null(m$population_count);expect_equal(m$status,"unreadable")
})

test_that("calendar failures cannot suppress independently saved format results", {
  repo<-new_test_repo();f<-calendar_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","calendar-family-fail",families="dates")
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op$operation_id,"family-fail-worker")},
    saved_calendar_evaluation=function(...)stop("Injected calendar engine failure"),.package="ecodata")
  expect_equal(get_validation_run(repo,op$operation_id)$status,"completed_with_limitations")
  expect_equal(get_validation_result(repo,op$operation_id)$families$calendar$status,"failed")
  expect_equal(query_validation_details(repo,op$operation_id,"dates")$total,5)
  expect_equal(query_validation_details(repo,op$operation_id,"calendar")$total,0)
})

test_that("saved two-digit years disclose limitations rather than invent a century", {
  repo<-new_test_repo();f<-calendar_fixture(repo,"date\n29/02/00\n","dmy-slash-yy")
  id<-calendar_run(repo,f)
  r<-query_validation_details(repo,id,"calendar")$records[[1]]
  expect_equal(r$assessment$format_status,"matched")
  expect_equal(r$status,"not_fully_assessable")
  expect_equal(r$original_values$value,"29/02/00")
  expect_null(r$assessment$components)
})
