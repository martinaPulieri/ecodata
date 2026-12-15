test_that("categorical menus appear from prepared tables without load, save or preview actions", {
  local_workspace_tasks()
  x<-unit_fixture("habitat,code\nmarine,01\nMarine,1\n")
  request<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families="categories")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,
    config=x$f$cfg,resource=list(original_name="source.csv"),token="direct-category",workspace_revision=0L))
  shiny::testServer(category_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx()),
    prepared_request=shiny::reactive(request),enabled=shiny::reactive(TRUE)),{
    session$setInputs(table=x$table$table_id,column="0",mode="none")
    expect_match(output$columns$html,"Categorical source table")
    expect_match(output$column_select$html,"habitat")
    expect_match(output$editor$html,"Controlled vocabulary")
    expect_match(output$editor$html,"No dictionary")
    session$setInputs(editor_context=editor_context())
    draft<-collect()
    expect_equal(draft$declarations[[1]]$position,0)
    expect_equal(draft$declarations[[1]]$mode,"none")
    expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
    expect_equal(nrow(list_validation_runs(x$repo)),0)
    nextctx<-shiny::isolate(ctx());nextctx$token<-"other-source";nextctx$resource_id<-"other";ctx(nextctx);session$flushReact()
    expect_error(collect(),"prepared|source|table",ignore.case=TRUE)
  })
  html<-as.character(category_information_ui("categories"))
  expect_false(grepl("Load categorical columns|Save categorical column|preview|Vocabulary source",html,ignore.case=TRUE))
})

test_that("controlled vocabulary with an empty key saves an explicit limitation and runs inventory", {
  local_workspace_tasks()
  x<-unit_fixture("habitat\nmarine\nMarine\n")
  req<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families="categories")
  draft<-list(config_id=x$f$cfg$config_id,config_hash=x$f$cfg$context_hash,workspace_revision=0L,
    preparation=req$preparation,declarations=list(list(table_id=x$table$table_id,position=0L,mode="controlled",acronym="")))
  withr::with_envvar(c(ECOPORTAL_API_KEY=""),{
    metadata<-category_draft_metadata(x$repo,x$f$cfg,draft,"tester")
    cfg<-save_configuration(x$repo,x$f$v$version_id,parsers=x$f$cfg$parsers,metadata=metadata,
      schema=x$f$cfg$schema,expected_revision=1,actor_id="tester")
    m<-category_mappings(cfg)[[1]]
    expect_null(m$dictionary)
    expect_equal(m$vocabulary$status,"not_configured")
    expect_false(grepl("api_key",json_text(m),fixed=TRUE))
    op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","empty-ecoportal",families="categories")
    expect_equal(execute_validation_run(x$repo$root,op$operation_id,"worker")$status,"completed_with_limitations")
    result<-get_validation_summary(x$repo,op$operation_id)$mappings[[1]]
    expect_equal(result$summary$counts$not_assessed,2)
    checks<-query_validation_details(x$repo,op$operation_id,"checks")$records
    expect_equal(Filter(function(c)c$rule_id=="CAT-01",checks)[[1]]$evaluated_count,0)
    expect_match(result$reason,"EcoPortal")
    findings<-query_validation_details(x$repo,op$operation_id,"findings")$records
    expect_true(any(vapply(findings,function(f)identical(f$rule_id,"CAT-03"),logical(1))))
    issue<-Filter(function(e)identical(e$record$rule_id,"CAT-03"),query_results_issues(x$repo,op$operation_id,"categories")$records)
    html<-as.character(results_issue_table(issue,get_validation_run(x$repo,op$operation_id),get_validation_summary(x$repo,op$operation_id)))
    expect_match(html,"column-level")
    expect_false(grepl('"" (blank original value)',html,fixed=TRUE))
  })
  expect_error(category_draft_metadata(x$repo,cfg,draft,"tester"),"context")
})

test_that("Run checks saves date and categorical selections once and validates that revision", {
  local_workspace_tasks()
  x<-unit_fixture("date,habitat\n2020-03-15,marine\n2020-03-16,Marine\n")
  request<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families=c("dates","categories"))
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=x$repo),{
      session$setInputs(actor="tester",resource=x$table$resource_id,config=x$f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,validation_families=c("dates","categories"))
      date_information$local$request<-request;date_information$local$status<-"ready"
      session$flushReact()
      session$setInputs(`categories-table`=x$table$table_id,`categories-column`="1",`categories-mode`="none",
        info_structure_1="single",info_fields_1="0")
      do.call(session$setInputs,stats::setNames(list("ymd-dash"),date_information$format_id(1,0)))
      session$setInputs(`categories-editor_context`=shiny::isolate(category_information$editor_context()))
      expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
      click<-list(token=current_context()$token,request_id=date_information$local$request_id)
      session$setInputs(date_run=click)
      runs<-list_validation_runs(x$repo,x$f$v$version_id)
      if(!nrow(runs))stop(state$notice)
      expect_equal(nrow(runs),1)
      saved<-get_validation_run(x$repo,runs$operation_id[[1]])$frozen$configuration
      expect_equal(saved$revision,2)
      expect_equal(category_mappings(saved)[[1]]$column$position,1)
      expect_null(category_mappings(saved)[[1]]$dictionary)
      expect_equal(saved$validation_spec$date_mappings[[1]]$columns$value$position,0)
      expect_equal(runs$status,"completed")
      expect_equal(query_validation_details(x$repo,runs$operation_id[[1]],"categories")$total,2)
      session$setInputs(date_run=click)
      expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),2)
      expect_equal(nrow(list_validation_runs(x$repo)),1)
      expect_true(verify_input(x$repo,x$f$v$version_id)$ok)
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"category-flow-worker"),.package="ecodata")
})

test_that("categorical-only Run saves and validates either dictionary mode", {
  local_workspace_tasks()
  withr::with_envvar(c(ECOPORTAL_API_KEY=""),{
    for(mode in c("none","controlled")){
      x<-unit_fixture("habitat\nmarine\nMarine\n")
      request<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families="categories")
      testthat::with_mocked_bindings({
        shiny::testServer(workspace_server,args=list(repo=x$repo),{
          session$setInputs(actor="tester",resource=x$table$resource_id,config=x$f$cfg$config_id)
          session$setInputs(form_context=current_context()$token,validation_families="categories")
          date_information$local$request<-request;date_information$local$status<-"ready"
          session$flushReact()
          session$setInputs(`categories-table`=x$table$table_id,`categories-column`="0",`categories-mode`=mode,
            `categories-vocabulary`="")
          session$setInputs(`categories-editor_context`=shiny::isolate(category_information$editor_context()))
          session$setInputs(date_run=list(token=current_context()$token,request_id=date_information$local$request_id))
          runs<-list_validation_runs(x$repo)
          if(!nrow(runs))stop(state$notice)
          expect_equal(nrow(runs),1)
          expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),2)
          run<-get_validation_run(x$repo,runs$operation_id[[1]])
          expect_equal(run$status,if(mode=="none")"completed" else "completed_with_limitations")
          mapping<-category_mappings(run$frozen$configuration)[[1]]
          expect_equal(mapping$column$position,0)
          expect_equal(is.null(mapping$vocabulary),mode=="none")
          expect_equal(query_validation_details(x$repo,runs$operation_id[[1]],"categories")$total,2)
        })
      },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"category-only-worker"),.package="ecodata")
    }
  })
})

test_that("unselected categorical drafts are ignored and invalid selections save nothing", {
  local_workspace_tasks()
  x<-unit_fixture("habitat\nmarine\n")
  req<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families="categories")
  bad<-list(config_id=x$f$cfg$config_id,config_hash=x$f$cfg$context_hash,workspace_revision=0L,
    preparation=req$preparation,declarations=list(list(table_id=x$table$table_id,position=99L,mode="none")))
  expect_error(category_draft_metadata(x$repo,x$f$cfg,bad,"tester"),"outside")
  expect_equal(category_draft_metadata(x$repo,x$f$cfg,NULL,"tester"),x$f$cfg$metadata)
  expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
  expect_equal(nrow(list_validation_runs(x$repo)),0)
})
