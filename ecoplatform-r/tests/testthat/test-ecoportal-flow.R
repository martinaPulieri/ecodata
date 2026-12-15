test_that("lifeStage offers configured TRAITS_THES and saves scope without a key or network", {
  local_workspace_tasks()
  x<-unit_fixture("lifeStage\nAdult\nadult\n")
  request<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families="categories")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,
    config=x$f$cfg,resource=list(original_name="source.csv"),token="traits-flow",workspace_revision=0L))
  calls<-0L
  withr::with_envvar(c(ECOPORTAL_API_KEY=""),testthat::with_mocked_bindings({
    shiny::testServer(category_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx()),
      prepared_request=shiny::reactive(request)),{
      session$setInputs(table=x$table$table_id,column="0",mode="controlled")
      html<-output$editor$html
      expect_match(html,"Traits Thesaurus")
      expect_match(html,"API key not configured")
      expect_match(html,"Life-stage concepts only")
      doc<-xml2::read_html(html)
      expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//select[contains(@id,'vocabulary')]/option[@selected]"),"value"),"TRAITS_THES")
      session$setInputs(editor_context=editor_context(),vocabulary="TRAITS_THES",scope="life_stage",
        consistency=c("case","whitespace","similar_labels"))
      draft<-collect()
      expect_equal(draft$declarations[[1]]$scope,"life_stage")
      md<-category_draft_metadata(x$repo,x$f$cfg,draft,"tester")
      v<-md$category_information$mappings[[1]]$vocabulary
      expect_equal(v$acronym,"TRAITS_THES")
      expect_equal(v$scope,"life_stage")
      expect_equal(v$status,"not_configured")
      expect_null(md$category_information$mappings[[1]]$dictionary)
      expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
      session$setInputs(scope="not-a-scope")
      expect_error(collect(),"scope")
      session$setInputs(mode="none")
      expect_equal(collect()$declarations[[1]]$mode,"none")
    })
  },ecoportal_http=function(...){calls<<-calls+1L;stop("No network expected")},.package="ecodata"))
  expect_equal(calls,0)
})

test_that("scoped TRAITS_THES retrieval never certifies unverified SKOS concepts", {
  local_workspace_tasks()
  calls<-0L;transport<-function(...){calls<<-calls+1L;stop("No verified concept transport")}
  r<-ecoportal_dictionary("TRAITS_THES",api_key="",scope="life_stage",transport=transport)
  expect_equal(r$status,"not_configured")
  expect_null(r$dictionary)
  for(scope in c("life_stage","all")){
    r<-ecoportal_dictionary("TRAITS_THES",api_key="test-key",scope=scope,transport=transport)
    expect_equal(r$status,"unavailable")
    expect_null(r$dictionary)
    expect_match(r$reason,"verif")
  }
  expect_equal(calls,0)
  expect_error(ecoportal_dictionary("HABITAT",api_key="",scope="life_stage"),"scope")
})

test_that("Run checks freezes TRAITS_THES life-stage scope and starts unassessed membership validation", {
  local_workspace_tasks()
  x<-unit_fixture("lifeStage\nAdult\nAdult\nadult\n")
  request<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families="categories")
  withr::with_envvar(c(ECOPORTAL_API_KEY=""),testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=x$repo),{
      session$setInputs(actor="tester",resource=x$table$resource_id,config=x$f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,validation_families="categories")
      date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
      session$setInputs(`categories-table`=x$table$table_id,`categories-column`="0",`categories-mode`="controlled",
        `categories-vocabulary`="TRAITS_THES",`categories-scope`="life_stage",`categories-consistency`=c("case","whitespace"))
      session$setInputs(`categories-editor_context`=shiny::isolate(category_information$editor_context()))
      expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
      session$setInputs(date_run=list(token=current_context()$token,request_id=date_information$local$request_id))
      runs<-list_validation_runs(x$repo)
      if(!nrow(runs))stop(state$notice)
      expect_equal(nrow(runs),1)
      run<-get_validation_run(x$repo,runs$operation_id[[1]])
      expect_equal(run$status,"completed_with_limitations")
      expect_equal(run$frozen$configuration$revision,2)
      v<-category_mappings(run$frozen$configuration)[[1]]$vocabulary
      expect_equal(v$acronym,"TRAITS_THES")
      expect_equal(v$scope,"life_stage")
      expect_equal(v$status,"not_configured")
      expect_equal(query_validation_details(x$repo,run$operation_id,"categories")$total,2)
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"traits-flow-worker"),.package="ecodata"))
})

test_that("saved empty-key TRAITS_THES scope is shown in results and restored in the editor", {
  local_workspace_tasks()
  x<-unit_fixture("lifeStage\nAdult\nAdult\nadult\n")
  request<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families="categories")
  draft<-list(config_id=x$f$cfg$config_id,config_hash=x$f$cfg$context_hash,workspace_revision=0L,
    preparation=request$preparation,declarations=list(list(table_id=x$table$table_id,position=0L,
      mode="controlled",acronym="TRAITS_THES",scope="all",consistency=list("case","whitespace"))))
  withr::with_envvar(c(ECOPORTAL_API_KEY=""),{
    metadata<-category_draft_metadata(x$repo,x$f$cfg,draft,"tester")
    cfg<-save_configuration(x$repo,x$f$v$version_id,parsers=x$f$cfg$parsers,metadata=metadata,
      schema=x$f$cfg$schema,expected_revision=1,actor_id="tester")
    expect_equal(category_mappings(cfg)[[1]]$vocabulary$scope,"all")
    op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","traits-empty",families="categories")
    expect_equal(execute_validation_run(x$repo$root,op$operation_id,"worker")$status,"completed_with_limitations")
    summary<-get_validation_summary(x$repo,op$operation_id)
    expect_equal(summary$mappings[[1]]$summary$counts$not_assessed,3)
    html<-as.character(category_summary_ui(summary))
    expect_match(html,"TRAITS_THES")
    expect_match(html,"All concepts")
    req<-prepare_date_information(x$repo,x$f$v$version_id,cfg$config_id,families="categories")
    ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,
      config=cfg,resource=list(original_name="source.csv"),token="restored-traits",workspace_revision=0L))
    shiny::testServer(category_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx()),
      prepared_request=shiny::reactive(req)),{
      session$setInputs(table=x$table$table_id,column="0",mode="controlled")
      doc<-xml2::read_html(output$editor$html)
      expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//input[@value='all' and @checked]"),"value"),"all")
    })
    bad<-category_mappings(cfg)[[1]]$vocabulary;bad$scope<-"bad"
    expect_error(validate_category_vocabulary(bad,NULL),"scope")
  })
})
