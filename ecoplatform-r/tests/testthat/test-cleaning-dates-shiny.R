test_that("date Cleaning shows saved proposals and explains excluded date issues", {
  repo<-new_test_repo();f<-date_cleaning_fixture(repo)
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="date-ui")
  shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,validation_id=function()f$run),{
    session$setInputs(table=f$table$table_id)
    expect_equal(nrow(state$preview$changes),3L)
    expect_match(output$heading$html,"Clean dates and timestamps",fixed=TRUE)
    expect_match(output$preview_table$html,"2024-12-31",fixed=TRUE)
    expect_match(output$preview_table$html,"Why this is safe",fixed=TRUE)
    expect_match(output$blocked_dates$html,"03/04/2024",fixed=TRUE)
    expect_match(output$blocked_dates$html,"Ambiguous",fixed=TRUE)
    expect_true(grepl("Show invisible characters",output$body$html,fixed=TRUE))
  })
})

test_that("switching cleaning type invalidates the old action and preserves the other type's values", {
  repo<-new_test_repo();v<-register_input(write_fixture('id,date,place\n1,2024/03/07," coast "\n'),list(),repo)
  table<-new_validation_table(v$version_id,v$resource_ids[1],c("id","date","place"))
  m<-new_date_mapping(table,"date","sampling_date",c(value=1L),"user","tester","Confirmed date field",TRUE)
  cfg<-make_config(repo,v$version_id,validation_spec=new_validation_spec(list(m),pattern_version="date-patterns-1.3"))
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","mixed-cleaning",families=c("structure","dates"))
  execute_validation_run(repo$root,run$operation_id,"test")
  ctx<-list(version_id=v$version_id,resource_id=v$resource_ids[1],config=cfg,workspace_revision=0L,workspace_state="active",token="mixed")
  testthat::with_mocked_bindings({
    shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,validation_id=function()run$operation_id),{
      session$setInputs(table=table$table_id)
      old<-list(preview_hash=state$preview$preview_hash)
      expect_match(output$review_nav$html,"Dates and timestamps",fixed=TRUE)
      session$setInputs(keep_group=1)
      expect_equal(state$preview$kind,"dates")
      session$setInputs(apply=old)
      expect_equal(nrow(list_inputs(repo)),1L)
      expect_match(state$notice,"review",ignore.case=TRUE)
      session$setInputs(confirm_group=1)
      session$setInputs(apply=list(preview_hash=review_preview()$preview_hash))
      values<-read_validation_tables(repo,state$last_application$version_id,state$last_application$config_id)$tables[[1]]$data
      expect_equal(values$date,"2024-03-07")
      expect_equal(values$place," coast ")
    })
  },start_cleaning_worker=function(repo,preview,actor_id,request_id)list(result=apply_date_cleaning(repo,preview,actor_id,request_id)),
  poll_cleaning_worker=function(worker)list(status="completed",result=worker$result),start_validation_worker=function(...)NULL,.package="ecodata")
})

test_that("Results Clean accepts date-only runs and application stays on Cleaning", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-date_cleaning_fixture(repo)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,validation_result=f$run,view="cleaning")
      doc<-xml2::read_html(output$results_clean_action$html)
      expect_true(is.na(xml2::xml_attr(xml2::xml_find_first(doc,"//button"),"disabled")))
      expect_match(xml2::xml_text(doc),"date-format",fixed=TRUE)
      session$setInputs(`cleaning-table`=f$table$table_id)
      payload<-confirm_cleaning_groups(session,cleaning$state,"cleaning-")
      session$setInputs(`cleaning-apply`=payload)
      expect_equal(nrow(list_inputs(repo)),2L)
      expect_equal(current_context()$version_id,f$v$version_id)
      expect_null(state$preferred_version)
      expect_equal(input$view,"cleaning")
      expect_false(grepl("Download cleaned dataset",output$`cleaning-workflow`$html,fixed=TRUE))
    })
  },start_cleaning_worker=function(repo,preview,actor_id,request_id)list(result=apply_date_cleaning(repo,preview,actor_id,request_id)),
  poll_cleaning_worker=function(worker)list(status="completed",result=worker$result),start_validation_worker=function(...)NULL,.package="ecodata")
})
