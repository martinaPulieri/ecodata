# Keep these tests independent of the pending asynchronous-workspace test helper.
local_geographical_workspace <- function(.env=parent.frame()) {
  if(!exists("start_workspace_task",envir=asNamespace("ecodata"),inherits=FALSE))return(invisible(NULL))
  testthat::local_mocked_bindings(start_workspace_task=function(repo,kind,request){
    value<-tryCatch({result<-run_workspace_task(repo,kind,request)
      if(kind=="submit")start_validation_worker(repo,result$operation$operation_id);result},error=identity)
    list(is_alive=function()FALSE,ready=function()TRUE,kill=function()NULL,
      get_result=function(){if(inherits(value,"error"))stop(value);value})
  },.package="ecodata",.env=.env)
}

locality_reference <- function(epsg=3003L) {
  x <- if(epsg==3004L) 2300000 else 1700000
  layer <- sf::st_sf(kind=c("locality","locality"),name=c("Laguna di Venezia","Venezia"),
    code=c("VE-LAGOON","027042"),feature_id=c("ARPAV:VE","ISTAT:027042"),
    locality_type=c("lagoon","municipality"),parent=c("Veneto|Italy|IT","Veneto|Venezia|Italy|IT"),
    aliases=c("Venezia|Laguna Venezia","Venice"),accuracy_m=c(10,NA_real_),
    source_release=c("2022","2026-01-01"),
    geometry=sf::st_sfc(geographic_square(x,5000000,x+10000,5010000),
      geographic_square(x+20000,5000000,x+30000,5010000),crs=epsg))
  prepare_geographic_reference(setNames(list(layer),paste0("places_",epsg)),NULL,
    list(reference_id="typed-test",licence="Synthetic",viewpoint="test"))
}

test_that("locality type and scoped aliases distinguish lagoon from municipality in both zones", {
  for(epsg in c(3003L,3004L)) {
    x<-if(epsg==3004L)2305000 else 1705000
    point<-projected_coordinate_assessment(as.character(x),"5005000",paste0("EPSG:",epsg))
    ref<-locality_reference(epsg)
    check<-geographic_locality_assessment(point,"Venezia",ref,list(type="lagoon",parent_area="Veneto",margin_m=100))
    expect_equal(check$outcome,"pass")
    expect_equal(check$details$feature_id,"ARPAV:VE")
    expect_equal(check$details$margin_m,110)
    expect_equal(geographic_locality_assessment(point,"Venezia",ref,list(type="municipality",margin_m=100))$outcome,"finding")
    expect_equal(geographic_locality_assessment(point,"Venezia",ref,list(type="lagoon",parent_area="Lazio"))$outcome,"uncertain")
    expect_equal(geographic_locality_assessment(point,"Venezia",ref,list(type="unspecified"))$outcome,"uncertain")
  }
})

test_that("locality margins include uncertainty and missing references never pass", {
  ref<-locality_reference();point<-projected_coordinate_assessment("1700050","5005000","EPSG:3003")
  settings<-list(type="lagoon",margin_m=20)
  expect_equal(geographic_locality_assessment(point,"Venezia",ref,settings,uncertainty_m=25)$outcome,"uncertain")
  expect_equal(geographic_locality_assessment(point,"Venezia",ref,settings)$outcome,"pass")
  expect_equal(geographic_locality_assessment(point,"Venezia",NULL,settings)$outcome,"not_evaluated")
  expect_equal(geographic_locality_assessment(point,"Venezia",ref,list(type="station"))$outcome,"not_evaluated")
  expect_equal(geographic_locality_assessment(point,"Venezia",ref,settings,country_context="historical")$outcome,"uncertain")
  expect_error(geographic_locality_settings(list(locality=list(type="lagoon",margin_m=-1))),"margin")
})

test_that("wrong-zone and swapped axes produce locality mismatches without corrections", {
  wrong<-projected_coordinate_assessment("1705000","5005000","EPSG:3004")
  swapped<-projected_coordinate_assessment("5005000","1705000","EPSG:3003")
  expect_equal(geographic_locality_assessment(wrong,"Venezia",locality_reference(3004L),list(type="lagoon"))$outcome,"finding")
  expect_equal(geographic_locality_assessment(swapped,"Venezia",locality_reference(),list(type="lagoon"))$outcome,"finding")
  expect_equal(wrong$original_values,list(x="1705000",y="5005000"))
})

test_that("WGS84 localities use geodesic distances and reference attributes affect provenance", {
  layer<-locality_reference()$layers$places_3003[1,]
  sf::st_geometry(layer)<-sf::st_sfc(geographic_square(12,45,13,46),crs=4326)
  a<-prepare_geographic_reference(list(places_4326=layer),NULL,
    list(reference_id="wgs",licence="Synthetic",viewpoint="test"))
  check<-geographic_locality_assessment(check_coordinate_pair("45.5","12.5",crs="EPSG:4326"),"Venezia",a,list(type="lagoon"))
  expect_equal(check$outcome,"pass");expect_gt(check$details$boundary_distance_m,30000)
  layer$aliases<-"New alias"
  b<-prepare_geographic_reference(list(places_4326=layer),NULL,
    list(reference_id="wgs",licence="Synthetic",viewpoint="test"))
  expect_false(identical(a$manifest$reference_hash,b$manifest$reference_hash))
})

test_that("locality metadata and evidence survive a saved run and repository restart", {
  local_geographical_workspace();repo<-new_test_repo()
  f<-full_fixture(repo,write_fixture("x,y,locality\n1705000,5005000,Venezia\n"))
  request<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  d<-list(table_id=request$preparation$tables[[1]]$table_id,group_id="lagoon",columns=c(x=0,y=1,locality=2),
    crs=list(mode="table",value="EPSG:3003",evidence="source"),evidence="operator",
    locality=list(type="lagoon",parent_area="Veneto",margin_m=100))
  cfg<-save_geographic_declarations(repo,request,list(d),"tester",TRUE)
  expect_equal(geographic_groups(cfg)[[1]]$locality$type,"lagoon")
  evaluation<-run_geographic_consistency(repo,f$v$version_id,cfg$config_id,locality_reference())
  check<-evaluation$groups[[1]]$rows[[1]]$checks[["GEO-10"]]
  expect_equal(check$outcome,"pass")
  expect_equal(check$details$feature_id,"ARPAV:VE")
  expect_equal(evaluation$groups[[1]]$rows[[1]]$evidence$locality$feature_id,"ARPAV:VE")
  close_repository(repo);repo<-open_repository(repo$root);on.exit(close_repository(repo),add=TRUE)
  expect_equal(geographic_groups(get_configuration(repo,cfg$config_id))[[1]]$locality$margin_m,100)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("readiness distinguishes typed locality coverage without loading geometry", {
  root<-tempfile();dir.create(root)
  manifest<-list(contract_version="geographic-reference-manifest-1.0",reference_id="test-bundle",
    products=list(list(role="places_3003",locality_types=list("lagoon"),publisher="ARPAV",source_release="2022")))
  writeLines(json_text(manifest),file.path(root,"geographic-reference-manifest.json"))
  expect_match(geographic_reference_readiness(root,"EPSG:3003","lagoon")$status,"Available")
  expect_match(geographic_reference_readiness(root,"EPSG:3004","lagoon")$status,"Unavailable")
  expect_match(geographic_reference_readiness(root,"EPSG:3003","municipality")$status,"Unavailable")
  expect_match(geographic_reference_readiness(NULL,"EPSG:3003","lagoon")$status,"Unavailable")
})

test_that("the existing geographical form collects typed settings for the single Run action", {
  local_geographical_workspace();repo<-new_test_repo()
  f<-full_fixture(repo,write_fixture("x,y,LAGUNA\n1705000,5005000,Venezia\n"))
  immediate<-function(repo,context){r<-prepare_date_information(repo,context$version_id,context$config$config_id,context$workspace_revision)
    list(is_alive=function()FALSE,get_result=function()r,kill=function()NULL)}
  testthat::local_mocked_bindings(start_date_information_worker=immediate,.package="ecodata")
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id)
    session$setInputs(form_context=current_context()$token,inspect=1,validation_families="geography")
    prepare_guided_test_run(session,repo,current_context(),date_information,"geography")
    tid<-date_information$local$request$preparation$tables[[1]]$table_id
    session$setInputs(geo_table=tid);p<-geography_information$prefix(tid)
    v<-list(count=1,`1_label`="lagoon",`1_x`="0",`1_y`="1",`1_locality`="2",`1_crs_value`="EPSG:3003",
      `1_locality_type`="lagoon",`1_parent_area`="Veneto",`1_locality_margin`=125)
    do.call(session$setInputs,stats::setNames(v,paste0(p,names(v))))
    collected<-geography_information$collect()
    expect_equal(collected$declarations[[1]]$locality,list(type="lagoon",parent_area="Veneto",margin_m=125))
    expect_match(output$geographic_group_fields$html,"Reference readiness")
  })
})

test_that("reference preparation rejects ballpark operations and preserves source identities", {
  expect_error(select_locality_operation(data.frame(description="Ballpark offset",accuracy=1,
    instantiable=TRUE,definition="bad")),"accurate")
  expect_error(select_locality_operation(data.frame(description="Missing grid",accuracy=1,
    instantiable=FALSE,definition="bad")),"accurate")
  expect_equal(select_locality_operation(data.frame(description=c("Approximate datum", "Known operation"),
    accuracy=c(NA,4),instantiable=c(TRUE,TRUE),definition=c("bad","good")))$definition,"good")
  x<-sf::st_sf(nome=c("LAGUNA DI VENEZIA - PROPRIA","LAGUNA DI VENEZIA - VALLE PERINI","LAGUNA DI CALERI"),
    tipo=rep("Laguna - Valle",3),geometry=sf::st_sfc(geographic_square(0,0,10,10),
      geographic_square(10,0,20,10),geographic_square(30,0,40,10),crs=3003))
  lagoons<-prepare_veneto_lagoons(x)
  expect_equal(nrow(lagoons),2)
  expect_setequal(lagoons$name,c("Laguna di Venezia","LAGUNA DI CALERI"))
  expect_equal(lagoons$aliases[lagoons$name=="Laguna di Venezia"],"Venezia|Laguna Venezia")
})

test_that("typed locality evidence is persisted and revoked if its reference changes before commit", {
  local_geographical_workspace();repo<-new_test_repo()
  f<-full_fixture(repo,write_fixture("x,y,locality\n1705000,5005000,Venezia\n"))
  request<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_geographic_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    group_id="lagoon",columns=c(x=0,y=1,locality=2),crs=list(mode="table",value="EPSG:3003",evidence="source"),
    evidence="operator",locality=list(type="lagoon",parent_area="05",margin_m=100))),"tester",TRUE)
  ref<-geography_reference_fixture();layer<-locality_reference()$layers$places_3003
  layer$parent<-paste0(layer$parent,"|05")
  saveRDS(layer,file.path(ref$root,"typed.rds"));writeLines("pinned typed source",file.path(ref$root,"typed.source"))
  ref$manifest$products[[length(ref$manifest$products)+1L]]<-list(role="places_3003",locality_types=list("lagoon","municipality"),
    archive=list(file="typed.source",sha256=hash_file(file.path(ref$root,"typed.source"))),members=list(),
    derived=list(file="typed.rds",sha256=hash_file(file.path(ref$root,"typed.rds"))))
  writeLines(json_text(ref$manifest),file.path(ref$root,"geographic-reference-manifest.json"))
  submit<-function(key)submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester",key,families="geography",reference_root=ref$root)
  op<-submit("typed-good");execute_validation_run(repo$root,op$operation_id,"worker")
  row<-query_validation_details(repo,op$operation_id,"geography")$records[[1]]
  expect_equal(row$checks[["GEO-10"]]$outcome,"pass");expect_equal(row$evidence$locality$feature_id,"ARPAV:VE")
  op<-submit("typed-changed");original<-prepare_validation_batches;changed<-FALSE
  testthat::with_mocked_bindings(execute_validation_run(repo$root,op$operation_id,"worker"),
    prepare_validation_batches=function(result){out<-original(result)
      if(!changed){writeLines("changed",file.path(ref$root,"typed.source"));changed<<-TRUE};out},.package="ecodata")
  row<-query_validation_details(repo,op$operation_id,"geography")$records[[1]]
  expect_equal(row$checks[["GEO-10"]]$outcome,"not_evaluated")
  expect_null(row$evidence$locality);expect_null(row$margin_m$locality)
  expect_equal(row$coordinate$original_values,list(x="1705000",y="5005000"))
})
