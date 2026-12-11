test_that("taxonomy form confirms exact source and invalidates on policy edits", {
  x<-unit_fixture("id,name,genus\n1,Quercus robur,Quercus\n2,Quercus sp.1,Quercus\n")
  req<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families="taxonomy")
  expect_null(req$date_fields)
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,
    config=x$f$cfg,resource=list(original_name="names.csv"),token="tax-ui",workspace_revision=0L))
  shiny::testServer(taxonomy_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx()),
    prepared_request=shiny::reactive(req),enabled=shiny::reactive(TRUE)),{
    session$setInputs(table=x$table$table_id,source_mode="values",name_columns="1",precision="mixed",compare_spellings=FALSE)
    expect_match(output$fields$html,"Scientific name")
    expect_error(collect(),"confirm")
    session$setInputs(confirm=list(signature=signature()))
    draft<-collect();expect_equal(unlist(draft$mappings[[1]]$name_positions),1)
    expect_true(draft$mappings[[1]]$confirmed)
    expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
    session$setInputs(precision="species")
    expect_error(collect(),"confirm")
    session$setInputs(confirm=list(signature=signature()))
    expect_equal(collect()$mappings[[1]]$precision,"species")
    session$setInputs(source_mode="headers",name_columns=c("0","1","2"),metadata_columns="0")
    session$setInputs(confirm=list(signature=signature()))
    expect_equal(unlist(collect()$mappings[[1]]$name_positions),c(1,2))
    session$setInputs(range_first="0",range_last="2")
    session$setInputs(apply_range=list(signature=signature()))
    expect_error(collect(),"confirm|acknowledge")
    session$setInputs(name_columns=c("1","2"))
    session$setInputs(confirm=list(signature=signature()))
    expect_equal(unlist(collect()$mappings[[1]]$name_positions),c(1,2))
    session$setInputs(clear=list(signature=signature()))
    expect_error(collect(),"confirm|acknowledge|Select")
    expect_equal(input$metadata_columns,"0")
    nextctx<-shiny::isolate(ctx());nextctx$token<-"other";nextctx$resource_id<-"other";ctx(nextctx);session$flushReact()
    expect_error(collect(),"source|prepared|confirm",ignore.case=TRUE)
  })
})

test_that("taxonomy is integrated in configuration and source-bound Results", {
  expect_match(as.character(workspace_ui()),"Scientific name formatting")
  expect_true("taxonomy"%in%unname(results_navigation_choices(list(request=list(families=list("taxonomy"))))))
  x<-unit_fixture("name\nQuercus robur\nquercus Robur\n")
  m<-new_taxonomy_mapping(x$table,"values","values",0,confirmed=TRUE)
  metadata<-x$f$cfg$metadata;metadata$taxonomy_information<-list(mappings=list(m))
  cfg<-save_configuration(x$repo,x$f$v$version_id,metadata=metadata,expected_revision=1,actor_id="tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","tax-results-ui",families="taxonomy")
  execute_validation_run(x$repo$root,op$operation_id,"tax-ui-worker")
  shiny::testServer(workspace_server,args=list(repo=x$repo),{
    session$setInputs(resource=x$table$resource_id,config=cfg$config_id,validation_result=op$operation_id,
      validation_detail="taxonomy",validation_page=1,validation_page_size="25")
    expect_match(output$results_navigator$html,"Scientific name formatting")
    expect_match(output$results_error_table$html,"Capitalization")
    expect_match(output$results_error_table$html,"quercus Robur")
    expect_match(output$results_selected_summary$html,"Original|original")
  })
})

test_that("Run checks confirms and saves taxonomy with selected dates in one revision", {
  for(with_dates in c(FALSE,TRUE)){
    x<-unit_fixture("date,name\n2020-03-15,Quercus robur\n2020-03-16,quercus Robur\n")
    families<-c("taxonomy",if(with_dates)"dates")
    request<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families=families)
    testthat::with_mocked_bindings({
      shiny::testServer(workspace_server,args=list(repo=x$repo),{
        session$setInputs(actor="tester",resource=x$table$resource_id,config=x$f$cfg$config_id)
        session$setInputs(form_context=current_context()$token,validation_families=families)
        date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
        session$setInputs(`taxonomy-table`=x$table$table_id,`taxonomy-source_mode`="values",`taxonomy-name_columns`="1",
          `taxonomy-precision`="mixed",`taxonomy-compare_spellings`=FALSE)
        if(with_dates){
          session$setInputs(info_structure_1="single",info_fields_1="0")
          do.call(session$setInputs,stats::setNames(list("ymd-dash"),date_information$format_id(1,0)))
        }
        click<-list(token=current_context()$token,request_id=date_information$local$request_id)
        session$setInputs(date_run=click)
        expect_equal(nrow(list_validation_runs(x$repo)),0)
        expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
        session$setInputs(`taxonomy-confirm`=list(signature=shiny::isolate(taxonomy_information$signature())))
        session$setInputs(date_run=click)
        runs<-list_validation_runs(x$repo)
        if(!nrow(runs))stop(state$notice)
        expect_equal(nrow(runs),1)
        run<-get_validation_run(x$repo,runs$operation_id[[1]])
        expect_equal(run$frozen$configuration$revision,2)
        expect_equal(unlist(taxonomy_mappings(run$frozen$configuration)[[1]]$name_positions),1)
        expect_equal(query_validation_details(x$repo,runs$operation_id[[1]],"taxonomy")$total,1)
        expect_true(verify_input(x$repo,x$f$v$version_id)$ok)
      })
    },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"tax-run-worker"),.package="ecodata")
  }
})
