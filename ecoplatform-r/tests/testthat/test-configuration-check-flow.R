test_that("check selection including units belongs to Configuration", {
  local_workspace_tasks()
  doc <- xml2::read_html(as.character(workspace_ui()))
  config <- xml2::xml_find_first(doc,"//*[@data-value='config' and contains(@class,'tab-pane')]")
  review <- xml2::xml_find_first(doc,"//*[@data-value='clarifications' and contains(@class,'tab-pane')]")
  expect_length(xml2::xml_find_all(config,".//*[@id='workspace-validation_families']"),1L)
  expect_length(xml2::xml_find_all(config,".//input[@value='units']"),1L)
  expect_length(xml2::xml_find_all(review,".//*[@id='workspace-validation_families']"),0L)
  expect_length(xml2::xml_find_all(doc,".//*[@id='workspace-units-enabled' or @id='workspace-units-prepare']"),0L)
})

test_that("Configuration renders at most ten preview records", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture(paste(c("id,value",paste0(sprintf("%03d",1:15),",x")),collapse="\n")))
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
    session$setInputs(form_context=current_context()$token,inspect=1)
    doc<-xml2::read_html(output$preview_table)
    expect_equal(length(xml2::xml_find_all(doc,"//tbody/tr")),10L)
    expect_match(xml2::xml_text(doc),"010",fixed=TRUE)
    expect_false(grepl("011",xml2::xml_text(doc),fixed=TRUE))
    expect_equal(nrow(state$inspection$resources[[1]]$tables[[1]]$preview),15L)
  })
})

test_that("Next starts selected information work and shared unit preparation", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("date,value,unit\n2020-03-15,2,mm\n"))
  launches<-list();control<-new.env();control$alive<-TRUE
  worker<-function(repo,context){
    launches[[length(launches)+1L]]<<-context$information_families
    result<-prepare_date_information(repo,context$version_id,context$config$config_id,
      context$workspace_revision,families=context$information_families)
    list(is_alive=function()control$alive,kill=function(){control$alive<-FALSE},get_result=function()result)
  }
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1,validation_families=c("dates","units"))
      expect_length(launches,0L)
      session$setInputs(date_next=list(token="stale"))
      expect_length(launches,0L)
      session$setInputs(date_next=list(token=current_context()$token))
      expect_length(launches,1L);expect_setequal(launches[[1]],c("dates","units"))
      expect_equal(date_information$local$status,"checking")
      expect_match(output$date_information_panel$html,"progressbar",fixed=TRUE)
      expect_null(unit_information$local$preparation)
      expect_error(state$unit_overview_collect(),"Load unit information")
      control$alive<-FALSE;date_information$poll();session$flushReact()
      expect_equal(date_information$local$status,"ready")
      expect_identical(unit_information$local$preparation$config_id,f$cfg$config_id)
      expect_length(unit_information$local$plans,1L)
      expect_equal(nrow(list_validation_runs(repo)),0L)
      session$setInputs(date_next=list(token=current_context()$token))
      expect_length(launches,1L)
      session$setInputs(validation_families="dates")
      expect_null(state$unit_overview_collect())
      expect_null(unit_information$local$preparation)
    })
  },start_date_information_worker=worker,.package="ecodata")
})

test_that("switching files cancels preparation and requires Next again", {
  local_workspace_tasks()
  repo<-new_test_repo();a<-full_fixture(repo,write_fixture());b<-full_fixture(repo,write_fixture())
  worker<-new.env();worker$killed<-FALSE;launches<-0L
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=a$v$resource_ids[1],config=a$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1,validation_families="structure")
      session$setInputs(date_next=list(token=current_context()$token))
      expect_equal(launches,1L)
      session$setInputs(resource=b$v$resource_ids[1],config=b$cfg$config_id)
      expect_true(worker$killed)
      expect_false(date_information$local$started)
      expect_null(date_information$local$process)
      expect_null(date_information$local$request)
      session$setInputs(form_context=current_context()$token,inspect=1)
      expect_equal(launches,1L)
    })
  },start_date_information_worker=function(...){launches<<-launches+1L
    list(is_alive=function()TRUE,kill=function(){worker$killed<-TRUE},get_result=function()stop("Obsolete worker must not be read"))},.package="ecodata")
})

test_that("a new reading revision preserves choices but waits for Next", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture());launches<-0L
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1,validation_families="structure")
      session$setInputs(date_next=list(token=current_context()$token))
      expect_equal(launches,1L)
      saved<-save_configuration(repo,f$v$version_id,parsers=f$cfg$parsers,expected_revision=1L,actor_id="tester")
      session$setInputs(config=saved$config_id)
      session$setInputs(form_context=current_context()$token,inspect=2)
      expect_identical(input$validation_families,"structure")
      expect_false(date_information$local$started)
      expect_equal(launches,1L)
      session$setInputs(date_next=list(token=current_context()$token))
      expect_equal(launches,2L)
    })
  },start_date_information_worker=function(...){launches<<-launches+1L
    list(is_alive=function()TRUE,kill=function()NULL,get_result=function()stop("Worker is still running"))},.package="ecodata")
})
