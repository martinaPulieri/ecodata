test_that("overview edits are saved only with the public Run checks action", {
  local_workspace_tasks()
  x<-unit_fixture("Temperature (C),length_mm\n12,3\n")
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=x$repo),{
      session$setInputs(actor="tester",resource=x$table$resource_id,config=x$f$cfg$config_id)
      ctx<-current_context();session$setInputs(form_context=ctx$token)
      session$setInputs(validation_families="units")
      expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
      date_information$local$request<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,0L,families="units")
      date_information$local$status<-"ready";session$flushReact()
      expect_true(state$unit_overview_ready())
      session$setInputs(date_run=list(token=ctx$token,request_id=date_information$local$request_id))
      id<-date_information$local$operation
      expect_false(is.null(id),info=state$notice)
      run<-get_validation_run(x$repo,id)
      expect_equal(run$frozen$configuration$revision,2)
      expect_length(unit_source_mappings(run$frozen$configuration),2)
      expect_true("units"%in%unlist(run$request$families))
      expect_true(verify_input(x$repo,x$f$v$version_id)$ok)
      session$setInputs(date_run=list(token=ctx$token,request_id=date_information$local$request_id))
      expect_equal(nrow(list_validation_runs(x$repo)),1)
      expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),2)
    })
  },start_validation_worker=function(repo,id){execute_validation_run(repo$root,id,"overview-worker");list(operation_id=id)},.package="ecodata")
})

test_that("overview reloads when prepared information for the new context arrives", {
  local_workspace_tasks()
  x<-unit_fixture("a_mm\n1\n")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="prepared-old",workspace_revision=0L))
  prep<-shiny::reactiveVal(x$preparation)
  shiny::testServer(unit_overview_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx()),enabled=shiny::reactive(TRUE),preparation=shiny::reactive(prep())),{
    session$flushReact();expect_true(ready())
    cfg<-save_configuration(x$repo,x$f$v$version_id,expected_revision=1,actor_id="tester")
    ctx(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=cfg,token="prepared-new",workspace_revision=0L));session$flushReact()
    expect_false(ready())
    prep(read_validation_tables(x$repo,x$f$v$version_id,cfg$config_id));session$flushReact()
    expect_true(ready())
  })
})

test_that("an incomplete saved unit-column draft opens for correction without crashing", {
  local_workspace_tasks()
  x<-unit_fixture("value,unit\n1,mm\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="column"))
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=cfg,token="incomplete-overview",workspace_revision=0L))
  shiny::testServer(unit_overview_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(enabled=TRUE,prepare=1)
    expect_match(output$overview$html,"Edit association")
    expect_error(collect(),"Choose.*column")
  })
})

test_that("new overview contexts do not reuse cached association edits", {
  local_workspace_tasks()
  x<-unit_fixture("a_mm\n1\n")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="overview-old",workspace_revision=0L))
  shiny::testServer(unit_overview_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(enabled=TRUE,prepare=1);old<-field_prefix(current_table(),0)
    do.call(session$setInputs,stats::setNames(list("manual","cm","Old protocol"),paste0(old,c("kind","manual_expression","manual_reference"))))
    expect_equal(collect()$mappings[[1]]$source$expression,"cm")
    cfg<-save_configuration(x$repo,x$f$v$version_id,expected_revision=1,actor_id="tester")
    ctx(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=cfg,token="overview-new",workspace_revision=0L));session$flushReact()
    expect_false(identical(old,field_prefix(current_table(),0)))
    do.call(session$setInputs,stats::setNames(list("bad"),paste0(old,"header_expression")))
    expect_equal(collect()$mappings[[1]]$source$expression,"mm")
  })
})

test_that("overview renders editable grouped sources without legacy navigation or save controls", {
  local_workspace_tasks()
  x<-unit_fixture("a_mm,b_g\n1,2\n")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="overview-ui",workspace_revision=0L))
  shiny::testServer(unit_overview_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(enabled=TRUE,prepare=1)
    expect_true(ready())
    expect_match(output$overview$html,"Edit association")
    expect_false(grepl("Save unit information|progressbar|Previous|Next|Row 1 value",output$overview$html))
    p<-field_prefix(current_table(),0)
    do.call(session$setInputs,stats::setNames(list("manual","cm","Protocol"),paste0(p,c("kind","manual_expression","manual_reference"))))
    draft<-collect()
    expect_equal(draft$mappings[[1]]$source$expression,"cm")
    expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
  })
})

test_that("shared source edits survive changing to a heterogeneous measurement group", {
  local_workspace_tasks()
  x<-unit_fixture("a,b_mm,unit\n1,2,mm\n")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="overview-modes",workspace_revision=0L))
  shiny::testServer(unit_overview_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(enabled=TRUE,prepare=1)
    p<-table_prefix(current_table())
    do.call(session$setInputs,stats::setNames(list(list(values="0")),paste0(p,"values_selection")))
    shared<-shared_prefix(current_table())
    do.call(session$setInputs,stats::setNames(list("manual","cm","Protocol"),paste0(shared,c("kind","manual_expression","manual_reference"))))
    expect_equal(collect()$mappings[[1]]$source$expression,"cm")
    do.call(session$setInputs,stats::setNames(list(list(values=c("0","1"))),paste0(p,"values_selection")))
    b<-field_prefix(current_table(),1)
    do.call(session$setInputs,stats::setNames(list("header","mm"),paste0(b,c("kind","header_expression"))))
    maps<-collect()$mappings
    a<-Filter(function(m)0%in%vapply(m$value_columns,`[[`,numeric(1),"position"),maps)[[1]]
    expect_equal(a$source$kind,"manual")
    expect_equal(a$source$expression,"cm")
    expect_equal(a$source$reference,"Protocol")
  })
})
