test_that("Cleaning Next waits for a completed assessment without supported corrections", {
  repo<-new_test_repo();navigation<-0L
  f<-cleaning_fixture(repo,'id,place\n1,coast\n')
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="no-corrections")
  shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,validation_id=function()f$run,
    on_next=function()navigation<<-navigation+1L),{
    expect_match(output$next_action$html,"Next",fixed=TRUE)
    session$setInputs(next_step=1)
    expect_equal(navigation,1L)
    state$applying<-TRUE;session$flushReact()
    expect_match(output$next_action$html,"disabled",fixed=TRUE)
    session$setInputs(next_step=2)
    expect_equal(navigation,1L)
  })
})

test_that("workspace connects Cleaning Next to the Dataset selection tab", {
  local_workspace_tasks();repo<-new_test_repo();updates<-list();update<-shiny::updateTabsetPanel
  f<-cleaning_fixture(repo,'id,place\n1,coast\n')
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,validation_result=f$run,view="cleaning")
      session$setInputs(`cleaning-next_step`=1)
      expect_true(any(vapply(updates,function(x)identical(x$id,"view")&&identical(x$selected,"selection"),logical(1))))
    })
  },updateTabsetPanel=function(session,inputId,...){updates[[length(updates)+1L]]<<-c(list(id=inputId),list(...));update(session,inputId,...)},.package="shiny")
})

test_that("Cleaning offers Add new dataset independently of saved correction availability", {
  doc<-xml2::read_html(as.character(cleaning_ui("cleaning")))
  expect_length(xml2::xml_find_all(doc,"//*[@id='cleaning-add_dataset_action']"),1L)
  repo<-new_test_repo();called<-0L
  shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()shiny::req(FALSE),
    on_new_dataset=function()called<<-called+1L),{
    expect_match(output$add_dataset_action$html,"Add new dataset",fixed=TRUE)
    session$setInputs(add_new_dataset=1)
    expect_equal(called,1L)
    state$applying<-TRUE
    session$flushReact()
    expect_false(is.na(xml2::xml_attr(xml2::xml_find_first(xml2::read_html(output$add_dataset_action$html),"//button"),"disabled")))
    session$setInputs(add_new_dataset=2)
    expect_equal(called,1L)
  })
})

test_that("Add new dataset starts from an empty upload while preserving registered versions", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-cleaning_fixture(repo)
  child<-apply_whitespace_cleaning(repo,cleaning_test_preview(repo,f),"tester","add-dataset-child")
  execute_validation_run(repo$root,child$operation_id,"test")
  before<-list_inputs(repo);old_configs<-list_configurations(repo,f$v$version_id)
  old_upload<-data.frame(name="old.csv",size=10,type="text/csv",datapath=write_fixture())
  updates<-list();update<-shiny::updateTabsetPanel
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,upload=old_upload,
        validation_families="structure",view="cleaning")
      state$registered_upload<-hash_text(json_text(as.list(old_upload)))
      state$inspection<-list(old="preview")
      state$parser_proposal<-list(token=current_context()$token,parser=list())
      session$setInputs(`cleaning-add_new_dataset`=1)
      expect_true(state$adding_dataset)
      expect_null(selected_version())
      expect_null(state$inspection)
      expect_null(state$parser_proposal)
      expect_match(output$new_dataset_prompt$html,"Upload and register",fixed=TRUE)
      expect_true(any(vapply(updates,function(x)identical(x$id,"view")&&identical(x$selected,"config"),logical(1))))
      expect_equal(xml2::xml_attr(xml2::xml_find_first(xml2::read_html(output$upload_control$html),"//input[@type='file']"),"id"),session$ns("upload_1"))
      expect_gt(state$upload_revision,0L)
      # Until the fresh browser input echoes back, an old upload cannot be
      # registered under the new workflow by a delayed click.
      session$setInputs(register=1)
      expect_equal(list_inputs(repo),before)
      expect_equal(list_configurations(repo,f$v$version_id),old_configs)
      session$setInputs(resource="",config="")
      state$source_tick<-state$source_tick+1L;session$flushReact()
      expect_null(selected_version())
      # An upload started by the retired file widget may finish after reset.
      late<-data.frame(name="late-old-upload.csv",size=10,type="text/csv",datapath=write_fixture())
      session$setInputs(upload=late,register=2)
      expect_equal(list_inputs(repo),before)
      expect_true(state$adding_dataset)
      # Selecting an existing file is still an explicit way back to its saved context.
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      expect_false(state$adding_dataset)
      expect_equal(current_context()$version_id,f$v$version_id)
    })
  },updateTabsetPanel=function(session,inputId,...){updates[[length(updates)+1L]]<<-c(list(id=inputId),list(...));update(session,inputId,...)},.package="shiny")
})

test_that("fresh registration after Cleaning adds a dataset and selects its new context", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-cleaning_fixture(repo)
  before<-list_inputs(repo)
  path<-write_fixture('id,value\nNEW-001,3\n')
  upload<-data.frame(name="new-observations.csv",size=file.info(path)$size,type="text/csv",datapath=path)
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,view="cleaning")
    session$setInputs(`cleaning-add_new_dataset`=1)
    session$setInputs(resource="",config="",upload_1=upload,register=1)
    expect_false(state$adding_dataset)
    versions<-list_inputs(repo)
    expect_equal(nrow(versions),nrow(before)+1L)
    expect_true(all(before$version_id%in%versions$version_id))
    added<-setdiff(versions$version_id,before$version_id)
    expect_equal(state$preferred_version,added)
    resource<-get_input(repo,added)$resources$resource_id[1]
    cfg<-utils::tail(list_configurations(repo,added)$config_id,1)
    session$setInputs(resource=resource,config=cfg)
    expect_equal(current_context()$version_id,added)
    expect_equal(get_input(repo,added)$resources$original_name,"new-observations.csv")
    expect_equal(nrow(list_validation_runs(repo,added)),0L)
  })
})
