test_that("time distinguishes observations for every scientific duplicate profile", {
  x<-data.frame(taxon=rep("Q",8),date=rep("2020-05-01",8),
    time=c("08:00","08:00","09:00","09:00","","8:00","08:00Z","08:00+00:00"),
    place=rep("A",8),value=c("5","5","5","7","5","5","5","5"))
  before<-x
  for(profile in c("abundance","biological_measurement","environmental_measurement")){
    columns<-list(date=1L,time=2L,location=3L,values=4L)
    if(profile!="environmental_measurement")columns$taxon<-0L
    expect_error(out<-find_scientific_duplicates(x,profile,columns),NA)
    if(!exists("out"))next
    expect_equal(out$matches,list(c(1L,2L)))
    expect_equal(out$conflicts,list(c(3L,4L)))
    expect_equal(out$insufficient,5L)
    expect_equal(out$summary$affected_rows,4L)
    expect_equal(out$summary$comparison_ready_rows,7L)
    rm(out)
  }
  expect_identical(x,before)
  legacy<-find_scientific_duplicates(x[1:3,],"environmental_measurement",list(date=1L,location=3L,values=4L))
  expect_equal(legacy$matches,list(1:3))
})

test_that("split time fields and selected missing markers retain exact component scope", {
  x<-data.frame(date=rep("2020",4),hour=rep("08",4),minute=c("30","30","31","NA"),
    place=rep("A",4),value=rep("5",4))
  cols<-list(date=0L,time=c(1L,2L),location=3L,values=4L)
  expect_error(out<-find_scientific_duplicates(x,"environmental_measurement",cols,missing_markers="NA"),NA)
  if(exists("out")){
    expect_equal(out$matches,list(c(1L,2L)))
    expect_length(out$conflicts,0L)
    expect_equal(out$insufficient,4L)
  }
  expect_error(find_scientific_duplicates(x,"environmental_measurement",
    list(date=0L,time=0L,location=3L,values=4L)),"reused")
})

test_that("time confirmation, saved evidence and restart use the frozen selected component", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('date,time,place,value\n2020,08:00,A,5\n2020,08:00,A,5\n2020,09:00,A,5\n2020,,A,5\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  expect_error(cfg<-save_scientific_duplicate_declarations(repo,request,list(list(
    table_id=request$preparation$tables[[1]]$table_id,profile="environmental_measurement",
    columns=list(date=0L,time=1L,location=2L,values=3L))),"tester",TRUE),NA)
  if(!exists("cfg"))return()
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","scientific-time",0L,families="scientific_duplicates")
  execute_validation_run(repo$root,op$operation_id,"time-worker")
  expect_equal(get_validation_run(repo,op$operation_id)$frozen$scientific_duplicate_rules$version,"scientific-duplicates-1.5")
  s<-get_validation_summary(repo,op$operation_id)$scientific_duplicate_counts
  expect_equal(s$matching_groups,1L);expect_equal(s$matching_rows,2L);expect_equal(s$insufficient_rows,1L)
  g<-query_validation_details(repo,op$operation_id,"scientific_duplicates",status="matching")$records[[1]]
  expect_equal(unlist(g$comparison$columns$time),1L)
  expect_equal(unlist(g$row_numbers),c(1L,2L))
  expect_equal(g$original_rows[[1]][[2]],"08:00")
  missing<-query_validation_details(repo,op$operation_id,"scientific_duplicates",status="insufficient")$records[[1]]
  expect_equal(unlist(missing$missing_columns),1L)
  reopened<-open_repository(repo$root);on.exit(close_repository(reopened),add=TRUE)
  expect_equal(get_validation_summary(reopened,op$operation_id)$scientific_duplicate_counts$matching_rows,2L)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("time can be selected in Shiny and edits require fresh confirmation", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('date,time,place,value\n2020,08:00,A,5\n2020,08:00,A,5\n2020,09:00,A,5\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo,duplicate_settings=workspace_scientific_duplicates),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token)
      date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
      t<-request$preparation$tables[[1]]
      session$setInputs(validation_families="scientific_duplicates",sd_table=t$table_id)
      p<-scientific_duplicate_input_prefix(current_context()$token,t$table_id)
      draft<-stats::setNames(list("environmental_measurement","0","1","2","3","locality","",TRUE),
        paste0(p,c("profile","date","time","location","values","precision","markers","confirmed")))
      do.call(session$setInputs,draft)
      expect_match(output$scientific_duplicate_fields$html,"Time fields",fixed=TRUE)
      click<-list(token=current_context()$token,request_id=date_information$local$request_id)
      do.call(session$setInputs,stats::setNames(list(character()),paste0(p,"time")))
      session$setInputs(date_run=click)
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
      expect_equal(nrow(list_validation_runs(repo)),0L)
      do.call(session$setInputs,stats::setNames(list("1",FALSE),paste0(p,c("time","confirmed"))))
      do.call(session$setInputs,stats::setNames(list(TRUE),paste0(p,"confirmed")))
      session$setInputs(date_run=click)
      id<-date_information$local$operation
      expect_false(is.null(id));if(is.null(id))stop(state$notice)
      run<-get_validation_run(repo,id)
      expect_equal(unlist(run$frozen$configuration$metadata$scientific_duplicate_confirmation$comparisons[[1]]$columns$time),1L)
      expect_equal(get_validation_summary(repo,id)$scientific_duplicate_counts$matching_rows,2L)
      session$setInputs(config=run$frozen$config_id)
      refreshed<-prepare_date_information(repo,f$v$version_id,run$frozen$config_id)
      date_information$local$request<-refreshed;date_information$local$status<-"ready";session$flushReact()
      p<-scientific_duplicate_input_prefix(current_context()$token,t$table_id)
      html<-xml2::read_html(output$scientific_duplicate_fields$html)
      selected<-xml2::xml_find_all(html,paste0("//select[@id='",session$ns(paste0(p,"time")),"']/option[@selected]"))
      expect_equal(xml2::xml_attr(selected,"value"),"1")
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"time-shiny-worker"),.package="ecodata")
})

test_that("older scientific rule snapshots keep date-only comparison behavior", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('date,time,place,value\n2020,08:00,A,5\n2020,09:00,A,5\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_scientific_duplicate_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    profile="environmental_measurement",columns=list(date=0L,location=2L,values=3L))),"tester",TRUE)
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","time-legacy-catalogue",0L,families="scientific_duplicates")
  frozen<-get_validation_run(repo,op$operation_id)$frozen
  modern<-run_scientific_duplicate_family(repo,frozen,list(max_output_rows=10L),function()FALSE)
  frozen$scientific_duplicate_rules<-catalogue_snapshot(read_validation_catalogue("scientific-duplicates-1.0","scientific-duplicates-1.0"))
  legacy<-run_scientific_duplicate_family(repo,frozen,list(max_output_rows=10L),function()FALSE)
  expect_equal(legacy$status,"completed")
  expect_equal(legacy$mappings[[1]]$summary$matching_rows,2L)
  expect_identical(legacy$mappings[[1]]$summary,modern$mappings[[1]]$summary)
})
