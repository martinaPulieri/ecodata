test_that("cleaning reports actual publication stages and downloads the saved bytes", {
  repo<-new_test_repo();f<-cleaning_fixture(repo);p<-cleaning_test_preview(repo,f)
  stages<-character()
  result<-apply_whitespace_cleaning(repo,p,"tester","delivery",progress=function(stage)stages<<-c(stages,stage))
  expect_equal(stages,c("checking","trimming","saving","saved"))
  info<-cleaning_download_info(repo,result$version_id)
  expect_match(info$filename,"cleaned.*[.]csv$")
  target<-tempfile();cleaning_download(repo,result$version_id,target)
  manifest<-get_input(repo,result$version_id)
  expect_identical(readBin(target,"raw",file.info(target)$size),readBin(manifest$resources$owned_path[1],"raw",manifest$resources$size_bytes[1]))
  expect_error(cleaning_download_info(repo,f$v$version_id),"cleaned")
  writeBin(charToRaw("tampered"),manifest$resources$owned_path[1])
  expect_error(cleaning_download(repo,result$version_id,tempfile()),"integrity")
})

test_that("Apply and validate exposes real pending and terminal progress and a download", {
  repo<-new_test_repo();f<-cleaning_fixture(repo)
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="delivery")
  pending<-TRUE
  testthat::with_mocked_bindings({
    shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,validation_id=function()f$run),{
      session$setInputs(table=f$table$table_id)
      payload<-confirm_cleaning_groups(session,state)
      session$setInputs(apply=payload)
      expect_true(state$applying)
      expect_match(output$workflow$html,"progressbar",fixed=TRUE)
      session$setInputs(apply=payload)
      expect_equal(nrow(list_inputs(repo)),2L)
      pending<<-FALSE
      poll_application()
      expect_false(state$applying)
      expect_false(is.null(state$last_application$version_id))
      session$flushReact()
      expect_match(output$workflow$html,"Waiting for validation|Validating")
      expect_false(grepl("Download cleaned dataset",output$workflow$html,fixed=TRUE))
      session$setInputs(apply=payload)
      expect_equal(nrow(list_inputs(repo)),2L)
      expect_match(output$review_action$html,"disabled",fixed=TRUE)
      execute_validation_run(repo$root,state$last_application$operation_id,"delivery-test")
      poll_application()
      session$flushReact()
      expect_match(output$workflow$html,"Cleaning and validation complete")
      expect_match(output$workflow$html,"Download cleaned dataset",fixed=TRUE)
    })
  },start_cleaning_worker=function(repo,preview,actor_id,request_id){
    result<-apply_whitespace_cleaning(repo,preview,actor_id,request_id)
    list(result=result)
  },poll_cleaning_worker=function(worker)if(pending)list(status="running",stage="trimming") else list(status="completed",result=worker$result),
  start_validation_worker=function(...)NULL,.package="ecodata")
})

test_that("worker failure recovers a published version by the same request ID", {
  repo<-new_test_repo();f<-cleaning_fixture(repo);p<-cleaning_test_preview(repo,f)
  result<-apply_whitespace_cleaning(repo,p,"tester","crash-after-save")
  progress_file<-tempfile();saveRDS("saved",progress_file)
  worker<-list(root=repo$root,preview=p,actor_id="tester",request_id="crash-after-save",progress_file=progress_file,
    process=list(is_alive=function()FALSE,get_result=function()stop("child exited after publication")))
  recovered<-poll_cleaning_worker(worker)
  expect_equal(recovered$status,"completed")
  expect_equal(recovered$result$version_id,result$version_id)
  expect_equal(nrow(list_inputs(repo)),2L)
  expect_false(file.exists(progress_file))
})

test_that("detached cleaning is supervised to completion and validation is launched", {
  repo<-new_test_repo();f<-cleaning_fixture(repo);p<-cleaning_test_preview(repo,f)
  result<-apply_whitespace_cleaning(repo,p,"tester","disconnect")
  pending<-TRUE;scheduled<-NULL;launched<-NULL
  worker<-list(root=repo$root)
  testthat::with_mocked_bindings({
    detach_cleaning_worker(worker,schedule=function(fn,delay)scheduled<<-fn)
    expect_true(is.function(scheduled))
    pending<-FALSE;scheduled()
    expect_equal(launched,result$operation_id)
  },poll_cleaning_worker=function(worker)if(pending)list(status="running",stage="saving") else list(status="completed",result=result),
    start_validation_worker=function(repo,operation_id)launched<<-operation_id,.package="ecodata")
})

test_that("a cleaned version is selected even if the inventory was refreshed before completion", {
  repo<-new_test_repo();f<-cleaning_fixture(repo);p<-cleaning_test_preview(repo,f)
  derived<-apply_whitespace_cleaning(repo,p,"tester","selection-handoff")
  updates<-list()
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      updates<<-list()
      state$preferred_version<-derived$version_id
      state$source_tick<-state$source_tick+1L
      session$flushReact()
      expect_true(length(updates)>0)
      if(length(updates))expect_equal(tail(updates,1)[[1]],get_input(repo,derived$version_id)$resources$resource_id[1])
    })
  },updateSelectInput=function(session,inputId,label=NULL,choices=NULL,selected=NULL,...){
    if(inputId=="resource")updates[[length(updates)+1L]]<<-selected
  },.package="shiny")
})

test_that("multiple saved resources download together without changing their bytes", {
  skip_if_not_installed("zip")
  repo<-new_test_repo();a<-write_fixture('id,place\n1," coast "\n');b<-write_fixture('id,name\n2,fish\n')
  v<-register_input(c(a,b),list(),repo,original_names=c("a.csv","b.csv"));cfg<-make_config(repo,v$version_id)
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","bundle",families="structure")
  execute_validation_run(repo$root,run$operation_id,"test")
  table<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
  p<-prepare_whitespace_cleaning(repo,v$version_id,cfg$config_id,table$table_id,1L,run$operation_id)
  result<-apply_whitespace_cleaning(repo,p,"tester","bundle-cleaning")
  target<-tempfile(fileext=".zip");cleaning_download(repo,result$version_id,target)
  expect_equal(cleaning_download_info(repo,result$version_id)$filename,"cleaned_dataset.zip")
  entries<-utils::unzip(target,list=TRUE)$Name
  expect_equal(entries,c("001_a.csv","002_b.csv"))
  resources<-get_input(repo,result$version_id)$resources
  for(i in seq_along(entries))expect_identical(read_member(target,entries[i],1e6),readBin(resources$owned_path[i],"raw",resources$size_bytes[i]))
})

test_that("failure after saving keeps download hidden and a context switch never hijacks navigation", {
  repo<-new_test_repo();f<-cleaning_fixture(repo);other<-cleaning_fixture(repo)
  ctx0<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="source")
  changed<-FALSE;called<-FALSE;pending<-TRUE;results_seen<-"not-called"
  testthat::with_mocked_bindings({
    shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function(){if(changed)modifyList(ctx0,list(version_id=other$v$version_id,config=other$cfg,token="other")) else ctx0},
      validation_id=function()f$run,on_applied=function(x)called<<-TRUE,on_results=function(x)results_seen<<-x),{
      session$setInputs(table=f$table$table_id);session$setInputs(apply=confirm_cleaning_groups(session,state))
      changed<<-TRUE;pending<<-FALSE;poll_application();session$flushReact()
      expect_false(called)
      session$setInputs(results=1)
      expect_null(results_seen)
      expect_match(state$application$error,"validation unavailable",fixed=TRUE)
      expect_false(grepl("Download cleaned dataset",output$workflow$html,fixed=TRUE))
      changed<<-FALSE
      # Explicitly invalidate the context-free test output after returning.
      state$application<-modifyList(state$application,list(stage="saved"));session$flushReact()
      expect_false(grepl("Download cleaned dataset",output$workflow$html,fixed=TRUE))
      expect_match(output$workflow$html,"needs attention",fixed=TRUE)
    })
  },start_cleaning_worker=function(repo,preview,actor_id,request_id){
    result<-apply_whitespace_cleaning(repo,preview,actor_id,request_id);result$operation_id<-NULL;result$validation_error<-"validation unavailable";list(result=result)
  },poll_cleaning_worker=function(worker)if(pending)list(status="running",stage="saving") else list(status="completed",result=worker$result),.package="ecodata")
})
