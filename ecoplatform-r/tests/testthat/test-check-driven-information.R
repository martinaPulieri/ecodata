test_that("an unopened workspace with no selected checks remains idle without a startup error", {
  local_workspace_tasks()
  repo<-new_test_repo()
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$flushReact()
    expect_null(state$notice)
    expect_equal(date_information$local$status,"idle")
    expect_null(date_information$local$process)
  })
})

test_that("Next with no selected checks does not start missing-information work", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('date,lat,lon\n2020-03-15,41,12\n'))
  starts<-0L
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1)
      session$setInputs(date_next=list(token=current_context()$token))
      expect_equal(starts,0L)
      expect_null(date_information$local$process)
      expect_null(date_information$local$request)
      expect_match(output$date_information_panel$html,"Select",ignore.case=TRUE)
      expect_false(grepl("Date structure",output$date_information_panel$html,fixed=TRUE))
      expect_null(output$geographic_information_panel)
      expect_equal(nrow(list_validation_runs(repo)),0L)
    })
  },start_date_information_worker=function(...) {starts<<-starts+1L;stop("Next must not start a worker")},.package="ecodata")
})

test_that("capability enrichment reuses server-owned tables and verifies their source context", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('date\n2020-03-15\n'))
  base<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="structure")
  testthat::with_mocked_bindings({
    expect_error(dates<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,
      families="dates",preparation=base$preparation),NA)
    if(exists("dates"))expect_length(dates$date_fields,1L)
  },read_validation_tables=function(...)stop("Cached source tables must not be read again"),.package="ecodata")
  writeBin(charToRaw("changed"),get_input(repo,f$v$version_id)$resources$owned_path)
  expect_error(prepare_date_information(repo,f$v$version_id,f$cfg$config_id,
    families="dates",preparation=base$preparation),"integrity")
})

test_that("a finished no-save run can be followed by different selected checks without duplicate submissions", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('value\na\na\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="structure")
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,validation_families="structure",inspect=1)
      date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
      session$setInputs(date_next=list(token=current_context()$token))
      click<-list(token=current_context()$token,request_id=date_information$local$request_id)
      session$setInputs(date_run=click)
      expect_equal(nrow(list_validation_runs(repo)),1L)
      session$setInputs(date_run=click)
      expect_equal(nrow(list_validation_runs(repo)),1L)
      session$setInputs(validation_families="duplicates",date_run=click)
      expect_equal(nrow(list_validation_runs(repo)),1L)
      item<-guided_review$selected()
      session$setInputs(review_confirm=list(token=current_context()$token,id=item$id,signature=item$signature))
      session$setInputs(date_run=click)
      expect_equal(nrow(list_validation_runs(repo)),2L)
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),2L) # duplicate definitions are saved with their run
      expect_true(verify_input(repo,f$v$version_id)$ok)
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"check-flow-repeat"),.package="ecodata")
})

test_that("non-date preparation never assesses dates or infers formats and ZIP linkage stays scoped", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('date,lat,lon\n2020-03-15,41,12\n'))
  testthat::with_mocked_bindings({
    for(families in list("geography","structure","duplicate_check")){
      expect_error(r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families=families),NA)
      if(!exists("r"))next
      expect_null(r$date_fields)
      expect_length(r$prerequisites$dates,0L);expect_length(r$prerequisites$linkage,0L)
      expect_true("tables"%in%unlist(r$information_capabilities))
      expect_false(any(vapply(r$questions,function(q)q$type%in%c("date_mapping","linkage_mapping","archive_linkage"),logical(1))))
      rm(r)
    }
  },date_prerequisites=function(...)stop("Unselected dates assessed"),
    infer_date_format=function(...)stop("Unselected date formats inferred"),
    linkage_prerequisites=function(...)stop("Unselected linkage assessed"),.package="ecodata")
  archive<-full_fixture(repo,plain_zip_fixture())
  testthat::with_mocked_bindings({
    expect_error(r<-prepare_date_information(repo,archive$v$version_id,archive$cfg$config_id,families="geography"),NA)
    if(exists("r"))expect_false(any(vapply(r$questions,function(q)q$type=="archive_linkage",logical(1))))
  },plain_archive_linkage_prerequisites=function(...)stop("Unselected archive linkage assessed"),
    date_prerequisites=function(...)stop("Unselected dates assessed"),.package="ecodata")
})

test_that("check selection prepares once, caches compatible fields and scopes additional date work", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('date,lat,lon\n2020-03-15,41,12\n'))
  launches<-list()
  immediate<-function(repo,context){
    launches[[length(launches)+1L]]<<-context$information_families
    result<-prepare_date_information(repo,context$version_id,context$config$config_id,context$workspace_revision,families=context$information_families)
    list(is_alive=function()FALSE,get_result=function()result,kill=function()NULL)
  }
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1)
      session$setInputs(date_next=list(token=current_context()$token))
      expect_length(launches,0L)
      session$setInputs(validation_families="geography")
      session$setInputs(date_next=list(token=current_context()$token))
      date_information$poll();session$flushReact()
      expect_length(launches,1L);expect_setequal(unlist(launches[[1]]),"geography")
      expect_null(date_information$local$request$date_fields)
      expect_match(output$geographic_information_panel$html,"Geographic field confirmation",fixed=TRUE)
      geographic_before<-output$geographic_information_panel$html
      expect_false(grepl("Date structure",output$date_information_panel$html,fixed=TRUE))
      session$setInputs(validation_families=c("geography","duplicate_check"))
      expect_length(launches,1L)
      session$setInputs(validation_families=c("geography","dates"))
      date_information$poll();session$flushReact()
      expect_length(launches,2L);expect_true("dates"%in%unlist(launches[[2]]))
      expect_match(output$date_information_fields$html,"Date structure",fixed=TRUE)
      fields_before<-output$date_information_fields$html
      session$setInputs(info_structure_1="single",info_fields_1="0")
      do.call(session$setInputs,stats::setNames(list("ymd-dash"),date_information$format_id(1,0)))
      request_id<-date_information$local$request_id
      session$setInputs(validation_families=c("dates","structure"))
      expect_length(launches,2L);expect_identical(date_information$local$request_id,request_id)
      expect_identical(output$geographic_information_panel$html,geographic_before)
      expect_equal(input[[date_information$format_id(1,0)]],"ymd-dash")
      expect_identical(output$date_information_fields$html,fields_before)
      session$setInputs(validation_families=c("dates","structure","linkage"))
      date_information$poll();session$flushReact()
      expect_length(launches,3L);expect_false("dates"%in%unlist(launches[[3]]))
      expect_equal(input[[date_information$format_id(1,0)]],"ymd-dash")
      expect_identical(date_information$local$request_id,request_id)
      expect_identical(output$date_information_fields$html,fields_before)
      session$setInputs(validation_families=character())
      expect_false(grepl("Date structure",output$date_information_panel$html,fixed=TRUE))
      expect_identical(output$geographic_information_panel$html,geographic_before)
      session$setInputs(validation_families="duplicates")
      expect_length(launches,3L)
      session$setInputs(date_next=list(token=current_context()$token))
      expect_length(launches,3L)
    })
  },start_date_information_worker=immediate,.package="ecodata")
})

test_that("rapid selection changes discard obsolete workers and incomplete review blocks writes", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('date\n2020-03-15\n'))
  workers<-list()
  pending<-function(repo,context){
    control<-new.env(parent=emptyenv());control$alive<-TRUE;control$killed<-FALSE;control$reads<-0L
    result<-prepare_date_information(repo,context$version_id,context$config$config_id,
      context$workspace_revision,families=context$information_families,preparation=context$information_preparation)
    workers[[length(workers)+1L]]<<-control
    list(is_alive=function()control$alive,kill=function(){control$alive<-FALSE;control$killed<-TRUE},
      get_result=function(){control$reads<-control$reads+1L;result})
  }
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1)
      session$setInputs(validation_families="geography")
      session$setInputs(date_next=list(token=current_context()$token))
      click<-list(token=current_context()$token,request_id=date_information$local$request_id)
      session$setInputs(date_run=click)
      expect_equal(nrow(list_validation_runs(repo)),0L)
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
      session$setInputs(validation_families="dates")
      expect_true(workers[[1]]$killed);expect_equal(workers[[1]]$reads,0L)
      workers[[2]]$alive<-FALSE;date_information$poll();session$flushReact()
      expect_equal(workers[[2]]$reads,1L)
      expect_true("dates"%in%prepared_information_capabilities(date_information$local$request))
      session$setInputs(validation_families=character())
      expect_null(date_information$local$process)
      expect_null(state$validation_information_request())
      expect_false(grepl("Date structure",output$date_information_panel$html,fixed=TRUE))
    })
  },start_date_information_worker=pending,.package="ecodata")
})
