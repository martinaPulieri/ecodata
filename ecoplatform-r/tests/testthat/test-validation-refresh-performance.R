test_that("lightweight cancellation reads see committed receipts across connections", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,full_archive())
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","light-cancel",0L)
  other<-open_repository(repo$root);withr::defer(close_repository(other))
  expect_false(validation_cancel_requested(repo,op$operation_id))
  cancel_validation_run(other,op$operation_id,"other-session")
  expect_true(validation_cancel_requested(repo,op$operation_id))
  expect_error(validation_cancel_requested(repo,"unknown-run"),"Unknown validation operation")
})

test_that("a running worker observes cancellation during parsing and saves no partial rows", {
  local_workspace_tasks()
  repo<-new_test_repo()
  f<-full_fixture(repo,write_fixture(paste0("id,date\n",paste(rep("1,2020-03-15\n",600),collapse=""))))
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","cancel-scan",0L,families="structure")
  other<-open_repository(repo$root);withr::defer(close_repository(other))
  read_cancel<-validation_cancel_requested;calls<-0L
  testthat::with_mocked_bindings({
    execute_validation_run(repo$root,op$operation_id,"scan-worker")
  },validation_cancel_requested=function(repo,operation_id){
    calls<<-calls+1L
    if(calls==4L)cancel_validation_run(other,operation_id,"other-session")
    read_cancel(repo,operation_id)
  },.package="ecodata")
  expect_gte(calls,4L)
  expect_equal(get_validation_run(repo,op$operation_id)$status,"cancelled")
  expect_equal(query_validation_details(repo,op$operation_id,"findings")$total,0)
  expect_equal(DBI::dbGetQuery(repo$con,"SELECT count(*) AS n FROM validation_rows")$n,0)
})

test_that("unchanged refreshes avoid full run reads and result queries", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,full_archive())
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","idle-refresh",0L)
  execute_validation_run(repo$root,op$operation_id,"idle-worker")
  reads<-new.env();reads$run<-0L;reads$summary<-0L;reads$issues<-0L
  read_run<-get_validation_run;read_summary<-get_validation_summary;read_issues<-query_results_issues
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,
        validation_result=op$operation_id,validation_detail="findings")
      validation$refresh();validation$summary();validation$issues()
      before<-as.list(reads)
      for(i in 1:5){validation$refresh(force=FALSE);session$flushReact();validation$summary();validation$issues()}
      expect_identical(as.list(reads),before)
      session$elapse(1600);validation$summary();validation$issues()
      expect_identical(as.list(reads),before)
    })
  },get_validation_run=function(...) {reads$run<-reads$run+1L;read_run(...)},
    get_validation_summary=function(...) {reads$summary<-reads$summary+1L;read_summary(...)},
    query_results_issues=function(...) {reads$issues<-reads$issues+1L;read_issues(...)},.package="ecodata")
})

test_that("refresh detects same-connection and other-session progress and completion", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,full_archive())
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","live-refresh",0L)
  other<-open_repository(repo$root);withr::defer(close_repository(other))
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,validation_result=op$operation_id)
    validation$refresh()
    expect_equal(validation$summary()$run$status,"queued")
    expect_true(claim_validation_run(other,op$operation_id,"other-worker"))
    validation_progress(other,op$operation_id,"other-worker","dates","running","Progress from other session")
    validation$refresh(force=FALSE);session$flushReact()
    expect_equal(validation$summary()$run$status,"running")
    expect_match(output$validation_progress,"Progress from other session")
    cancel_validation_run(repo,op$operation_id,"tester")
    validation$refresh(force=FALSE);session$flushReact()
    expect_true(validation$summary()$run$cancel_requested)
    expect_true(validation$local$active_run$cancel_requested)
  })
})

test_that("completed historical results stay cached while another run progresses", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,full_archive())
  old<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","old-refresh",0L)
  execute_validation_run(repo$root,old$operation_id,"old-worker")
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","new-refresh",0L)
  reads<-0L;read_summary<-get_validation_summary
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,validation_result=old$operation_id)
      validation$refresh();before<-validation$summary();count<-reads
      expect_true(claim_validation_run(repo,op$operation_id,"new-worker"))
      validation$refresh(force=FALSE);session$flushReact()
      expect_identical(validation$summary(),before)
      expect_equal(reads,count)
      expect_equal(validation$local$active_run$status,"running")
      session$setInputs(validation_result=op$operation_id)
      expect_equal(validation$summary()$run$status,"running")
    })
  },get_validation_summary=function(...) {reads<<-reads+1L;read_summary(...)},.package="ecodata")
})

test_that("timer refresh exposes another worker's final results without a manual refresh", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,full_archive())
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","finish-refresh",0L)
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,
      validation_result=op$operation_id,validation_detail="date_checks")
    expect_equal(validation$summary()$run$status,"queued")
    expect_equal(validation$issues()$total,0)
    execute_validation_run(repo$root,op$operation_id,"other-worker")
    session$elapse(900)
    expect_equal(validation$summary()$run$status,"completed_with_limitations",
      info=utils::tail(get_validation_run(repo,op$operation_id)$events$reason,1))
    expect_equal(validation$summary()$date_counts$recognised,1)
    expect_gt(validation$issues()$total,0)
  })
})

test_that("switching results after a timer resets a view absent from the newly selected run", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,full_archive())
  a<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","select-date",0L,families="dates")
  b<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","select-structure",0L,families="structure")
  messages<-list();update<-shiny::updateSelectInput
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,
        validation_result=a$operation_id,validation_detail="date_checks")
      validation$refresh();session$flushReact();session$elapse(1700)
      messages<<-list()
      session$setInputs(validation_result=b$operation_id)
      expect_equal(validation$summary()$run$operation_id,b$operation_id)
      expect_true(any(vapply(messages,function(m)identical(m$selected,"findings"),logical(1))))
    })
  },updateSelectInput=function(session,inputId,...) {
    if(identical(inputId,"validation_detail"))messages[[length(messages)+1L]]<<-list(...)
    update(session,inputId,...)
  },.package="shiny")
})
