test_that("Cleaning follows Results without adding Harmonisation to validation tabs", {
  doc <- xml2::read_html(as.character(workspace_ui()))
  tabs <- xml2::xml_find_all(doc,"//*[@id='workspace-view']/li/a")
  expect_equal(xml2::xml_text(tabs),c("Configuration","Validation","Results","Cleaning","Dataset selection","History"))
  expect_equal(xml2::xml_attr(tabs,"data-value"),c("config","clarifications","results","cleaning","selection","history"))
  expect_length(xml2::xml_find_all(doc,"//*[@id='workspace-cleaning-root']"),1L)
  expect_length(xml2::xml_find_all(doc,"//*[@data-value='harmonisation' and contains(@class,'tab-pane')]"),1L)
  expect_length(xml2::xml_find_all(doc,"//*[@data-value='results']//*[contains(@class,'results-cleaning-footer')]//*[@id='workspace-results_clean_action']"),1L)
})

test_that("Shiny previews safely and applies only the current explicitly selected preview", {
  repo <- new_test_repo();f <- cleaning_fixture(repo,'id,place\n1," coast "\n2," shore "\n')
  result <- NULL
  ctx <- list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,
    workspace_revision=0L,workspace_state="active",token="source-1",resource=get_input(repo,f$v$version_id)$resources)
  testthat::with_mocked_bindings({
    shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,
      active=function()TRUE,validation_id=function()f$run,on_applied=function(x)result<<-x),{
      session$setInputs(table=f$table$table_id,show_whitespace=TRUE,page=1)
      expect_equal(nrow(state$preview$changes),2L)
      expect_match(output$preview_table$html,"coast",fixed=TRUE)
      expect_equal(nrow(list_inputs(repo)),1L)
      old <- confirm_cleaning_groups(session,state)
      expect_false(is.null(old$preview_hash))
      candidate<-state$candidates
      session$setInputs(selection=list(candidate_hash=candidate$preview_hash,
        visible_ids=as.list(candidate$entries$finding_id),selected_ids=as.list(candidate$entries$finding_id[1])))
      session$setInputs(apply=old)
      expect_equal(nrow(list_inputs(repo)),1L)
      expect_match(state$notice,"confirm|review",ignore.case=TRUE)
      session$setInputs(apply=confirm_cleaning_groups(session,state))
      expect_equal(nrow(list_inputs(repo)),2L)
      expect_false(is.null(result$version_id))
      expect_true(get_validation_run(repo,result$operation_id)$status%in%c("completed","completed_with_limitations"))
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"cleaning-shiny"),
  start_cleaning_worker=function(repo,preview,actor_id,request_id)list(result=apply_whitespace_cleaning(repo,preview,actor_id,request_id)),
  poll_cleaning_worker=function(worker)list(status="completed",result=worker$result),.package="ecodata")
})

test_that("preview text is escaped and deselecting all findings prevents application", {
  repo <- new_test_repo();f <- cleaning_fixture(repo,'id,place\n001," <script>alert(1)</script> "\n')
  ctx <- list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="html-test")
  shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,active=function()TRUE,validation_id=function()f$run),{
    session$setInputs(table=f$table$table_id,show_whitespace=TRUE)
    html <- output$preview_table$html
    expect_match(html,"&lt;script&gt;",fixed=TRUE)
    expect_length(xml2::xml_find_all(xml2::read_html(html),"//script[contains(.,'alert(1)')]"),0L)
    candidate<-state$candidates
    session$setInputs(selection=list(candidate_hash=candidate$preview_hash,
      visible_ids=as.list(candidate$entries$finding_id),selected_ids=list()),review=1)
    expect_equal(nrow(state$preview$changes),0L)
    review_button<-xml2::xml_find_first(xml2::read_html(output$review_action$html),"//button")
    expect_false(is.na(xml2::xml_attr(review_button,"disabled")))
    expect_null(state$confirmation)
    expect_equal(nrow(list_inputs(repo)),1L)
  })
})

test_that("a failed preview expires the previously valid selection and confirmation", {
  repo<-new_test_repo();f<-cleaning_fixture(repo)
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="selection-test")
  shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,active=function()TRUE,validation_id=function()f$run),{
    session$setInputs(table=f$table$table_id)
    expect_equal(nrow(state$preview$changes),1L)
    session$setInputs(selection=list(candidate_hash="expired-candidate",visible_ids=list("unknown"),selected_ids=list("unknown")))
    expect_null(state$preview)
    session$setInputs(review=1)
    expect_null(state$confirmation)
    expect_equal(nrow(list_inputs(repo)),1L)
  })
})

test_that("Cleaning lists only flagged cells and does not render a column browser", {
  repo<-new_test_repo();f<-cleaning_fixture(repo,'id,place,name,notes\n001," coast ","Gadus morhua",plain\n002,"North  Sea"," Pecten maximus ",plain\n003,   ,ordinary,plain\n')
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="results-only")
  shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,active=function()TRUE,validation_id=function()f$run),{
    session$setInputs(table=f$table$table_id,show_whitespace=TRUE)
    html<-output$preview_table$html
    expect_equal(nrow(state$candidates$entries),1L)
    expect_length(state$review_groups,2L)
    expect_false(grepl("Internal spacing kept|Blank - unchanged|occurrenceID",html))
    expect_false(grepl("Columns to clean|cleaning-protected|Choose text columns",output$body$html))
    expect_equal(length(xml2::xml_find_all(xml2::read_html(html),"//tbody/tr")),1L)
    expect_equal(length(xml2::xml_find_all(xml2::read_html(html),"//tbody//input[@type='checkbox']")),1L)
  })
})

test_that("Results Clean action carries the selected run and rejects stale clicks", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-cleaning_fixture(repo)
  second<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","second-cleaning-source",families="structure")
  execute_validation_run(repo$root,second$operation_id,"test")
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,validation_result=f$run)
    html<-output$results_clean_action$html
    expect_match(html,">Clean<",perl=TRUE)
    session$setInputs(results_clean=list(token=current_context()$token,operation_id=f$run))
    expect_equal(validation$cleaning_request()$operation_id,f$run)
    expect_equal(validation$cleaning_request()$token,current_context()$token)
    session$setInputs(results_clean=list(token="stale-source",operation_id=f$run))
    expect_null(validation$cleaning_request())
    session$setInputs(validation_result=second$operation_id)
    session$setInputs(results_clean=list(token=current_context()$token,operation_id=f$run))
    expect_null(validation$cleaning_request())
    expect_equal(nrow(list_inputs(repo)),1L)
  })
})

test_that("finding choices merge across pages and survive whitespace rerenders", {
  repo<-new_test_repo()
  text<-paste0("id,place\n",paste0(seq_len(31),'," coast "',collapse="\n"),"\n")
  f<-cleaning_fixture(repo,text)
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="pages")
  shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,active=function()TRUE,validation_id=function()f$run),{
    session$setInputs(table=f$table$table_id,show_whitespace=TRUE,page=1)
    candidate<-state$candidates;ids<-candidate$entries$finding_id
    session$setInputs(selection=list(candidate_hash=candidate$preview_hash,visible_ids=as.list(ids[1:10]),selected_ids=as.list(ids[2:10])))
    session$setInputs(page=3)
    session$setInputs(selection=list(candidate_hash=candidate$preview_hash,visible_ids=as.list(ids[21:30]),selected_ids=as.list(ids[22:30])))
    expect_equal(nrow(state$preview$changes),29L)
    session$setInputs(page=1,show_whitespace=FALSE)
    doc<-xml2::read_html(output$preview_table$html)
    first<-xml2::xml_find_first(doc,"//tbody/tr[1]//input")
    expect_true(is.na(xml2::xml_attr(first,"checked")))
    expect_false(ids[21]%in%state$selected_ids)
    expect_equal(nrow(state$preview$changes),29L)
  })
})
