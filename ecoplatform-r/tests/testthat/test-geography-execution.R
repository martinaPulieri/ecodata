test_that("geography submission freezes only the small reference manifest", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo);ref<-geography_reference_fixture()
  testthat::with_mocked_bindings({
    op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","geo-freeze",families="geography",
      reference_root=ref$root,reference_manifest=ref$path)
    run<-get_validation_run(repo,op$operation_id)
    expect_equal(run$frozen$geographic_reference$manifest$reference_id,"synthetic-execution-1.0")
    expect_match(run$frozen$geographic_reference$manifest_hash,"^[a-f0-9]{64}$")
    expect_equal(run$status,"queued")
    expect_equal(DBI::dbGetQuery(repo$con,"PRAGMA user_version")[[1]],4L)
    again<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","geo-freeze",families="geography",
      reference_root=ref$root,reference_manifest=ref$path)
    expect_equal(again$operation_id,op$operation_id)
  },load_geographic_reference=function(...)stop("UI thread loaded geometry"),.package="ecodata")
})

test_that("geographic rows, nine rule summaries, findings and provenance survive restart", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo);ref<-geography_reference_fixture()
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","geo-save",families="geography",
    reference_root=ref$root,reference_manifest=ref$path)
  # Later edits to the external manifest cannot change the submitted snapshot.
  writeLines("{}",ref$path)
  execute_validation_run(repo$root,op$operation_id,"geo-worker")
  result<-get_validation_result(repo,op$operation_id)
  expect_false(is.null(result))
  expect_equal(result$families$geography$context$reference$reference_id,"synthetic-execution-1.0")
  details<-query_validation_details(repo,op$operation_id,"geography",page_size=1)
  expect_equal(details$total,3)
  expect_length(details$records,1)
  expect_equal(details$records[[1]]$coordinate$original_values$latitude,"2")
  expect_length(details$records[[1]]$checks,9)
  summary<-get_validation_summary(repo,op$operation_id)
  expect_length(summary$geography_counts,9)
  for(counts in summary$geography_counts)expect_equal(sum(unlist(counts)),3)
  expect_true(query_validation_details(repo,op$operation_id,"findings",status="critical")$total>0)
  expect_equal(query_validation_details(repo,op$operation_id,"checks")$total,9)
  expect_equal(nrow(list_configurations(repo,f$v$version_id)),2)
  expect_true(verify_input(repo,f$v$version_id)$ok)
  close_repository(repo);reopened<-open_repository(repo$root);on.exit(close_repository(reopened),add=TRUE)
  expect_equal(get_validation_result(reopened,op$operation_id),result)
  expect_equal(query_validation_details(reopened,op$operation_id,"geography",page=2,page_size=1)$records[[1]]$row_number,2)
})

test_that("missing references preserve coordinate checks and cancellation saves no partial rows", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","geo-no-ref",families="geography")
  execute_validation_run(repo$root,op$operation_id,"worker")
  rows<-query_validation_details(repo,op$operation_id,"geography")$records
  expect_length(rows,3)
  expect_equal(rows[[2]]$checks[["GEO-04"]]$severity,"critical")
  expect_equal(rows[[1]]$checks[["GEO-05"]]$outcome,"not_evaluated")
  expect_equal(get_validation_run(repo,op$operation_id)$status,"completed_with_limitations")
  cancelled<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","geo-cancel",families="geography")
  cancel_validation_run(repo,cancelled$operation_id,"tester")
  execute_validation_run(repo$root,cancelled$operation_id,"worker")
  expect_equal(query_validation_details(repo,cancelled$operation_id,"geography")$total,0)
  expect_equal(get_validation_run(repo,cancelled$operation_id)$status,"cancelled")
})

test_that("Shiny explicitly selects geography and browses saved scientific results", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo)
  launch<-function(repo,operation_id)execute_validation_run(repo$root,operation_id,"shiny-geo-worker")
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id,
        validation_families="geography",validation_reference_root="")
      click<-prepare_guided_test_run(session,repo,current_context(),date_information,"geography")
      session$setInputs(date_run=click)
      id<-validation$local$active_operation
      expect_equal(unlist(get_validation_run(repo,id)$request$families),"geography")
      session$setInputs(validation_result=id,validation_detail="geography",validation_page=1,validation_page_size="25",validation_filter="")
      validation$refresh()
      expect_equal(validation$details()$total,3)
      expect_match(output$validation_summary$html,"Geographic rule outcomes")
      expect_false(grepl("Date classifications",output$validation_summary$html,fixed=TRUE))
      expect_false(grepl("Linkage outcomes",output$validation_summary$html,fixed=TRUE))
      expect_match(output$validation_details,"95")
      expect_match(output$validation_details,"GEO-04")
      expect_match(output$validation_details,get_input(repo,f$v$version_id)$resources$original_name[[1]],fixed=TRUE)
      expect_match(output$validation_context,"Reference")
      session$setInputs(validation_filter="finding")
      expect_equal(validation$details()$total,2)
      session$setInputs(validation_families=NULL)
      click<-list(token=current_context()$token,request_id=date_information$local$request_id)
      session$setInputs(date_run=click)
      expect_equal(nrow(list_validation_runs(repo)),1)
    })
  },start_validation_worker=launch,.package="ecodata")
})

test_that("unknown geographic populations stay unknown in combined summaries", {
  local_workspace_tasks()
  repo<-new_test_repo()
  v<-register_input(c(write_fixture("lat,lon\n2,2\n"),write_fixture("lat,lon\n3,3\n")),list(title="Scoped geography"),repo)
  cfg<-make_config(repo,v$version_id);r<-prepare_geographic_information(repo,v$version_id,cfg$config_id)
  declarations<-lapply(r$preparation$tables,function(t)list(table_id=t$table_id,group_id="sampling",columns=c(latitude=0,longitude=1),
    crs=list(mode="table",value="EPSG:4326",evidence="Source datum"),evidence="Confirmed roles"))
  cfg<-save_geographic_declarations(repo,r,declarations,"tester",TRUE)
  op<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","geo-unknown",families="geography")
  writeBin(charToRaw("changed"),get_input(repo,v$version_id)$resources$owned_path[[1]])
  execute_validation_run(repo$root,op$operation_id,"worker")
  s<-get_validation_summary(repo,op$operation_id)
  expect_null(s$geography_counts[["GEO-04"]]$not_evaluated)
  expect_equal(s$geography_counts[["GEO-04"]]$pass,1)
  checks<-query_validation_details(repo,op$operation_id,"checks")$records
  blocked<-Filter(function(check)is.null(check$population_count),checks)
  expect_true(length(blocked)>0)
  expect_true(all(vapply(blocked,function(check)check$execution_state=="not_started",logical(1))))
})

test_that("reference damage after staging invalidates only dependent geographic rules", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo);ref<-geography_reference_fixture()
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","geo-ref-race",families="geography",
    reference_root=ref$root,reference_manifest=ref$path)
  original<-prepare_validation_batches;changed<-FALSE
  testthat::with_mocked_bindings({
    execute_validation_run(repo$root,op$operation_id,"worker")
  },prepare_validation_batches=function(result){
    batches<-original(result)
    if(!changed){writeBin(charToRaw("altered reference"),file.path(ref$root,"lakes.source"));changed<<-TRUE}
    batches
  },.package="ecodata")
  row<-query_validation_details(repo,op$operation_id,"geography")$records[[1]]
  expect_equal(row$checks[["GEO-04"]]$outcome,"pass")
  expect_equal(row$checks[["GEO-06"]]$outcome,"pass")
  expect_equal(row$checks[["GEO-07"]]$outcome,"not_evaluated")
  expect_equal(get_validation_summary(repo,op$operation_id)$geography_counts[["GEO-07"]]$pass,0)
})

test_that("land-derived offshore applicability is invalidated before commit", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo,"lat,lon,code,habitat,u\n2,30,AA,sea,100\n2,30,,sea,100\n")
  ref<-geography_reference_fixture()
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","geo-offshore-race",families="geography",
    reference_root=ref$root,reference_manifest=ref$path)
  original<-prepare_validation_batches;changed<-FALSE
  testthat::with_mocked_bindings(execute_validation_run(repo$root,op$operation_id,"worker"),
    prepare_validation_batches=function(result){
      batches<-original(result)
      if(!changed){writeBin(charToRaw("altered land reference"),file.path(ref$root,"land.source"));changed<<-TRUE}
      batches
    },.package="ecodata")
  rows<-query_validation_details(repo,op$operation_id,"geography")$records
  expect_equal(rows[[1]]$checks[["GEO-06"]]$outcome,"not_evaluated")
  expect_equal(rows[[2]]$checks[["GEO-06"]]$outcome,"not_applicable")
  expect_equal(get_validation_summary(repo,op$operation_id)$geography_counts[["GEO-06"]]$not_evaluated,1)
})

test_that("saved geographic results do not depend on current files or active membership", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo);ref<-geography_reference_fixture()
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","geo-historical",families="geography",
    reference_root=ref$root,reference_manifest=ref$path)
  execute_validation_run(repo$root,op$operation_id,"worker")
  before<-get_validation_result(repo,op$operation_id)
  writeBin(charToRaw("unavailable reference"),file.path(ref$root,"countries.source"))
  set_workspace_state(repo,f$v$version_id,"removed",0,"remove-geo","tester")
  expect_equal(get_validation_result(repo,op$operation_id),before)
  expect_equal(query_validation_details(repo,op$operation_id,"geography")$total,3)
})

test_that("cancellation during geographic assessment discards all staged rows", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo);ref<-geography_reference_fixture()
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","geo-mid-cancel",families="geography",
    reference_root=ref$root,reference_manifest=ref$path)
  original<-check_geographic_consistency;once<-FALSE
  testthat::with_mocked_bindings(execute_validation_run(repo$root,op$operation_id,"worker"),
    check_geographic_consistency=function(...){
      row<-original(...)
      if(!once){cancel_validation_run(repo,op$operation_id,"tester");once<<-TRUE}
      row
    },.package="ecodata")
  expect_equal(get_validation_run(repo,op$operation_id)$status,"cancelled")
  expect_equal(query_validation_details(repo,op$operation_id,"geography")$total,0)
  expect_equal(query_validation_details(repo,op$operation_id,"findings")$total,0)
})

test_that("geography runs in a real supervised background worker", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo);ref<-geography_reference_fixture()
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","geo-background",families="geography",
    reference_root=ref$root,reference_manifest=ref$path)
  start_validation_worker(repo,op$operation_id)
  deadline<-proc.time()[["elapsed"]]+45
  repeat {
    refresh_validation_workers(repo)
    run<-get_validation_run(repo,op$operation_id)
    if(!run$status%in%c("queued","running"))break
    if(proc.time()[["elapsed"]]>deadline)stop("Geographic worker timed out")
    Sys.sleep(.1)
  }
  expect_equal(query_validation_details(repo,op$operation_id,"geography")$total,3)
  expect_true(any(run$progress$family=="geography"))
})

test_that("geographic confirmation keeps advanced settings when editing fields", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo)
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id);t<-r$preparation$tables[[1]]
  d<-list(table_id=t$table_id,group_id="sampling",columns=c(latitude=0,longitude=1,country_code=2,environment=3,uncertainty=4),
    crs=list(mode="table",value="EPSG:4326",evidence="Source datum"),evidence="Confirmed roles",
    environment_values=list(marine="sea",terrestrial="land"),missing_markers=list(latitude="-999"),
    spatial_margins=list(country_m=6000,coast_m=7000),country_context="historical",territorial_expectation=TRUE)
  cfg<-save_geographic_declarations(repo,r,list(d),"tester",TRUE)
  immediate<-function(repo,context){result<-prepare_date_information(repo,context$version_id,context$config$config_id,context$workspace_revision)
    list(is_alive=function()FALSE,get_result=function()result,kill=function()NULL)}
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1)
      session$setInputs(validation_families="geography");session$setInputs(date_next=list(token=current_context()$token));date_information$poll();session$flushReact()
      session$setInputs(geo_table=t$table_id)
      prefix<-geography_information$prefix(t$table_id)
      values<-list(count=1,`1_label`="sampling",`1_latitude`="0",`1_longitude`="1",`1_country_code`="2",
        `1_environment`="3",`1_uncertainty`="4",`1_crs_mode`="table",`1_crs_value`="EPSG:4326",
        `1_crs_evidence`="Source datum",`1_evidence`="Confirmed roles",`1_marine`="sea",`1_terrestrial`="land",confirmed=TRUE)
      do.call(session$setInputs,stats::setNames(values,paste0(prefix,names(values))))
      expect_match(output$geographic_group_fields$html,"6000")
      session$setInputs(geo_save=list(token=current_context()$token,table_id=t$table_id))
      latest<-get_configuration(repo,utils::tail(list_configurations(repo,f$v$version_id)$config_id,1))
      g<-geographic_groups(latest)[[1]]
      expect_equal(g$country_context,"historical")
      expect_true(g$territorial_expectation)
      expect_equal(g$spatial_margins$country_m,6000)
      expect_equal(g$missing_markers$latitude,"-999")
    })
  },start_date_information_worker=immediate,.package="ecodata")
})
