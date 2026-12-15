test_that("compatible locality references are pinned and invalidated before result commit", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("x,y,locality\n1765000,4995000,Caleri\n"))
  request<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_geographic_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    group_id="sampling",columns=c(x=0,y=1,locality=2),crs=list(mode="table",value="EPSG:3003",evidence="Source"),
    evidence="Run selections",spatial_margins=list(country_m=100,coast_m=100))),"tester",TRUE)
  ref<-geography_reference_fixture()
  layer<-sf::st_sf(kind="locality",name="Caleri",code="",geometry=sf::st_sfc(geographic_square(1760000,4990000,1770000,5000000),crs=3003))
  saveRDS(layer,file.path(ref$root,"places.rds"));writeLines("Locality source",file.path(ref$root,"places.source"))
  ref$manifest$products[[length(ref$manifest$products)+1L]]<-list(role="places_3003",
    archive=list(file="places.source",sha256=hash_file(file.path(ref$root,"places.source"))),members=list(),
    derived=list(file="places.rds",sha256=hash_file(file.path(ref$root,"places.rds"))))
  writeLines(json_text(ref$manifest),file.path(ref$root,"geographic-reference-manifest.json"))
  submit<-function(key)submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester",key,families="geography",reference_root=ref$root)
  a<-submit("compatible-locality")
  testthat::with_mocked_bindings(execute_validation_run(repo$root,a$operation_id,"worker"),
    st_transform=function(...)stop("Coordinate conversion is deferred"),.package="sf")
  row<-query_validation_details(repo,a$operation_id,"geography")$records[[1]]
  expect_equal(row$checks[["GEO-10"]]$outcome,"pass")
  expect_equal(row$checks[["GEO-10"]]$details$reference_role,"places_3003")
  b<-submit("changed-locality")
  original<-prepare_validation_batches;changed<-FALSE
  testthat::with_mocked_bindings(execute_validation_run(repo$root,b$operation_id,"worker"),
    prepare_validation_batches=function(result){out<-original(result)
      if(!changed){writeLines("changed",file.path(ref$root,"places.source"));changed<<-TRUE};out},.package="ecodata")
  row<-query_validation_details(repo,b$operation_id,"geography")$records[[1]]
  expect_equal(row$checks[["GEO-10"]]$outcome,"not_evaluated")
  expect_equal(row$checks[["GEO-03"]]$outcome,"pass")
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("date and projected selections share one revision and one idempotent Run", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("x,y,locality,date\n1765000,4995000,Caleri,2020-03-15\n"))
  immediate<-function(repo,context){r<-prepare_date_information(repo,context$version_id,context$config$config_id,context$workspace_revision)
    list(is_alive=function()FALSE,get_result=function()r,kill=function()NULL)}
  launch<-function(repo,operation_id)execute_validation_run(repo$root,operation_id,"shared-worker")
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1)
      session$setInputs(validation_families=c("dates","geography"));session$setInputs(date_next=list(token=current_context()$token));date_information$poll();session$flushReact()
      tid<-date_information$local$request$preparation$tables[[1]]$table_id
      session$setInputs(geo_table=tid,info_structure_1="single",info_fields_1="3")
      do.call(session$setInputs,stats::setNames(list("ymd-dash"),date_information$format_id(1,3)))
      p<-geography_information$prefix(tid)
      v<-list(count=1,`1_label`="sampling",`1_x`="0",`1_y`="1",`1_locality`="2",`1_crs_value`="EPSG:3003")
      do.call(session$setInputs,stats::setNames(v,paste0(p,names(v))))
      confirm_guided_workspace_review(session,guided_review,current_context()$token)
      click<-list(token=current_context()$token,request_id=date_information$local$request_id)
      session$setInputs(validation_families=c("dates","geography"),date_run=click)
      runs<-list_validation_runs(repo)
      expect_equal(nrow(runs),1)
      if(nrow(runs)) {
        run<-get_validation_run(repo,runs$operation_id[1])
        expect_setequal(unlist(run$request$families),c("dates","geography"))
        expect_equal(query_validation_details(repo,run$operation_id,"dates")$total,1)
        expect_equal(query_validation_details(repo,run$operation_id,"geography")$total,1)
        expect_length(run$frozen$configuration$metadata$date_format_selection$mapping_ids,1)
      }
      session$setInputs(validation_families=c("dates","geography"),date_run=click)
      expect_equal(nrow(list_validation_runs(repo)),1)
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),2)
    })
  },start_date_information_worker=immediate,start_validation_worker=launch,.package="ecodata")
})

test_that("explicit datum names and conflicting zone headers never select a contradictory suggestion", {
  local_workspace_tasks()
  expect_equal(datum_suggestion("GAUSS BOAGA OVEST X",list(geodeticDatum="WGS 84"))$value,"EPSG:4326")
  expect_equal(datum_suggestion("GAUSS BOAGA OVEST X",list(crs="Unspecified regional datum"))$value,"")
  expect_equal(datum_suggestion(c("GAUSS BOAGA OVEST X","GAUSS BOAGA EST X"))$value,"")
})

test_that("projected country screening retains historical, overlap and disputed safeguards", {
  local_workspace_tasks()
  coordinate<-projected_coordinate_assessment("1765000","4995000","EPSG:3003")
  layer<-sf::st_sf(kind=c("country","country"),name=c("Alpha","Beta"),code=c("AA","BB"),
    geometry=sf::st_sfc(geographic_square(1760000,4990000,1770000,5000000),geographic_square(1760000,4990000,1770000,5000000),crs=3003))
  ref<-list(layers=list(places_3003=layer),available=list(places_3003=TRUE))
  expect_equal(geographic_place_assessment(coordinate,"AA",ref,"country",100)$outcome,"uncertain")
  ref$layers$places_3003<-layer[1,]
  expect_equal(geographic_place_assessment(coordinate,"AA",ref,"country",100)$outcome,"not_evaluated")
  ref$layers$disputed_3003<-sf::st_sfc(crs=3003);ref$available$disputed_3003<-TRUE
  expect_equal(geographic_place_assessment(coordinate,"AA",ref,"country",100)$outcome,"pass")
  ref$layers$disputed_3003<-sf::st_geometry(layer[1,])
  expect_equal(geographic_place_assessment(coordinate,"AA",ref,"country",100)$outcome,"uncertain")
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("x,y,country\n1765000,4995000,AA\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_geographic_declarations(repo,r,list(list(table_id=r$preparation$tables[[1]]$table_id,group_id="sampling",
    columns=c(x=0,y=1,country_code=2),crs=list(mode="table",value="EPSG:3003",evidence="Source"),
    country_context="historical",evidence="Run selections")),"tester",TRUE)
  prepared<-synthetic_geographic_reference();prepared$layers$places_3003<-layer[1,];prepared$available$places_3003<-TRUE
  out<-run_geographic_consistency(repo,f$v$version_id,cfg$config_id,prepared)
  expect_equal(out$groups[[1]]$rows[[1]]$checks[["GEO-06"]]$outcome,"uncertain")
})

test_that("unrelated projected reference failures preserve a saved WGS84 country outcome", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo);ref<-geography_reference_fixture()
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","unrelated-reference",families="geography",
    reference_root=ref$root,reference_manifest=ref$path)
  execute_validation_run(repo$root,op$operation_id,"worker")
  family<-get_validation_result(repo,op$operation_id)$families$geography
  after<-invalidate_geography_references(family,"places_3003")
  expect_equal(after$mappings[[1]]$rows[[1]]$checks[["GEO-06"]],family$mappings[[1]]$rows[[1]]$checks[["GEO-06"]])
})

test_that("projected diagnostics use the original X/Y component names", {
  local_workspace_tasks()
  result<-projected_coordinate_assessment("","2","EPSG:3003")
  expect_equal(result$checks[["GEO-02"]]$details$missing_components,list("x"))
  expect_named(result$checks[["GEO-03"]]$details,c("x","y"))
  spaced<-list(coordinate=projected_coordinate_assessment("1765000","4995000"," EPSG:3003 "))
  expect_setequal(geographic_reference_rule_ids(spaced,"places_3003"),c("GEO-06","GEO-10"))
})

test_that("locality geography uses spherical distances without conversion", {
  local_workspace_tasks()
  coordinate<-check_coordinate_pair("2","2",crs="EPSG:4326")
  ref<-list(layers=list(places_4326=sf::st_sf(kind="locality",name="Alpha",code="",
    geometry=sf::st_sfc(geographic_square(0,0,10,10),crs=4326))),available=list(places_4326=TRUE))
  expect_equal(geographic_place_assessment(coordinate,"Alpha",ref,"locality",100)$outcome,"pass")
})

test_that("Run retains geographic drafts from every visited archive table", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,full_archive(core="x,y,locality\n1765000,4995000,Caleri\n",extension="x,y,locality\n1766000,4996000,Caleri\n"))
  immediate<-function(repo,context){r<-prepare_date_information(repo,context$version_id,context$config$config_id,context$workspace_revision)
    list(is_alive=function()FALSE,get_result=function()r,kill=function()NULL)}
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1)
      session$setInputs(validation_families="geography");session$setInputs(date_next=list(token=current_context()$token));date_information$poll();session$flushReact()
      tables<-date_information$local$request$preparation$tables
      for(t in tables) {
        session$setInputs(geo_table=t$table_id)
        p<-geography_information$prefix(t$table_id)
        v<-list(count=1,`1_label`="sampling",`1_x`="0",`1_y`="1",`1_locality`="2",`1_crs_value`="EPSG:3003")
        do.call(session$setInputs,stats::setNames(v,paste0(p,names(v))))
      }
      draft<-geography_information$collect(TRUE)
      expect_length(draft$declarations,2)
      expect_setequal(draft$replace_table_ids,vapply(tables,`[[`,character(1),"table_id"))
    })
  },start_date_information_worker=immediate,.package="ecodata")
})

test_that("re-registering an existing group preserves its environment assessment", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-geography_execution_fixture(repo)
  immediate<-function(repo,context){r<-prepare_date_information(repo,context$version_id,context$config$config_id,context$workspace_revision)
    list(is_alive=function()FALSE,get_result=function()r,kill=function()NULL)}
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1)
      session$setInputs(validation_families="geography");session$setInputs(date_next=list(token=current_context()$token));date_information$poll();session$flushReact()
      session$setInputs(geo_table=date_information$local$request$preparation$tables[[1]]$table_id)
      draft<-geography_information$collect(TRUE)
      expect_equal(draft$declarations[[1]]$columns$environment,3)
      expect_equal(draft$declarations[[1]]$environment_values,list(marine="sea",terrestrial="land"))
    })
  },start_date_information_worker=immediate,.package="ecodata")
})
