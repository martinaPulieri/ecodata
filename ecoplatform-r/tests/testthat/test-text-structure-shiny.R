test_that("the existing guided button can run structure alone with incomplete date drafts", {
  local_workspace_tasks()
  repo <- new_test_repo(); f <- full_fixture(repo,write_fixture('name,note\n" a ","<script>  text"\n'))
  request <- prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token)
      date_information$local$request <- request;date_information$local$status <- "ready";session$flushReact()
      session$setInputs(validation_families="structure",info_structure_1="single",
        date_run=list(token=current_context()$token,request_id=date_information$local$request_id))
      id <- date_information$local$operation
      expect_false(is.null(id));if(is.null(id))stop(state$notice)
      expect_equal(unlist(get_validation_run(repo,id)$request$families),"structure")
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
      session$setInputs(validation_result=id,validation_detail="structure",validation_filter="",validation_page=1,validation_page_size="25")
      expect_match(output$validation_summary$html,"Text structure",fixed=TRUE)
      expect_match(output$validation_summary$html,"Affected cells",fixed=TRUE)
      html <- output$validation_details
      expect_match(html,"U+0020",fixed=TRUE)
      expect_match(html,"SPACE",fixed=TRUE)
      expect_equal(length(xml2::xml_find_all(xml2::read_html(html),"//script")),0L)
      expect_match(html,"&lt;script&gt;",fixed=TRUE)
      expect_true(verify_input(repo,f$v$version_id)$ok)
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"structure-shiny"),.package="ecodata")
})

test_that("general Findings also bounds long structural originals without losing saved text", {
  local_workspace_tasks()
  repo <- new_test_repo(); original <- paste0(strrep("x",1000),"  y")
  f <- full_fixture(repo,write_fixture(paste0('note\n"',original,'"\n')))
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","structure-display",0L,families="structure")
  execute_validation_run(repo$root,op$operation_id,"display-worker")
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,
      validation_result=op$operation_id,validation_detail="findings",validation_page=1,validation_page_size="25",validation_filter="")
    html <- output$validation_details
    expect_match(html,"display truncated; full original retained",fixed=TRUE)
    expect_false(grepl(original,html,fixed=TRUE))
    expect_equal(query_validation_details(repo,op$operation_id,"structure")$records[[1]]$original_values[[1]],original)
  })
})
