# Step 5 replaces Step 4's transient delivery contract with atomic saved output.
test_that("ordinary Shiny Run saves calendar results and exposes separate SQL filters", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-calendar_fixture(repo)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id,
        view="validation",validation_families="dates")
      click<-prepare_guided_test_run(session,repo,current_context(),date_information,"dates")
      session$setInputs(date_run=click)
      id<-validation$local$active_operation
      session$setInputs(validation_result=id,calendar_filter="impossible_date",calendar_page=1,calendar_page_size="25")
      expect_match(output$calendar_saved_panel$html,"Saved calendar validity",fixed=TRUE)
      expect_false(grepl("session.only|not saved",output$calendar_saved_panel$html))
      expect_equal(validation$calendar$details()$total,1)
      expect_match(output$calendar_saved_details,"30/02/2020",fixed=TRUE)
      expect_match(output$calendar_saved_details,"Matched",fixed=TRUE)
      expect_match(output$calendar_saved_details,"Invalid",fixed=TRUE)
      expect_match(output$calendar_saved_details,"February 2020 has 29 days",fixed=TRUE)
      expect_match(output$calendar_saved_panel$html,"CAL-1.1",fixed=TRUE)
      session$setInputs(calendar_filter="valid_date")
      expect_equal(validation$calendar$details()$total,1)
      expect_match(output$calendar_saved_details,"29/02/2020",fixed=TRUE)
      session$setInputs(date_run=click)
      expect_equal(nrow(list_validation_runs(repo)),1)
      expect_true(get_validation_result(repo,id)$calendar_validation)
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"calendar-ui-worker"),.package="ecodata")
})

test_that("a fresh Shiny session reads saved calendar results without executing checks", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-calendar_fixture(repo);saved_id<-calendar_run(repo,f)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id,
        view="results",validation_result=saved_id)
      expect_match(output$calendar_saved_panel$html,"Saved calendar validity",fixed=TRUE)
      expect_match(output$calendar_saved_details,"30/02/2020",fixed=TRUE)
      expect_equal(validation$calendar$details()$total,5)
    })
  },saved_calendar_evaluation=function(...)stop("Do not recompute saved results"),
    freeze_calendar_rules=function()stop("Do not read current rules"),.package="ecodata")
})

test_that("legacy Shiny results explicitly remain format-only", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-calendar_fixture(repo)
  testthat::with_mocked_bindings({saved_id<-calendar_run(repo,f,"legacy-ui")},freeze_calendar_rules=function()NULL,.package="ecodata")
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id,
      view="results",validation_result=saved_id)
    expect_match(output$calendar_saved_panel$html,"Calendar validity was not assessed",fixed=TRUE)
    expect_match(output$calendar_saved_panel$html,"new validation run",fixed=TRUE)
    expect_equal(validation$calendar$details()$total,0)
  })
})

test_that("guided Run uses the same managed calendar persistence", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-calendar_fixture(repo)
  immediate<-function(repo,ctx){r<-prepare_date_information(repo,ctx$version_id,ctx$config$config_id,ctx$workspace_revision)
    list(is_alive=function()FALSE,get_result=function()r,kill=function()NULL)}
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id,view="config")
      session$setInputs(form_context=current_context()$token,inspect=1)
      session$setInputs(validation_families="dates");session$setInputs(date_next=list(token=current_context()$token));date_information$poll();session$flushReact()
      session$setInputs(info_structure_1="single",info_fields_1="0")
      do.call(session$setInputs,stats::setNames(list("dmy-slash"),date_information$format_id(1,0)))
      item<-guided_review$selected()
      session$setInputs(review_confirm=list(token=current_context()$token,id=item$id,signature=item$signature))
      session$setInputs(validation_families="dates",date_run=list(token=current_context()$token,request_id=date_information$local$request_id))
      id<-date_information$local$operation;validation$refresh()
      session$setInputs(validation_result=id,view="results")
      expect_true(get_validation_result(repo,id)$calendar_validation)
      expect_equal(query_validation_details(repo,id,"calendar",status="impossible_date")$total,1)
      expect_match(output$calendar_saved_panel$html,"Saved calendar validity",fixed=TRUE)
    })
  },start_date_information_worker=immediate,
    start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"guided-calendar-worker"),.package="ecodata")
})

test_that("saved pagination keeps source rows and control values across refreshes", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-calendar_fixture(repo,paste0("date\n",paste(rep("30/02/2020",76),collapse="\n"),"\n"))
  saved_id<-calendar_run(repo,f)
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id,
      view="results",validation_result=saved_id,calendar_filter="impossible_date",calendar_page_size="50",calendar_page=2)
    validation$refresh();session$flushReact()
    html<-xml2::read_html(output$calendar_saved_panel$html)
    expect_equal(xml2::xml_attr(xml2::xml_find_first(html,paste0("//select[@id='",session$ns("calendar_page_size"),"']/option[@selected]")),"value"),"50")
    expect_equal(xml2::xml_attr(xml2::xml_find_first(html,paste0("//input[@id='",session$ns("calendar_page"),"']")),"value"),"2")
    expect_equal(validation$calendar$details()$records[[1]]$row_number,51)
    expect_length(validation$calendar$details()$records,26)
    session$setInputs(calendar_filter="valid_date")
    expect_equal(validation$calendar$details()$total,0)
    expect_match(output$calendar_saved_details,"No saved calendar records",fixed=TRUE)
  })
})
