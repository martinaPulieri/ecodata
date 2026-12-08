test_that("guided duplicate-only runs ignore date drafts and safely show saved groups", {
  repo <- new_test_repo()
  f <- full_fixture(repo,write_fixture('id,note\n01,"<script>"\n01,"<script>"\n'))
  request <- prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo,duplicate_settings=workspace_scientific_duplicates),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token)
      date_information$local$request <- request;date_information$local$status <- "ready";session$flushReact()
      session$setInputs(validation_families="duplicates",info_structure_1="single",
        date_run=list(token=current_context()$token,request_id=date_information$local$request_id))
      id <- date_information$local$operation
      expect_false(is.null(id));if(is.null(id))return()
      expect_equal(unlist(get_validation_run(repo,id)$request$families),"duplicates")
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
      session$setInputs(validation_result=id,validation_detail="duplicates",validation_filter="recognised",
        validation_page=1,validation_page_size="25")
      expect_match(output$validation_summary$html,"Duplicate check: exact rows and copied content",fixed=TRUE)
      expect_match(output$validation_summary$html,"Affected rows",fixed=TRUE)
      html <- output$validation_details
      expect_match(html,"1, 2",fixed=TRUE)
      expect_match(html,"&lt;script&gt;",fixed=TRUE)
      expect_equal(length(xml2::xml_find_all(xml2::read_html(html),"//script")),0L)
      session$setInputs(validation_detail="findings")
      expect_match(output$validation_details,"&lt;script&gt;",fixed=TRUE)
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"duplicate-shiny"),.package="ecodata")
})
