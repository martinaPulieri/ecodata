test_that("scientific Run requires confirmation and saves only selected comparison settings", {
  repo <- new_test_repo();f <- full_fixture(repo,write_fixture(paste0('id,taxon,date,place,replicate,value\n',
    '1,"<script>Q",2020,A,1,5\n2,"<script>Q",2020,A,1,5\n3,"<script>Q",2020,A,1,7\n')))
  request <- prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  expect_true(exists("scientific_duplicate_input_prefix",mode="function"))
  if(!exists("scientific_duplicate_input_prefix",mode="function"))return()
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo,duplicate_settings=workspace_scientific_duplicates),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token)
      date_information$local$request <- request;date_information$local$status <- "ready";session$flushReact()
      t <- request$preparation$tables[[1]]
      session$setInputs(validation_families="scientific_duplicates",sd_table=t$table_id)
      p <- scientific_duplicate_input_prefix(current_context()$token,t$table_id)
      draft <- stats::setNames(list("abundance","1","2","3","4","5",character(),character(),"locality","",FALSE),
        paste0(p,c("profile","taxon","date","location","context","values","measure_type","unit","precision","markers","confirmed")))
      do.call(session$setInputs,draft)
      do.call(session$setInputs,stats::setNames(list(TRUE),paste0(p,"assess_conflicts")))
      expect_match(output$scientific_duplicate_panel$html,"Duplicate check settings",fixed=TRUE)
      expect_match(output$scientific_duplicate_fields$html,"Sample, replicate",fixed=TRUE)
      click <- list(token=current_context()$token,request_id=date_information$local$request_id)
      session$setInputs(info_structure_1="single",date_run=click)
      expect_match(state$notice,"confirm",ignore.case=TRUE)
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
      expect_equal(nrow(list_validation_runs(repo)),0L)
      do.call(session$setInputs,stats::setNames(list(TRUE),paste0(p,"confirmed")))
      session$setInputs(date_run=click)
      id <- date_information$local$operation
      expect_false(is.null(id));if(is.null(id))stop(state$notice)
      run <- get_validation_run(repo,id)
      expect_equal(unlist(run$request$families),"scientific_duplicates")
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),2L)
      expect_length(run$frozen$configuration$validation_spec$date_mappings,0L)
      expect_equal(run$frozen$configuration$metadata$scientific_duplicate_confirmation$comparisons[[1]]$profile,"abundance")
      session$setInputs(config=run$frozen$config_id)
      session$setInputs(validation_result=id,validation_detail="scientific_duplicates",validation_filter="matching",
        validation_page=1,validation_page_size="25")
      expect_match(output$validation_summary$html,"Scientific-field duplicate candidates",fixed=TRUE)
      expect_match(output$validation_details,"Matching scientific information",fixed=TRUE)
      expect_match(output$validation_details,"&lt;script&gt;Q",fixed=TRUE)
      session$setInputs(validation_filter="conflicting")
      expect_match(output$validation_details,"Conflicting",fixed=TRUE)
      session$setInputs(validation_detail="findings",validation_filter="")
      expect_equal(length(xml2::xml_find_all(xml2::read_html(output$validation_details),"//script")),0L)
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"scientific-shiny"),.package="ecodata")
})

test_that("unselected scientific drafts do not alter exact-row runs", {
  repo <- new_test_repo();f <- full_fixture(repo,write_fixture('value\na\na\n'))
  request <- prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo,duplicate_settings=workspace_scientific_duplicates),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token)
      date_information$local$request <- request;date_information$local$status <- "ready";session$flushReact()
      session$setInputs(validation_families="duplicates",date_run=list(token=current_context()$token,
        request_id=date_information$local$request_id))
      id <- date_information$local$operation
      expect_false(is.null(id));if(is.null(id))return()
      expect_equal(get_validation_summary(repo,id)$duplicate_counts$repeated_groups,1L)
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
      expect_null(get_validation_run(repo,id)$frozen$scientific_duplicate_rules)
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"exact-unselected-scientific"),.package="ecodata")
})

test_that("editing scientific fields invalidates checkbox approval before any writes", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('taxon,date,place,replicate,value\nQ,2020,A,1,5\nQ,2020,A,2,5\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  shiny::testServer(workspace_server,args=list(repo=repo,duplicate_settings=workspace_scientific_duplicates),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
    session$setInputs(form_context=current_context()$token)
    date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
    t<-request$preparation$tables[[1]]
    session$setInputs(validation_families="scientific_duplicates",sd_table=t$table_id)
    p<-scientific_duplicate_input_prefix(current_context()$token,t$table_id)
    draft<-stats::setNames(list("abundance","0","1","2","3","4","locality",TRUE),
      paste0(p,c("profile","taxon","date","location","context","values","precision","confirmed")))
    do.call(session$setInputs,draft)
    do.call(session$setInputs,stats::setNames(list(character()),paste0(p,"context")))
    session$setInputs(date_run=list(token=current_context()$token,request_id=date_information$local$request_id))
    expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
    expect_equal(nrow(list_validation_runs(repo)),0L)
    expect_match(state$notice,"confirm",ignore.case=TRUE)
  })
})

test_that("wide missing-field previews are bounded while full saved evidence remains", {
  repo<-new_test_repo()
  headers<-c("date","place",paste0("missing_",1:24),"missing_last")
  f<-full_fixture(repo,write_fixture(paste0(paste(headers,collapse=","),"\n",
    paste(c("2020","A",rep("",25)),collapse=","),"\n")))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_scientific_duplicate_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    profile="environmental_measurement",columns=list(date=0L,location=1L,values=2:26))),"tester",TRUE)
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","scientific-wide-missing",0L,families="scientific_duplicates")
  execute_validation_run(repo$root,op$operation_id,"scientific-wide-missing-worker")
  record<-query_validation_details(repo,op$operation_id,"scientific_duplicates")$records[[1]]
  expect_length(record$missing_columns,25L)
  shiny::testServer(workspace_server,args=list(repo=repo,duplicate_settings=workspace_scientific_duplicates),{
    session$setInputs(resource=f$v$resource_ids[1],config=cfg$config_id,validation_result=op$operation_id,
      validation_detail="scientific_duplicates",validation_filter="insufficient",validation_page=1,validation_page_size="25")
    html<-output$validation_details
    expect_false(grepl("missing_last",html,fixed=TRUE))
    expect_match(html,"first 20 of 25",fixed=TRUE)
  })
})
