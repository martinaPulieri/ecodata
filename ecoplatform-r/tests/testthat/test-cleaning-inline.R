test_that("cleaning applies directly and keeps the selected source until Results is requested", {
  repo<-new_test_repo();f<-cleaning_fixture(repo)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,validation_result=f$run,view="cleaning")
      session$setInputs(`cleaning-table`=f$table$table_id)
      button<-output$`cleaning-review_action`$html
      expect_match(button,"Apply confirmed corrections",fixed=TRUE)
      expect_false(grepl('>Review ',button,fixed=TRUE))
      payload<-confirm_cleaning_groups(session,cleaning$state,"cleaning-")
      session$setInputs(`cleaning-apply`=payload)
      expect_equal(nrow(list_inputs(repo)),2L)
      expect_equal(current_context()$version_id,f$v$version_id)
      expect_null(state$preferred_version)
      expect_null(state$validation_preferred)
      expect_equal(input$view,"cleaning")
      expect_match(output$`cleaning-workflow`$html,"Cleaning and validation complete",fixed=TRUE)
      expect_match(output$`cleaning-workflow`$html,"Download cleaned dataset",fixed=TRUE)
      session$setInputs(`cleaning-results`=list(version_id=cleaning$state$last_application$version_id))
      expect_equal(state$preferred_version,cleaning$state$last_application$version_id)
    })
  },start_cleaning_worker=function(repo,preview,actor_id,request_id)list(result=apply_whitespace_cleaning(repo,preview,actor_id,request_id)),
  poll_cleaning_worker=function(worker)list(status="completed",result=worker$result),
  start_validation_worker=function(repo,operation_id)execute_validation_run(repo$root,operation_id,"inline-test"),.package="ecodata")
})
