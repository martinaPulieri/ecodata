task_process_fixture<-function(value=NULL,alive=FALSE,error=NULL){
  p<-new.env(parent=emptyenv());p$alive<-alive;p$killed<-FALSE
  p$is_alive<-function()p$alive
  p$ready<-function()!p$alive
  p$get_result<-function(){if(!is.null(error))stop(error);value}
  p$kill<-function(){p$killed<-TRUE;p$alive<-FALSE}
  p
}

test_that("workspace background controller returns immediately and gates duplicate work",{
  p<-task_process_fixture("done",TRUE);starts<-0L;ended<-NULL;accepted<-NULL;errors<-character()
  testthat::with_mocked_bindings({
    jobs<-workspace_task_controller(NULL,list(onSessionEnded=function(fn)ended<<-fn),
      function(e)errors<<-c(errors,conditionMessage(e)))
    jobs$start("detect",list(),function()TRUE,function(x)accepted<<-x)
    expect_true(shiny::isolate(jobs$busy()));expect_null(accepted)
    expect_error(jobs$start("detect",list(),function()TRUE,identity),"already")
    expect_equal(starts,1L);p$alive<-FALSE;jobs$poll()
    expect_identical(accepted,"done");expect_false(shiny::isolate(jobs$busy()))
    expect_length(errors,0L)
  },start_workspace_task=function(...){starts<<-starts+1L;p},.package="ecodata")
})

test_that("obsolete reads stop while mutating jobs finish without changing the new context",{
  for(mutating in c(FALSE,TRUE)){
    p<-task_process_fixture("old",TRUE);current<-TRUE;accepted<-FALSE;ended<-NULL
    testthat::with_mocked_bindings({
      jobs<-workspace_task_controller(NULL,list(onSessionEnded=function(fn)ended<<-fn),stop)
      jobs$start("inspect",list(),function()current,function(x)accepted<<-TRUE,mutating)
      current<-FALSE;jobs$poll()
      expect_identical(p$killed,!mutating)
      p$alive<-FALSE;jobs$poll();expect_false(accepted)
      expect_false(shiny::isolate(jobs$busy()))
    },start_workspace_task=function(...)p,.package="ecodata")
  }
})

test_that("disconnect retains mutating work and errors clear the busy state",{
  for(mutating in c(FALSE,TRUE)){
    p<-task_process_fixture(NULL,TRUE);ended<-NULL
    testthat::with_mocked_bindings({
      jobs<-workspace_task_controller(NULL,list(onSessionEnded=function(fn)ended<<-fn),stop)
      jobs$start("inspect",list(),function()TRUE,identity,mutating);ended()
      expect_identical(p$killed,!mutating)
      expect_false(shiny::isolate(jobs$busy()))
    },start_workspace_task=function(...)p,.package="ecodata")
  }
  p<-task_process_fixture(error="worker failed");errors<-character()
  testthat::with_mocked_bindings({
    jobs<-workspace_task_controller(NULL,list(onSessionEnded=function(fn)NULL),function(e)errors<<-conditionMessage(e))
    jobs$start("inspect",list(),function()TRUE,identity)
    expect_match(errors,"worker failed");expect_false(shiny::isolate(jobs$busy()))
  },start_workspace_task=function(...)p,.package="ecodata")
})

test_that("background services preserve preview values and reject stale configurations",{
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id,value\n001,"a,b"\n002,"line\nbreak"\n'))
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[[1]],config=f$cfg,workspace_revision=0L)
  request<-list(context=ctx,actor="tester")
  expected<-inspect_input(ctx$version_id,ctx$config$config_id,repo)
  got<-run_workspace_task(repo,"inspect",request)
  expect_identical(got$inspection,expected)
  expect_identical(get_operation(repo,got$operation_id)$events$status,c("queued","running","completed"))
  newer<-save_configuration(repo,ctx$version_id,actor_id="tester",expected_revision=f$cfg$revision)
  expect_error(run_workspace_task(repo,"prepare_units",request),"latest|changed|stale")
  request$context$config<-newer
  expect_identical(run_workspace_task(repo,"prepare_units",request),
    read_validation_tables(repo,ctx$version_id,newer$config_id,expected_workspace_revision=0L))
})

test_that("workspace preview completion cannot populate a newly selected source",{
  repo<-new_test_repo();a<-full_fixture(repo,write_fixture("a\n1\n"));b<-full_fixture(repo,write_fixture("b\n2\n"))
  process<-task_process_fixture(alive=TRUE);captured<-new.env()
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=a$v$resource_ids[[1]],config=a$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1)
      expect_true(jobs$busy());expect_null(state$inspection)
      expect_match(output$notice$html,"Generating preview")
      session$setInputs(resource=b$v$resource_ids[[1]],config=b$cfg$config_id)
      result<-run_workspace_task(repo,"inspect",captured$request)
      process$get_result<-function()result;process$alive<-FALSE;jobs$poll()
      expect_null(state$inspection);expect_false(jobs$busy())
      expect_equal(nrow(get_operation(repo,result$operation_id)$events),3L)
    })
  },start_workspace_task=function(repo,kind,request){
    captured$request<-request;process
  },.package="ecodata")
})

test_that("real task workers use their own connection and the unchanged reader",{
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id,value\n001,"a,b"\n002,"line\nbreak"\n'))
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[[1]],config=f$cfg,workspace_revision=0L)
  expected<-read_validation_tables(repo,ctx$version_id,ctx$config$config_id,expected_workspace_revision=0L)
  p<-NULL
  testthat::with_mocked_bindings({
    p<-start_workspace_task(repo,"prepare_units",list(context=ctx))
  },read_validation_tables=function(...)stop("Main process reader must not run"),.package="ecodata")
  on.exit(if(!is.null(p)&&p$is_alive())p$kill(),add=TRUE)
  deadline<-Sys.time()+60
  while(!p$ready()&&Sys.time()<deadline)Sys.sleep(.05)
  expect_true(p$ready());expect_identical(p$get_result(),expected)
})

test_that("registration owns a pin before a session can remove the upload",{
  repo<-new_test_repo();path<-write_fixture("a,b\n1,2\n");bytes<-readBin(path,"raw",n=file.info(path)$size)
  upload<-data.frame(name="input.csv",size=length(bytes),type="text/csv",datapath=path)
  pinned<-pin_workspace_upload(repo,upload)
  on.exit(unlink(pinned$datapath),add=TRUE)
  unlink(path)
  expect_identical(readBin(pinned$datapath,"raw",n=length(bytes)),bytes)
  result<-register_uploaded_inputs(repo,pinned,"input.csv","tester")
  expect_true(verify_input(repo,result$version_id)$ok)
})

test_that("workspace submission guards serialize pending/latest checks without changing direct calls",{
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("a\n1\n"))
  repo$workspace_submission_guard<-TRUE
  a<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","one",0L,families="structure")
  expect_identical(submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","one",0L,families="structure"),a)
  expect_error(submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","two",0L,families="structure"),"already queued")
  cancel_validation_run(repo,a$operation_id,"tester")
  save_configuration(repo,f$v$version_id,actor_id="tester",expected_revision=f$cfg$revision)
  expect_error(submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","three",0L,families="structure"),"latest")
  repo$workspace_submission_guard<-NULL
  expect_error(submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","direct",0L,families="structure"),NA)
})

test_that("late detection cannot overwrite changed form settings or a new configuration",{
  for(change in c("form","configuration")){
    repo<-new_test_repo();f<-full_fixture(repo,write_fixture("a,b\n1,2\n"))
    p<-task_process_fixture(alive=TRUE)
    testthat::with_mocked_bindings({
      shiny::testServer(workspace_server,args=list(repo=repo),{
        session$setInputs(resource=f$v$resource_ids[[1]],config=f$cfg$config_id)
        session$setInputs(form_context=current_context()$token,detect=1)
        expect_true(jobs$busy())
        if(change=="form")session$setInputs(delimiter=";") else
          save_configuration(repo,f$v$version_id,actor_id="other",expected_revision=f$cfg$revision)
        jobs$poll()
        expect_true(p$killed);expect_null(state$parser_proposal)
      })
    },start_workspace_task=function(...)p,.package="ecodata")
  }
})

test_that("workspace validation children retain existing crash recovery even before a receipt",{
  for(claimed in c(FALSE,TRUE)){
    repo<-new_test_repo();f<-full_fixture(repo,write_fixture("a\n1\n"))
    request_id<-paste0("recovery-",claimed);token<-paste0("task-",claimed)
    op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester",request_id,0L,families="structure")
    if(claimed)expect_true(claim_validation_run(repo,op$operation_id,token))
    p<-task_process_fixture(error="Child stopped")
    assign(token,list(process=p,receipt=tempfile(),kind="submit",root=repo$root,
      request_id=request_id,uploads=character()),workspace_task_processes)
    # Reproduce the old supervisor's inability to see a workspace child.
    testthat::with_mocked_bindings({
      refresh_validation_workers(repo)
      expect_true(get_validation_run(repo,op$operation_id)$status%in%c("queued","running"))
    },track_workspace_validations=function(...)NULL,.package="ecodata")
    testthat::with_mocked_bindings(refresh_validation_workers(repo),validation_claim_alive=function(...)FALSE,.package="ecodata")
    expect_identical(get_validation_run(repo,op$operation_id)$status,if(claimed)"interrupted" else "failed")
    expect_false(exists(token,workspace_task_processes,inherits=FALSE))
    expect_false(exists(paste(repo$root,op$operation_id,sep="|"),validation_workers,inherits=FALSE))
  }
})

test_that("registration completion preserves navigation made while it was pending",{
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("existing\n1\n"))
  path<-write_fixture("new\n2\n");upload<-data.frame(name="new.csv",size=file.info(path)$size,type="text/csv",datapath=path)
  p<-task_process_fixture(alive=TRUE);captured<-new.env()
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(upload=upload,register=1)
      expect_true(jobs$busy())
      session$setInputs(resource=f$v$resource_ids[[1]],config=f$cfg$config_id)
      result<-run_workspace_task(repo,"register",captured$request)
      p$get_result<-function()result;p$alive<-FALSE;jobs$poll()
      expect_null(state$preferred_version)
      expect_identical(current_context()$version_id,f$v$version_id)
      expect_equal(nrow(list_workspace_inputs(repo)),2L)
    })
  },start_workspace_task=function(repo,kind,request){captured$request<-request;p},.package="ecodata")
})
