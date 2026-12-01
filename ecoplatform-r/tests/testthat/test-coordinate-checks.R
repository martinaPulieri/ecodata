coordinate_rule <- function(x,id) x$checks[[id]]

test_that("coordinate numeric syntax and raw representation follow confirmed decimal settings", {
  out<-check_coordinate_pair(" +4.19e1 ",".5",crs="EPSG:4326")
  expect_equal(out$original_values$latitude," +4.19e1 ")
  expect_equal(out$components$latitude$value,41.9)
  expect_equal(coordinate_rule(out,"GEO-03")$outcome,"pass")
  expect_equal(coordinate_rule(out,"GEO-09")$severity,"information")
  comma<-check_coordinate_pair("41,9","12,5",crs="WGS84",decimal_mark=",")
  expect_equal(comma$components$longitude$value,12.5)
  expect_equal(coordinate_rule(comma,"GEO-04")$outcome,"pass")
  expect_equal(coordinate_rule(check_coordinate_pair("41,9","12"),"GEO-03")$severity,"critical")
  for(v in c("NA","NULL","NaN","Inf","-Inf","1e999"))
    expect_equal(coordinate_rule(check_coordinate_pair(v,"12"),"GEO-03")$severity,"critical",info=v)
  for(v in c("41N","41E","-.5W","41 30 0 N","41°30'","41 metres",".5N",".5 metres","41,9.2","1,000.2"))
    expect_equal(coordinate_rule(check_coordinate_pair(v,"12"),"GEO-03")$severity,"warning",info=v)
})

test_that("zero, signs and inclusive boundaries are valid without correction", {
  for(pair in list(c("0","0"),c("-0","0.0"),c("90","180"),c("-90","-180"),c("1.","+12"))) {
    out<-check_coordinate_pair(pair[1],pair[2],crs="EPSG:4326")
    expect_equal(coordinate_rule(out,"GEO-04")$outcome,"pass")
    expect_equal(out$original_values$longitude,pair[2])
  }
  for(pair in list(c("90.01","0"),c("-90.01","0"),c("0","180.1"),c("0","-180.1")))
    expect_equal(coordinate_rule(check_coordinate_pair(pair[1],pair[2],crs="WGS 84"),"GEO-04")$severity,"critical")
})

test_that("missing values, exact markers and component outcomes remain separate", {
  both<-check_coordinate_pair("\u00a0","\t\n",crs="EPSG:4326")
  expect_equal(coordinate_rule(both,"GEO-02")$severity,"information")
  expect_equal(coordinate_rule(both,"GEO-03")$outcome,"not_evaluated")
  expect_equal(coordinate_rule(both,"GEO-04")$outcome,"not_evaluated")
  one<-check_coordinate_pair("41","",crs="EPSG:4326")
  expect_equal(coordinate_rule(one,"GEO-02")$severity,"warning")
  expect_equal(coordinate_rule(one,"GEO-03")$outcome,"not_evaluated")
  expect_equal(one$components$latitude$status,"valid")
  marked<-check_coordinate_pair("-999","12",missing_markers=list(latitude="-999"))
  expect_equal(marked$components$latitude$status,"missing")
  expect_equal(check_coordinate_pair(" -999 ","12",missing_markers=list(latitude="-999"))$components$latitude$status,"valid")
  expect_equal(check_coordinate_pair("-999","12")$components$latitude$status,"valid")
  two<-check_coordinate_pair("bad","also bad",crs="EPSG:4326")
  expect_length(two$checks,5)
  expect_equal(coordinate_rule(two,"GEO-03")$severity,"critical")
  expect_equal(coordinate_rule(two,"GEO-04")$outcome,"not_evaluated")
  expect_error(check_coordinate_pair(NA_character_,"12"),"decoded")
})

test_that("range prerequisites never infer a CRS from plausible values", {
  for(crs in list(NULL,"","EPSG:32633","NAD27","not recorded")) {
    out<-check_coordinate_pair("41","12",crs=crs)
    expect_equal(coordinate_rule(out,"GEO-03")$outcome,"pass")
    expect_equal(coordinate_rule(out,"GEO-04")$outcome,"not_evaluated")
  }
  expect_equal(coordinate_rule(check_coordinate_pair("41","12",crs="wgs84"),"GEO-04")$outcome,"pass")
  expect_error(check_coordinate_pair("41","12",decimal_mark="?"),"decimal")
})

test_that("malformed exponents and exact range boundaries cannot become false passes", {
  for(v in c("1e+","1e","0x10","1e 2","1e\t2"))
    expect_equal(coordinate_rule(check_coordinate_pair(v,"12",crs="EPSG:4326"),"GEO-03")$severity,"critical",info=v)
  for(v in c("90.000000000000000001","9.0000000000000000001e1","-90.000000000000000001"))
    expect_equal(coordinate_rule(check_coordinate_pair(v,"0",crs="EPSG:4326"),"GEO-04")$severity,"critical",info=v)
  expect_equal(coordinate_rule(check_coordinate_pair("90.000000000000000000","180",crs="EPSG:4326"),"GEO-04")$outcome,"pass")
})

coordinate_fixture <- function(repo,text="lat,lon,datum\n95.2,12,EPSG:4326\n0,0,\n41,,EPSG:4326\n") {
  f<-full_fixture(repo,write_fixture(text))
  request<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  t<-request$preparation$tables[[1]]
  d<-list(table_id=t$table_id,group_id="sampling",columns=c(latitude=0,longitude=1,crs=2),
    crs=list(mode="column",value="",evidence="Per-record datum"),evidence="Confirmed coordinates")
  f$cfg<-save_geographic_declarations(repo,request,list(d),"tester",TRUE)
  f
}

test_that("mapped coordinate execution reconciles rule coverage and writes nothing", {
  repo<-new_test_repo();f<-coordinate_fixture(repo)
  before<-list_configurations(repo,f$v$version_id)
  out<-run_coordinate_validation(repo,f$v$version_id,f$cfg$config_id)
  expect_equal(out$status,"completed_with_limitations")
  expect_length(out$groups,1)
  g<-out$groups[[1]]
  expect_equal(g$population_count,3)
  expect_equal(g$evaluated_rows,3)
  expect_equal(g$rows[[1]]$original_values$latitude,"95.2")
  expect_equal(g$rows[[2]]$checks[["GEO-04"]]$reason,"missing_crs")
  expect_equal(g$summary$rules[["GEO-04"]]$finding,1)
  expect_equal(g$summary$rules[["GEO-04"]]$not_evaluated,2)
  for(counts in g$summary$rules)expect_equal(sum(unlist(counts)),3)
  expect_equal(out$context$config_hash,f$cfg$context_hash)
  expect_match(out$context$rules$sha256,"^[a-f0-9]{64}$")
  expect_equal(list_configurations(repo,f$v$version_id),before)
  expect_equal(nrow(list_operations(repo)),0)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("unconfirmed, stale, limited and cancelled coordinate groups never pass", {
  repo<-new_test_repo();f<-coordinate_fixture(repo)
  empty<-run_coordinate_validation(repo,f$v$version_id,get_configuration(repo,f$cfg$parent_config_id)$config_id)
  expect_equal(empty$status,"completed_with_limitations")
  expect_length(empty$groups,0)
  expect_match(empty$reason,"confirmed")
  limited<-run_coordinate_validation(repo,f$v$version_id,f$cfg$config_id,max_output_rows=2)
  expect_equal(limited$groups[[1]]$status,"limited")
  expect_length(limited$groups[[1]]$rows,0)
  expect_equal(limited$groups[[1]]$not_evaluated_rows,3)
  cancelled<-run_coordinate_validation(repo,f$v$version_id,f$cfg$config_id,cancelled=function()TRUE)
  expect_equal(cancelled$status,"cancelled")
  expect_length(cancelled$groups[[1]]$rows,0)
  parsers<-f$cfg$parsers;parsers[[1]]$decimal_mark<-","
  changed<-save_configuration(repo,f$v$version_id,parsers=parsers,metadata=f$cfg$metadata,
    expected_revision=f$cfg$revision,actor_id="tester")
  stale<-run_coordinate_validation(repo,f$v$version_id,changed$config_id)
  expect_equal(stale$groups[[1]]$status,"not_evaluated")
  expect_match(stale$groups[[1]]$reason,"stale")
})

test_that("multiple groups reconcile independently under a shared output budget", {
  repo<-new_test_repo();f<-coordinate_fixture(repo,"lat,lon,datum\n0,0,EPSG:4326\n")
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id);t<-r$preparation$tables[[1]]
  a<-list(table_id=t$table_id,group_id="first",columns=c(latitude=0,longitude=1),
    crs=list(mode="table",value="EPSG:4326",evidence="Source datum"),evidence="Confirmed field roles")
  b<-a;b$group_id<-"second"
  cfg<-save_geographic_declarations(repo,r,list(a,b),"tester",TRUE)
  out<-run_coordinate_validation(repo,f$v$version_id,cfg$config_id,max_output_rows=1)
  expect_equal(out$groups[[1]]$status,"completed")
  expect_equal(out$groups[[2]]$status,"limited")
  expect_equal(out$groups[[2]]$summary$rules[["GEO-03"]]$not_evaluated,1)
  expect_length(out$groups[[2]]$rows,0)
  r<-prepare_geographic_information(repo,f$v$version_id,cfg$config_id)
  a$missing_markers<-list(latitude="0")
  expect_error(save_geographic_declarations(repo,r,list(a),"tester",TRUE),"zero")
  a$missing_markers<-list(latitude="-999")
  marked<-save_geographic_declarations(repo,r,list(a),"tester",TRUE)
  expect_equal(run_coordinate_validation(repo,f$v$version_id,marked$config_id)$groups[[1]]$rows[[1]]$components$latitude$status,"valid")
  r<-prepare_geographic_information(repo,f$v$version_id,marked$config_id)
  a$missing_markers<-list(latitude=character(),longitude=character())
  no_markers<-save_geographic_declarations(repo,r,list(a),"tester",TRUE)
  expect_equal(run_coordinate_validation(repo,f$v$version_id,no_markers$config_id)$groups[[1]]$status,"completed")
})

test_that("cancellation during assessment discards every partial group", {
  repo<-new_test_repo();f<-coordinate_fixture(repo)
  assessed<-0L;original<-coordinate_pair_assessment
  out<-testthat::with_mocked_bindings(
    run_coordinate_validation(repo,f$v$version_id,f$cfg$config_id,cancelled=function()assessed>=1L),
    coordinate_pair_assessment=function(...){assessed<<-assessed+1L;original(...)},.package="ecodata")
  expect_equal(out$status,"cancelled")
  expect_true(all(vapply(out$groups,function(g)!length(g$rows),logical(1))))
  expect_equal(nrow(list_operations(repo)),0)
  expect_error(run_coordinate_validation(repo,f$v$version_id,f$cfg$config_id,cancelled=function()NA),"cancellation")
})

test_that("external byte changes after numeric assessment invalidate scoped results", {
  repo<-new_test_repo();f<-coordinate_fixture(repo)
  original<-coordinate_pair_assessment
  changed<-FALSE
  testthat::with_mocked_bindings({
    out<-run_coordinate_validation(repo,f$v$version_id,f$cfg$config_id)
    expect_equal(out$groups[[1]]$status,"not_evaluated")
    expect_match(out$groups[[1]]$reason,"integrity")
    expect_length(out$groups[[1]]$rows,0)
  },coordinate_pair_assessment=function(...){
    result<-original(...)
    if(!changed){writeBin(charToRaw("tampered"),get_input(repo,f$v$version_id)$resources$owned_path[[1]]);changed<<-TRUE}
    result
  },.package="ecodata")
})

test_that("an unreadable sibling resource does not disable usable coordinate checks", {
  repo<-new_test_repo()
  v<-register_input(c(write_fixture("lat,lon,datum\n0,0,EPSG:4326\n"),
    write_fixture("lat,lon,datum\n95,12,EPSG:4326\n")),list(title="Independent coordinates"),repo)
  cfg<-make_config(repo,v$version_id)
  request<-prepare_geographic_information(repo,v$version_id,cfg$config_id)
  declarations<-lapply(request$preparation$tables,function(t)list(table_id=t$table_id,
    group_id="sampling",columns=c(latitude=0,longitude=1),
    crs=list(mode="table",value="EPSG:4326",evidence="Confirmed source datum"),evidence="Declared geographic roles"))
  saved<-save_geographic_declarations(repo,request,declarations,"tester",TRUE)
  resources<-get_input(repo,v$version_id)$resources
  writeBin(charToRaw("tampered"),resources$owned_path[[2]])
  out<-run_coordinate_validation(repo,v$version_id,saved$config_id)
  expect_equal(out$groups[[1]]$status,"completed")
  expect_equal(out$groups[[1]]$rows[[1]]$checks[["GEO-04"]]$outcome,"pass")
  expect_equal(out$groups[[2]]$status,"not_evaluated")
  expect_length(out$groups[[2]]$rows,0)
  expect_equal(out$status,"completed_with_limitations")
})

test_that("split decimal settings, empty tables and frozen results remain reproducible", {
  repo<-new_test_repo()
  f<-coordinate_fixture(repo,"lat,lon,datum\n")
  out<-run_coordinate_validation(repo,f$v$version_id,f$cfg$config_id)
  expect_equal(out$status,"completed")
  expect_equal(out$groups[[1]]$population_count,0)
  expect_equal(out$groups[[1]]$evaluated_rows,0)
  expect_length(out$groups[[1]]$rows,0)
  second<-run_coordinate_validation(repo,f$v$version_id,f$cfg$config_id)
  expect_identical(out,second)
  c<-full_fixture(repo,write_fixture("lat;lon;datum\n41,9;12,5;EPSG:4326\n"))
  parsers<-c$cfg$parsers;parsers[[1]]$delimiter<-";";parsers[[1]]$decimal_mark<-","
  cfg<-save_configuration(repo,c$v$version_id,parsers=parsers,expected_revision=c$cfg$revision,actor_id="tester")
  r<-prepare_geographic_information(repo,c$v$version_id,cfg$config_id)
  d<-list(table_id=r$preparation$tables[[1]]$table_id,group_id="sampling",columns=c(latitude=0,longitude=1,crs=2),
    crs=list(mode="column",value="",evidence="Per-record datum"),evidence="Confirmed geographic roles")
  saved<-save_geographic_declarations(repo,r,list(d),"tester",TRUE)
  result<-run_coordinate_validation(repo,c$v$version_id,saved$config_id)
  expect_equal(result$groups[[1]]$rows[[1]]$components$latitude$value,41.9)
  expect_equal(result$groups[[1]]$rows[[1]]$original_values$latitude,"41,9")
})
