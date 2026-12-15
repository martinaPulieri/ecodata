test_that("measurement review saves source associations without QUDT computation or controls", {
  local_workspace_tasks()
  x<-unit_fixture();ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="source-only",workspace_revision=0L))
  testthat::with_mocked_bindings({
    shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
      session$setInputs(prepare=1,table=x$table$table_id,values="1");session$setInputs(start=1)
      expect_false(grepl("Apply vocabulary decision|QUDT vocabulary check",output$editor$html))
      session$setInputs(confirm=1,save=1)
      cfg<-get_configuration(x$repo,utils::tail(list_configurations(x$repo,x$f$v$version_id)$config_id,1))
      expect_equal(cfg$revision,2)
      expect_null(unit_source_mappings(cfg)[[1]]$vocabulary_review)
      expect_equal(reviewed_count(),1)
    })
  },check_unit_vocabulary=function(...)stop("QUDT must run only with Run checks"),.package="ecodata")
})

test_that("automatic unit results are in the navigator with saved exception details", {
  local_workspace_tasks()
  x<-unit_fixture("value,unit\n<0.5,local_scale_A_984\n2,mm\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="column",position=1),confirmation=unit_confirm())
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","result-units",0L,families="units")
  execute_validation_run(x$repo$root,op$operation_id,"results-worker")
  shiny::testServer(workspace_server,args=list(repo=x$repo),{
    session$setInputs(actor="tester",resource=x$table$resource_id,config=cfg$config_id,
      validation_result=op$operation_id,validation_detail="units",validation_page=1,validation_page_size="25",validation_filter="")
    expect_match(output$results_navigator$html,"Units")
    expect_match(output$results_records$html,"local_scale_A_984")
    expect_match(output$results_records$html,"not_found")
    expect_match(output$results_selected_summary$html,"QUDT")
    session$setInputs(validation_filter="missing")
    expect_match(output$results_records$html,"No saved")
  })
})

test_that("saved units alone enable source preparation for Run checks", {
  local_workspace_tasks()
  x<-unit_fixture();m<-new_unit_source_mapping(x$table,1,list(kind="header",expression="mm"),confirmation=unit_confirm())
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  shiny::testServer(workspace_server,args=list(repo=x$repo),{
    session$setInputs(actor="tester",version=x$f$v$version_id,resource=x$table$resource_id,config=cfg$config_id)
    date_information$local$request<-prepare_date_information(x$repo,x$f$v$version_id,cfg$config_id,0L,families="units")
    date_information$local$status<-"ready";session$flushReact()
    expect_equal(unlist(state$validation_information_request()$information_families),"units")
    expect_false(guided_review$ready())
  })
})

test_that("Run checks executes a units-only request from the guided form", {
  local_workspace_tasks()
  x<-unit_fixture("value,unit\n1,local_scale_A_984\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="column",position=1),confirmation=unit_confirm())
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=x$repo),{
      session$setInputs(actor="tester",version=x$f$v$version_id,resource=x$table$resource_id,config=cfg$config_id)
      ctx<-current_context();session$setInputs(form_context=ctx$token)
      date_information$local$request<-prepare_date_information(x$repo,x$f$v$version_id,cfg$config_id,0L,families="units")
      date_information$local$status<-"ready";session$flushReact()
      session$setInputs(date_run=list(token=ctx$token,request_id=date_information$local$request_id))
      id<-date_information$local$operation
      expect_false(is.null(id),info=state$notice)
      expect_equal(query_validation_details(x$repo,id,"units",status="not_found")$total,1)
      expect_equal(unlist(get_validation_run(x$repo,id)$request$families),"units")
    })
  },start_validation_worker=function(repo,operation_id){execute_validation_run(repo$root,operation_id,"guided-unit-worker");list(operation_id=operation_id)},.package="ecodata")
})

test_that("units-only source preparation starts on Next after preview", {
  local_workspace_tasks()
  x<-unit_fixture();m<-new_unit_source_mapping(x$table,1,list(kind="header",expression="mm"),confirmation=unit_confirm())
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  shiny::testServer(workspace_server,args=list(repo=x$repo),{
    session$setInputs(actor="tester",version=x$f$v$version_id,resource=x$table$resource_id,config=cfg$config_id)
    session$setInputs(form_context=current_context()$token,inspect=1,validation_families="units")
    expect_equal(date_information$local$status,"idle")
    session$setInputs(date_next=list(token=current_context()$token))
    expect_true(date_information$local$status%in%c("checking","ready"),info=state$notice)
    if(date_information$local$status=="checking"){
      deadline<-proc.time()[["elapsed"]]+40
      while(date_information$local$status=="checking"&&proc.time()[["elapsed"]]<deadline){
        Sys.sleep(.1);date_information$poll();session$flushReact()
      }
    }
    expect_equal(date_information$local$status,"ready",info=date_information$local$error)
    expect_equal(unlist(state$validation_information_request()$information_families),"units")
  })
})

test_that("unchanged custom annotations survive source-only resaving and shared field projection", {
  local_workspace_tasks()
  for(selected in list("0",c("0","1"))){
    x<-unit_fixture("a,b\n1,2\n")
    m<-new_unit_source_mapping(x$table,c(0,1),list(kind="manual",expression="local_scale_A_984",reference="Protocol"),confirmation=unit_confirm())
    m$vocabulary_review<-check_unit_vocabulary(x$table,m,decisions=list(list(expression="local_scale_A_984",action="custom",description="Protocol score")))
    cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
    ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=cfg,token="legacy-custom",workspace_revision=0L))
    testthat::with_mocked_bindings({
      shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
        session$setInputs(prepare=1,table=x$table$table_id,values=selected);session$setInputs(start=1,save=1)
        latest<-get_configuration(x$repo,utils::tail(list_configurations(x$repo,x$f$v$version_id)$config_id,1))
        expect_equal(latest$revision,3)
        expect_true(all(vapply(unit_source_mappings(latest),function(m)length(unit_vocabulary_decisions(m))==1L,logical(1))))
      })
    },check_unit_vocabulary=function(...)stop("Save must not compare QUDT"),.package="ecodata")
  }
})

test_that("Next starts selected checks after unit save", {
  local_workspace_tasks()
  x<-unit_fixture();m<-new_unit_source_mapping(x$table,1,list(kind="header",expression="mm"),confirmation=unit_confirm())
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  shiny::testServer(workspace_server,args=list(repo=x$repo),{
    session$setInputs(actor="tester",version=x$f$v$version_id,resource=x$table$resource_id,config=cfg$config_id)
    session$setInputs(form_context=current_context()$token,validation_families="dates",inspect=1)
    expect_equal(date_information$local$status,"idle")
    session$setInputs(date_next=list(token=current_context()$token))
    expect_true(date_information$local$status%in%c("checking","ready"),info=state$notice)
  })
})

test_that("QUDT candidate definitions are linked without turning source text into links", {
  local_workspace_tasks()
  rows<-data.frame(Rule="UOM-01",Original="millimetr",`Possible QUDT entries`="http://qudt.org/vocab/unit/MilliM; javascript:alert(1)",check.names=FALSE)
  html<-as.character(results_record_cards(rows))
  expect_match(html,'href="https://qudt.org/vocab/unit/MilliM"',fixed=TRUE)
  expect_false(grepl('href="javascript:',html,fixed=TRUE))
})
