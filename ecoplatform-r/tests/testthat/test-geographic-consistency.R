test_that("country resolution preserves raw codes and conflicting evidence", {
  ref<-synthetic_geographic_reference()
  out<-geographic_case(reference=ref)
  expect_equal(out$checks[["GEO-05"]]$outcome,"pass")
  expect_equal(out$checks[["GEO-06"]]$outcome,"pass")
  expect_equal(out$checks[["GEO-07"]]$outcome,"pass")
  expect_equal(out$checks[["GEO-08"]]$reason,"coordinate_uncertainty_unknown")
  expect_true("coordinate_uncertainty_unknown"%in%unlist(out$limitations))
  mismatch<-geographic_case(values=list(country="Alpha",country_code="BB"),reference=ref)
  expect_equal(mismatch$checks[["GEO-05"]]$severity,"warning")
  expect_equal(mismatch$checks[["GEO-06"]]$outcome,"not_evaluated")
  unknown<-geographic_case(values=list(country_code="-99"),reference=ref)
  expect_equal(unknown$checks[["GEO-05"]]$outcome,"uncertain")
  ref$lookup$code[[1]]<-"NA"
  namibia<-geographic_case(values=list(country_code="NA"),reference=ref)
  expect_equal(namibia$checks[["GEO-05"]]$outcome,"pass")
  expect_equal(namibia$original_values$country_code,"NA")
})

test_that("country borders, disputes and offshore expectations are conservative", {
  ref<-synthetic_geographic_reference()
  expect_equal(geographic_case(lon=12,reference=ref)$checks[["GEO-06"]]$severity,"warning")
  expect_equal(geographic_case(lon=.01,reference=ref)$checks[["GEO-06"]]$outcome,"uncertain")
  expect_equal(geographic_case(lon=10,lat=3,reference=ref)$checks[["GEO-06"]]$reason,"disputed_or_overlapping_territory")
  offshore<-geographic_case(lon=30,reference=ref)
  expect_equal(offshore$checks[["GEO-06"]]$outcome,"not_applicable")
  territorial<-geographic_case(lon=30,reference=ref,territorial_expectation=TRUE)
  expect_equal(territorial$checks[["GEO-06"]]$severity,"warning")
  historical<-geographic_case(lon=12,reference=ref,country_context="historical")
  expect_equal(historical$checks[["GEO-06"]]$outcome,"uncertain")
  coastal_layers<-ref$layers;coastal_layers$land<-sf::st_geometry(coastal_layers$countries)
  coastal_ref<-prepare_geographic_reference(coastal_layers,ref$lookup,
    list(reference_id="coastal-countries",licence="Synthetic",viewpoint="synthetic"))
  expect_equal(geographic_case(lon=-.01,reference=coastal_ref)$checks[["GEO-06"]]$outcome,"not_applicable")
})

test_that("coastal and inland-water uncertainty never becomes habitat proof", {
  ref<-synthetic_geographic_reference()
  expect_equal(geographic_case(lon=24.99,reference=ref)$checks[["GEO-07"]]$outcome,"uncertain")
  expect_equal(geographic_case(lon=5,lat=5,reference=ref)$checks[["GEO-07"]]$reason,"inland_water_or_boundary")
  expect_equal(geographic_case(lon=2,values=list(environment="sea"),reference=ref)$checks[["GEO-07"]]$severity,"warning")
  expect_equal(geographic_case(lon=30,values=list(environment="sea"),reference=ref)$checks[["GEO-07"]]$outcome,"pass")
  expect_equal(geographic_case(values=list(environment="freshwater"),reference=ref)$checks[["GEO-07"]]$outcome,"not_evaluated")
  expect_equal(geographic_case(values=list(),reference=ref)$checks[["GEO-07"]]$outcome,"not_applicable")
})

test_that("uncertainty validates separately and expands inclusive review margins", {
  ref<-synthetic_geographic_reference()
  for(u in c("0","-1","Inf","unknown")) {
    out<-geographic_case(values=list(country_code="AA",environment="land",uncertainty=u),reference=ref)
    expect_equal(out$checks[["GEO-08"]]$severity,"warning")
    expect_equal(out$checks[["GEO-06"]]$outcome,"not_evaluated")
    expect_equal(out$checks[["GEO-07"]]$outcome,"not_evaluated")
  }
  near<-geographic_case(lon=.046,reference=ref,values=list(country_code="AA",uncertainty="1000"))
  expect_equal(near$checks[["GEO-06"]]$outcome,"uncertain")
  expect_equal(near$margin_m$country,6000)
  expect_equal(geographic_case(lon=.046,reference=ref)$checks[["GEO-06"]]$outcome,"pass")
  point<-s2::s2_lnglat(.046,2)
  distance<-geographic_distance(point,ref$geographies$country_boundaries[1])
  exact<-geographic_case(lon=.046,reference=ref,spatial_margins=list(country_m=distance,coast_m=5000))
  expect_equal(exact$checks[["GEO-06"]]$outcome,"uncertain")
})

test_that("coordinate and reference failures do not disable independent country checks", {
  ref<-synthetic_geographic_reference()
  bad<-check_geographic_consistency(check_coordinate_pair("95","12",crs="EPSG:4326"),
    values=list(country_code="AA"),reference=ref)
  expect_equal(bad$checks[["GEO-05"]]$outcome,"pass")
  expect_equal(bad$checks[["GEO-06"]]$outcome,"not_evaluated")
  missing<-geographic_case(reference=NULL)
  expect_equal(missing$checks[["GEO-05"]]$outcome,"not_evaluated")
  expect_equal(missing$checks[["GEO-08"]]$outcome,"not_evaluated")
  ref$available$lakes<-FALSE
  out<-geographic_case(reference=ref)
  expect_equal(out$checks[["GEO-06"]]$outcome,"pass")
  expect_equal(out$checks[["GEO-07"]]$outcome,"not_evaluated")
})

test_that("geodesic geometry handles both dateline representations and poles", {
  countries<-sf::st_sf(unit_id="D",code="DD",name="Dateline",geometry=sf::st_sfc(
    geographic_square(170,-10,-170,10),crs=4326))
  ref<-prepare_geographic_reference(list(countries=countries,land=sf::st_geometry(countries),
    lakes=sf::st_sfc(crs=4326),disputed=sf::st_sfc(crs=4326)),
    data.frame(unit_id="D",code="DD",name="Dateline"),list(reference_id="dateline",licence="Synthetic",viewpoint="synthetic"))
  a<-geographic_case(lon=180,lat=0,values=list(country_code="DD"),reference=ref)
  b<-geographic_case(lon=-180,lat=0,values=list(country_code="DD"),reference=ref)
  expect_equal(a$checks[["GEO-06"]]$outcome,"pass")
  expect_equal(a$checks[["GEO-06"]]$outcome,b$checks[["GEO-06"]]$outcome)
  polar<-geographic_case(lon=0,lat=90,values=list(environment="sea"),reference=ref)
  expect_equal(polar$checks[["GEO-07"]]$outcome,"pass")
})

test_that("mapped geographic execution is read-only and preserves per-rule totals", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("lat,lon,code,habitat,u\n2,2,AA,land,100\n2,12,AA,land,0\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  d<-list(table_id=r$preparation$tables[[1]]$table_id,group_id="sampling",
    columns=c(latitude=0,longitude=1,country_code=2,environment=3,uncertainty=4),
    crs=list(mode="table",value="EPSG:4326",evidence="Confirmed datum"),evidence="Confirmed roles",
    environment_values=list(marine="sea",terrestrial="land"))
  cfg<-save_geographic_declarations(repo,r,list(d),"tester",TRUE)
  before<-list_configurations(repo,f$v$version_id)
  out<-run_geographic_consistency(repo,f$v$version_id,cfg$config_id,reference=synthetic_geographic_reference())
  expect_equal(out$groups[[1]]$evaluated_rows,2)
  expect_equal(out$groups[[1]]$rows[[2]]$checks[["GEO-08"]]$severity,"warning")
  expect_equal(out$groups[[1]]$rows[[1]]$coordinate$original_values$latitude,"2")
  expect_equal(out$groups[[1]]$rows[[1]]$coordinate$components$longitude$value,2)
  expect_equal(out$groups[[1]]$rows[[1]]$coordinate$crs$original,"EPSG:4326")
  for(c in out$groups[[1]]$summary$rules)expect_equal(sum(unlist(c)),2)
  expect_equal(list_configurations(repo,f$v$version_id),before)
  expect_equal(nrow(list_operations(repo)),0)
  expect_true(verify_input(repo,f$v$version_id)$ok)
  expect_equal(out$context$reference$reference_id,"synthetic-1.0")
  cancelled<-run_geographic_consistency(repo,f$v$version_id,cfg$config_id,reference=NULL,cancelled=function()TRUE)
  expect_equal(cancelled$status,"cancelled")
  expect_length(cancelled$groups[[1]]$rows,0)
})

test_that("reference loading detects changed evidence independently per layer", {
  ref<-synthetic_geographic_reference();root<-tempfile("reference-fixture-");dir.create(root)
  # Match the real builder's explicit unit/code/name attribute derivation.
  countries<-ref$layers$countries
  countries$ISO_A2<-countries$code;countries$GEOUNIT<-countries$name
  ref$layers$countries<-countries
  products<-lapply(names(ref$layers),function(role){
    raw<-paste0(role,".source");derived<-paste0(role,".rds")
    writeBin(charToRaw(paste("Original reference",role)),file.path(root,raw))
    saveRDS(ref$layers[[role]],file.path(root,derived))
    list(role=role,archive=list(file=raw,sha256=hash_file(file.path(root,raw))),
      members=list(),derived=list(file=derived,sha256=hash_file(file.path(root,derived))))
  })
  manifest<-list(contract_version="geographic-reference-manifest-1.0",reference_id="synthetic-files",
    licence="Synthetic",viewpoint="synthetic",products=products,
    lookup_hash=hash_text(json_text(as.list(geographic_lookup(countries)))))
  saveRDS(geographic_lookup(countries),file.path(root,"lookup.rds"))
  manifest$lookup_file<-list(file="lookup.rds",sha256=hash_file(file.path(root,"lookup.rds")))
  path<-file.path(root,"manifest.json");writeLines(json_text(manifest),path)
  loaded<-load_geographic_reference(root,path)
  expect_true(all(unlist(loaded$available)))
  expect_equal(geographic_case(reference=loaded)$checks[["GEO-06"]]$outcome,"pass")
  writeBin(charToRaw("changed"),file.path(root,"lakes.source"))
  damaged<-load_geographic_reference(root,path)
  expect_false(damaged$available$lakes)
  expect_true(damaged$available$countries)
  expect_equal(geographic_case(reference=damaged)$checks[["GEO-07"]]$outcome,"not_evaluated")
  expect_equal(geographic_case(reference=damaged)$checks[["GEO-06"]]$outcome,"pass")
  expect_equal(geographic_reference_files_ok(loaded),"lakes")
  writeBin(charToRaw("changed country geometry"),file.path(root,"countries.rds"))
  independent<-load_geographic_reference(root,path)
  expect_false(independent$available$countries)
  expect_true(independent$available$lookup)
  expect_equal(geographic_case(reference=independent)$checks[["GEO-05"]]$outcome,"pass")
  expect_equal(geographic_case(reference=independent)$checks[["GEO-06"]]$outcome,"not_evaluated")
})

test_that("ambiguous codes and unknown names are not silently assigned", {
  ref<-synthetic_geographic_reference()
  ref$lookup$code<-c("AA","AA")
  ambiguous<-geographic_case(reference=ref)
  expect_equal(ambiguous$checks[["GEO-05"]]$outcome,"uncertain")
  expect_equal(ambiguous$checks[["GEO-06"]]$outcome,"not_evaluated")
  name<-geographic_case(reference=ref,values=list(country="  alpha  "))
  expect_equal(name$checks[["GEO-05"]]$outcome,"pass")
  expect_equal(name$original_values$country,"  alpha  ")
  expect_equal(geographic_case(values=list(country="Unlisted old country"))$checks[["GEO-05"]]$outcome,"uncertain")
})

test_that("frozen spatial settings and cancellation are retained independently", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("lat,lon,datum\n2,2,EPSG:4326\n3,3,EPSG:4326\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  d<-list(table_id=r$preparation$tables[[1]]$table_id,group_id="sampling",columns=c(latitude=0,longitude=1),
    crs=list(mode="table",value="EPSG:4326",evidence="Source datum"),evidence="Confirmed roles",
    spatial_margins=list(country_m=6000,coast_m=7000),country_context="historical",territorial_expectation=TRUE)
  cfg<-save_geographic_declarations(repo,r,list(d),"tester",TRUE)
  group<-geographic_groups(cfg)[[1]]
  expect_equal(group$spatial_margins$coast_m,7000)
  expect_true(group$territorial_expectation)
  original<-check_geographic_consistency;n<-0L
  out<-testthat::with_mocked_bindings(run_geographic_consistency(repo,f$v$version_id,cfg$config_id,
    reference=synthetic_geographic_reference(),cancelled=function()n>=1L),
    check_geographic_consistency=function(...){n<<-n+1L;original(...)},.package="ecodata")
  expect_equal(out$status,"cancelled")
  expect_length(out$groups[[1]]$rows,0)
  expect_equal(nrow(list_operations(repo)),0)
})

test_that("repeated observations retain separate row evidence without repeated geometry work", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("lat,lon,code\n2,2,AA\n2,2,AA\n2,2,AA\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  d<-list(table_id=r$preparation$tables[[1]]$table_id,group_id="sampling",columns=c(latitude=0,longitude=1,country_code=2),
    crs=list(mode="table",value="EPSG:4326",evidence="Source datum"),evidence="Confirmed roles")
  cfg<-save_geographic_declarations(repo,r,list(d),"tester",TRUE)
  n<-0L;original<-check_geographic_consistency
  out<-testthat::with_mocked_bindings(run_geographic_consistency(repo,f$v$version_id,cfg$config_id,reference=synthetic_geographic_reference()),
    check_geographic_consistency=function(...){n<<-n+1L;original(...)},.package="ecodata")
  expect_equal(n,1L)
  expect_equal(out$groups[[1]]$evaluated_rows,3)
  expect_equal(length(unique(vapply(out$groups[[1]]$rows,`[[`,character(1),"row_locator"))),3)
  expect_equal(out$groups[[1]]$summary$rules[["GEO-06"]]$pass,3)
})
