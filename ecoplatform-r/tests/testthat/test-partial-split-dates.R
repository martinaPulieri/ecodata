partial_rows <- function(result) result$mappings[[1]]$rows
partial_labels <- function(result) vapply(partial_rows(result), function(x) x$status, character(1))
partial_ids <- function(row) vapply(row$candidates, function(x) x$pattern_id, character(1))
test_that("separate month/year dates retain month precision and selected-component missingness", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("year,month\n2020,03\n2020,\n,03\n,\n2020,99\nNA,03\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_date_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    columns=c(month=1,year=0),pattern_id="split-month-year")),"tester")
  out<-run_date_validation(repo,f$v$version_id,cfg$config_id)
  rows<-partial_rows(out)
  expect_equal(partial_labels(out),c("recognised","incomplete","incomplete","missing","recognised","unrecognised"))
  expect_equal(rows[[1]]$original_values,list(month="03",year="2020"))
  expect_null(rows[[1]]$original_values$day)
  expect_equal(rows[[1]]$date_precision,"month")
  expect_equal(unlist(rows[[2]]$missing_components),"month")
  expect_equal(unlist(rows[[3]]$missing_components),"year")
  expect_false(out$calendar_validation)
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","partial-month-year",families="dates")
  execute_validation_run(repo$root,op$operation_id,"partial-worker")
  expect_equal(query_validation_details(repo,op$operation_id,"dates")$total,6)
  expect_equal(get_validation_summary(repo,op$operation_id)$date_counts$incomplete,2)
  saved<-get_validation_result(repo,op$operation_id);root<-repo$root
  close_repository(repo);repo<-open_repository(root);on.exit(close_repository(repo),add=TRUE)
  expect_equal(get_validation_result(repo,op$operation_id),saved)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("year-only component dates never invent a month or day", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("year\n2020\n0020\nNA\n20\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_date_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    columns=c(year=0),pattern_id="split-year")),"tester")
  out<-run_date_validation(repo,f$v$version_id,cfg$config_id)
  expect_equal(partial_labels(out),c("recognised","recognised","unrecognised","unrecognised"))
  expect_equal(partial_rows(out)[[2]]$original_values,list(year="0020"))
  expect_equal(partial_rows(out)[[1]]$date_precision,"year")
  expect_equal(partial_ids(partial_rows(out)[[1]]),"split-year")
  expect_error(new_date_mapping(request$preparation$tables[[1]]$schema,"bad","date",c(year=0),"user","tester","Evidence",TRUE,
    declared_pattern="split-numeric"),"structure")
})

test_that("partial component contracts reject incompatible patterns and retain legacy catalogues", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("year,id\n2020,a\n,b\n  ,c\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  table<-request$preparation$tables[[1]]$schema
  mapping<-new_date_mapping(table,"year","date",c(year=0),"user","tester","Selected year",TRUE,declared_pattern="split-year")
  expect_error(new_date_mapping(table,"bad","date",c(month=0),"user","tester","Evidence",TRUE),"roles")
  expect_error(new_date_mapping(table,"bad","date",c(year=0),"user","tester","Evidence",TRUE,
    date_order="YMD",date_order_evidence="Evidence"),"Split roles")
  expect_error(new_validation_spec(list(mapping),pattern_version="date-patterns-1.2"),"absent")
  for(version in c("date-patterns-0.1","date-patterns-1.0","date-patterns-1.1","date-patterns-1.2"))
    expect_false("split-year"%in%names(date_patterns(version)$patterns))
  expect_equal(date_patterns("date-patterns-1.3")$patterns[names(date_patterns("date-patterns-1.2")$patterns)],
    date_patterns("date-patterns-1.2")$patterns)
  cfg<-save_date_declarations(repo,request,list(list(table_id=table$table_id,columns=c(year=0),pattern_id="split-year")),"tester")
  rows<-partial_rows(run_date_validation(repo,f$v$version_id,cfg$config_id))
  expect_equal(vapply(rows,`[[`,character(1),"status"),c("recognised","missing","missing"))
  expect_equal(unlist(rows[[2]]$missing_components),"year")
  expect_equal(date_mapping_structure(cfg$validation_spec$date_mappings[[1]]),"split-year")
  expect_false(date_pattern_match(list(year="2020"),date_patterns("date-patterns-1.3")$patterns$`split-numeric`))
})

test_that("Shiny offers partial component structures and Run persists the selected precision", {
  local_workspace_tasks()
  for(structure in c("split-month-year","split-year")) {
    repo<-new_test_repo();f<-full_fixture(repo,write_fixture("year,month\n2020,03\n"))
    immediate<-function(repo,context){r<-prepare_date_information(repo,context$version_id,context$config$config_id,context$workspace_revision)
      list(is_alive=function()FALSE,get_result=function()r,kill=function()NULL)}
    launch<-function(repo,operation_id)execute_validation_run(repo$root,operation_id,"partial-shiny-worker")
    testthat::with_mocked_bindings({
      shiny::testServer(workspace_server,args=list(repo=repo),{
        session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id)
        session$setInputs(form_context=current_context()$token,inspect=1)
        session$setInputs(validation_families="dates");session$setInputs(date_next=list(token=current_context()$token));date_information$poll();session$flushReact()
        expect_match(output$date_information_fields$html,"Separate month and year",fixed=TRUE)
        expect_match(output$date_information_fields$html,"Year only",fixed=TRUE)
        session$setInputs(info_structure_1=structure,info_year_1="0",info_month_1="1")
        html<-output$info_formats_1$html
        expect_match(html,"Year field",fixed=TRUE)
        expect_false(grepl("Day field",html,fixed=TRUE))
        pattern<-if(structure=="split-year")"split-year" else "split-month-year"
        do.call(session$setInputs,stats::setNames(list(pattern),date_information$format_id(1,"components")))
        confirm_guided_workspace_review(session,guided_review,current_context()$token)
        session$setInputs(validation_families="dates",date_run=list(token=current_context()$token,request_id=date_information$local$request_id))
        id<-date_information$local$operation
        expect_false(is.null(id))
        if(!is.null(id)) {
          rows<-query_validation_details(repo,id,"dates")$records
          expect_equal(rows[[1]]$status,"recognised")
          expect_equal(rows[[1]]$date_precision,if(structure=="split-year")"year" else "month")
        }
      })
    },start_date_information_worker=immediate,start_validation_worker=launch,.package="ecodata")
  }
})
