test_that("mixed date groups agree across core saved payload SQL and summaries without changing source", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-calendar_workflow_fixture(repo)
  before<-get_input(repo,f$v$version_id)$resources
  original<-readBin(before$owned_path,"raw",n=file.info(before$owned_path)$size)
  saved_id<-calendar_run(repo,f,"workflow-mixed")
  result<-get_validation_result(repo,saved_id);summary<-get_validation_summary(repo,saved_id)
  expect_equal(result$status,"completed_with_limitations") # unresolved two-digit years
  expect_length(result$families$calendar$mappings,8)
  expect_equal(query_validation_details(repo,saved_id,"calendar")$total,32)
  all_rows<-query_validation_details(repo,saved_id,"calendar",page_size=100)$records
  want_counts<-c(missing=8,incomplete=1,format_mismatch=2,impossible_date=6,valid_date=2,
    valid_month_year=5,valid_year=2,valid_date_component=2,valid_date_components=2,
    not_fully_assessable=2,not_assessed=0)
  expect_equal(unlist(summary$calendar_counts[names(want_counts)],use.names=FALSE),unname(want_counts))
  expect_equal(summary$date_counts$recognised,21)
  expect_equal(sum(vapply(all_rows,function(r)r$assessment$format_status=="matched",logical(1))),21)
  for(g in f$groups) {
    mappings<-Filter(function(m)identical(m$context$validation_spec$date_mappings[[1]]$declared_pattern,g$pattern_id),result$families$calendar$mappings)
    expect_length(mappings,1)
    m<-mappings[[1]];rows<-Filter(function(r)identical(r$mapping_id,m$mapping_id),all_rows)
    expect_equal(vapply(rows,function(r)r$status,character(1)),g$want,info=g$pattern_id)
    expect_equal(rows,m$rows)
    expect_equal(vapply(rows,function(r)r$row_number,numeric(1)),1:4)
    for(r in rows) {
      core<-check_date_calendar(r$original_values,g$pattern_id,TRUE,"date-patterns-1.3")
      expect_equal(r$assessment,core,info=paste(g$pattern_id,r$row_number))
      expect_equal(r$config_id,f$cfg$config_id)
      expect_equal(r$rule_snapshot_hash,get_validation_run(repo,saved_id)$frozen$calendar_rules$sha256)
    }
  }
  split_row<-Filter(function(r)r$mapping$declared_pattern=="split-numeric"&&r$row_number==3,all_rows)[[1]]
  partial_row<-Filter(function(r)r$mapping$declared_pattern=="split-month-year"&&r$row_number==3,all_rows)[[1]]
  expect_equal(split_row$status,"incomplete");expect_equal(partial_row$status,"valid_month_year")
  expect_null(partial_row$assessment$components$day)
  timestamp<-Filter(function(r)r$mapping$declared_pattern=="timestamp-no-zone"&&r$row_number==3,all_rows)[[1]]
  interval<-Filter(function(r)r$mapping$declared_pattern=="ymd-interval"&&r$row_number==2,all_rows)[[1]]
  expect_false(timestamp$assessment$time_validation)
  expect_false(interval$assessment$interval_order_validation)
  expect_equal(readBin(before$owned_path,"raw",n=file.info(before$owned_path)$size),original)
  expect_true(verify_input(repo,f$v$version_id)$ok)
  expect_equal(nrow(list_configurations(repo,f$v$version_id)),2)
})

test_that("a queued calendar run keeps its confirmed format after a later edit and repeats deterministically", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-calendar_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","workflow-frozen",families="dates")
  req<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  newer<-save_date_declarations(repo,req,list(list(table_id=req$preparation$tables[[1]]$table_id,
    columns=c(value=0),pattern_id="ymd-dash")),"tester")
  execute_validation_run(repo$root,op$operation_id,"workflow-first")
  first<-get_validation_result(repo,op$operation_id)
  expect_equal(first$config_id,f$cfg$config_id)
  expect_equal(first$families$calendar$mappings[[1]]$rows[[1]]$status,"impossible_date")
  # Repeat the exact old saved revision explicitly; it must not float to the
  # newer configuration, which remains available unchanged.
  second_id<-calendar_run(repo,f,"workflow-repeated")
  second<-get_validation_result(repo,second_id)
  expect_equal(second$families$calendar,first$families$calendar)
  expect_equal(query_validation_details(repo,second_id,"calendar")$records,
    query_validation_details(repo,op$operation_id,"calendar")$records)
  expect_equal(get_configuration(repo,newer$config_id)$validation_spec$date_mappings[[1]]$declared_pattern,"ymd-dash")
})

test_that("fresh Shiny filters reconcile a mixed saved source with SQL and retain original values", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-calendar_workflow_fixture(repo);saved_id<-calendar_run(repo,f,"workflow-ui")
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id,
      view="results",validation_result=saved_id,calendar_page_size="25",calendar_page=1,calendar_filter="impossible_date")
    expect_equal(validation$calendar$details()$records,
      query_validation_details(repo,saved_id,"calendar",status="impossible_date")$records)
    expect_equal(validation$calendar$details()$total,6)
    expect_match(output$calendar_saved_details,"30/02/2020",fixed=TRUE)
    session$setInputs(calendar_filter="valid_year")
    expect_equal(validation$calendar$details()$total,2)
    expect_match(output$calendar_saved_details,"0001",fixed=TRUE)
    session$setInputs(calendar_filter="valid_month_year")
    expect_equal(validation$calendar$details()$total,5)
    expect_match(output$calendar_saved_details,"no day was supplied or inferred",fixed=TRUE)
    session$setInputs(calendar_filter="",calendar_page=2)
    expect_equal(validation$calendar$details()$records,
      query_validation_details(repo,saved_id,"calendar",page=2,page_size=25)$records)
    expect_length(validation$calendar$details()$records,7)
    expect_match(output$validation_context,"Calendar rule snapshot hash",fixed=TRUE)
  })
})
