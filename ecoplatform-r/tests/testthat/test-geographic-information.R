geo_declaration <- function(t, group_id="sampling") list(table_id=t$table_id,
  group_id=group_id,columns=c(latitude=0,longitude=1,country_code=2),
  crs=list(mode="table",value="EPSG:4326",evidence="Source documentation"),
  evidence="Sampling coordinates confirmed")

test_that("geographic suggestions never confirm roles or infer a CRS", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("latitude,longitude,countryCode\n41.9,12.5,IT\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  expect_length(r$geographic_fields,1)
  hints<-r$geographic_fields[[1]]
  expect_equal(hints$suggestions$latitude,0)
  expect_equal(hints$suggestions$longitude,1)
  expect_null(hints$crs)
  expect_length(hints$groups,0)
  expect_equal(nrow(list_configurations(repo,f$v$version_id)),1)
})

test_that("explicit geographic confirmation is append-only and never runs validation", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("lat,lon,countryCode\n0,0,NA\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  t<-r$preparation$tables[[1]];d<-geo_declaration(t)
  expect_error(save_geographic_declarations(repo,r,list(d),"tester"),"confirmation")
  saved<-save_geographic_declarations(repo,r,list(d),"tester",confirmed=TRUE)
  g<-saved$metadata$geographic_confirmation$groups[[1]]
  expect_equal(g$table$headers[[3]],"countryCode")
  expect_equal(g$columns$longitude$position,1)
  expect_equal(g$status,"confirmed")
  expect_equal(g$crs$value,"EPSG:4326")
  expect_equal(g$actor_id,"tester")
  expect_equal(g$base_config_id,f$cfg$config_id)
  expect_match(g$source_sha256,"^[a-f0-9]{64}$")
  expect_null(get_configuration(repo,f$cfg$config_id)$metadata$geographic_confirmation)
  expect_equal(nrow(list_validation_runs(repo)),0)
  expect_true(verify_input(repo,f$v$version_id)$ok)
  expect_error(save_geographic_declarations(repo,r,list(d),"tester",TRUE),"stale")
  close_repository(repo)
  reopened<-open_repository(repo$root);on.exit(close_repository(reopened),add=TRUE)
  expect_equal(get_configuration(reopened,saved$config_id)$metadata$geographic_confirmation$groups[[1]]$group_id,"sampling")
})

test_that("geographic form confirms fields without starting a scientific run", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("latitude,longitude,countryCode\n41.9,12.5,IT\n"))
  immediate<-function(repo,context){
    result<-prepare_date_information(repo,context$version_id,context$config$config_id,context$workspace_revision)
    list(is_alive=function()FALSE,get_result=function()result,kill=function()NULL)
  }
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo),{
      session$setInputs(actor="tester",version=f$v$version_id,resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token,inspect=1)
      session$setInputs(validation_families="geography");session$setInputs(date_next=list(token=current_context()$token))
      date_information$poll();session$flushReact()
      expect_match(output$geographic_information_panel$html,"Geographic field confirmation")
      tid<-date_information$local$request$preparation$tables[[1]]$table_id
      session$setInputs(geo_table=tid)
      prefix<-geography_information$prefix(tid)
      args<-stats::setNames(list(1,"sampling","0","1","2","unknown","","Not recorded",
        "Sampling coordinates",TRUE),paste0(prefix,c("count","1_label","1_latitude","1_longitude",
        "1_country_code","1_crs_mode","1_crs_value","1_crs_evidence","1_evidence","confirmed")))
      do.call(session$setInputs,args)
      do.call(session$setInputs,stats::setNames(list(2),paste0(prefix,"count")))
      expect_match(output$geographic_group_fields$html,'value="sampling"',fixed=TRUE)
      do.call(session$setInputs,stats::setNames(list(1),paste0(prefix,"count")))
      session$setInputs(geo_save=list(token=current_context()$token,table_id=tid))
      latest<-utils::tail(list_configurations(repo,f$v$version_id)$config_id,1)
      g<-geographic_groups(get_configuration(repo,latest))
      expect_length(g,1)
      expect_equal(g[[1]]$crs$mode,"unknown")
      expect_equal(nrow(list_validation_runs(repo)),0)
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),2)
      session$setInputs(geo_save=list(token="stale",table_id=tid))
      expect_equal(nrow(list_configurations(repo,f$v$version_id)),2)
    })
  },start_date_information_worker=immediate,.package="ecodata")
})

test_that("groups, optional roles, unknown CRS and row CRS preserve explicit scope", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("lat,lon,code,datum,habitat,uncertainty\n41,12,IT,WGS84,marine,100\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id);t<-r$preparation$tables[[1]]
  d<-geo_declaration(t);d$crs<-list(mode="unknown",value="",evidence="Not supplied")
  other<-geo_declaration(t,"analysis");other$columns<-c(latitude=0,longitude=1,crs=3,environment=4,uncertainty=5)
  other$crs<-list(mode="column",value="",evidence="Per-record datum; no table override")
  other$environment_values<-list(marine="marine",terrestrial="land")
  saved<-save_geographic_declarations(repo,r,list(d,other),"tester",TRUE)
  expect_length(saved$metadata$geographic_confirmation$groups,2)
  expect_equal(saved$metadata$geographic_confirmation$groups[[1]]$crs$mode,"unknown")
  expect_equal(saved$metadata$geographic_confirmation$groups[[2]]$columns$crs$position,3)
  r2<-prepare_geographic_information(repo,f$v$version_id,saved$config_id)
  cleared<-save_geographic_declarations(repo,r2,list(),"tester",TRUE,replace_table_ids=t$table_id)
  expect_length(cleared$metadata$geographic_confirmation$groups,0)
})

test_that("malformed and forged geographic declarations cannot create a revision", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("lat,lon,code\n41,12,IT\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id);t<-r$preparation$tables[[1]];d<-geo_declaration(t)
  bad<-d;bad$columns<-c(latitude=0,longitude=0)
  expect_error(save_geographic_declarations(repo,r,list(bad),"tester",TRUE),"distinct")
  bad<-d;bad$columns<-c(latitude=99,longitude=1)
  expect_error(save_geographic_declarations(repo,r,list(bad),"tester",TRUE),"outside")
  bad<-d;bad$table_id<-"foreign:table"
  expect_error(save_geographic_declarations(repo,r,list(bad),"tester",TRUE),"readable")
  bad<-d;bad$crs$evidence<-""
  expect_error(save_geographic_declarations(repo,r,list(bad),"tester",TRUE),"evidence")
  expect_error(save_geographic_declarations(repo,r,list(d,d),"tester",TRUE),"Duplicate")
  forged<-r;forged$preparation$tables[[1]]$schema$headers[[1]]<-"forged"
  expect_error(save_geographic_declarations(repo,forged,list(d),"tester",TRUE),"changed")
  expect_equal(nrow(list_configurations(repo,f$v$version_id)),1)
})

test_that("parser changes invalidate saved geography without automatic revival", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("lat,lon,code\n41,12,IT\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  saved<-save_geographic_declarations(repo,r,list(geo_declaration(r$preparation$tables[[1]])),"tester",TRUE)
  parsers<-saved$parsers;parsers[[1]]$decimal_mark<-","
  changed<-save_configuration(repo,f$v$version_id,parsers=parsers,metadata=saved$metadata,
    expected_revision=saved$revision,actor_id="tester")
  expect_equal(changed$metadata$geographic_confirmation$groups[[1]]$status,"stale")
  reverted<-save_configuration(repo,f$v$version_id,parsers=saved$parsers,metadata=changed$metadata,
    expected_revision=changed$revision,actor_id="tester")
  expect_equal(reverted$metadata$geographic_confirmation$groups[[1]]$status,"stale")
  expect_equal(get_configuration(repo,saved$config_id)$metadata$geographic_confirmation$groups[[1]]$status,"confirmed")
})

test_that("duplicate headers are positional and descriptor evidence does not confirm CRS", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("value,value,countryCode\n41,12,IT\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  saved<-save_geographic_declarations(repo,r,list(geo_declaration(r$preparation$tables[[1]])),"tester",TRUE)
  expect_equal(geographic_groups(saved)[[1]]$columns$latitude$original_header,"value")
  expect_equal(geographic_groups(saved)[[1]]$columns$longitude$position,1)
  descriptor<-paste0('<archive xmlns="http://rs.tdwg.org/dwc/text/"><core rowType="http://rs.tdwg.org/dwc/terms/Occurrence" fieldsTerminatedBy="," ignoreHeaderLines="1">',
    '<files><location>core.csv</location></files><id index="0"/>',
    '<field index="1" term="http://rs.tdwg.org/dwc/terms/decimalLatitude"/>',
    '<field index="2" term="http://rs.tdwg.org/dwc/terms/decimalLongitude"/>',
    '</core></archive>')
  a<-full_fixture(repo,full_archive(core="id,x,y\n001,41,12\n",descriptor=descriptor))
  request<-prepare_geographic_information(repo,a$v$version_id,a$cfg$config_id)
  hint<-request$geographic_fields[[1]]
  expect_equal(hint$suggestions$latitude,1)
  expect_equal(hint$suggestion_sources$longitude,"descriptor")
  expect_null(hint$crs)
  expect_length(hint$groups,0)
  secure<-gsub("http://rs.tdwg.org/dwc/terms/","https://rs.tdwg.org/dwc/terms/",descriptor,fixed=TRUE)
  b<-full_fixture(repo,full_archive(core="id,x,y\n001,41,12\n",descriptor=secure))
  secure_request<-prepare_geographic_information(repo,b$v$version_id,b$cfg$config_id)
  expect_equal(secure_request$geographic_fields[[1]]$suggestions$latitude,1)
  expect_equal(secure_request$geographic_fields[[1]]$suggestion_sources$longitude,"descriptor")
})

test_that("geography and date declarations coexist across unrelated configuration edits", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("lat,lon,code,date\n41,12,IT,2020-03-15\n"))
  request<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  saved<-save_geographic_declarations(repo,request,list(geo_declaration(request$preparation$tables[[1]])),"tester",TRUE)
  drequest<-prepare_date_information(repo,f$v$version_id,saved$config_id)
  dated<-save_date_declarations(repo,drequest,list(list(table_id=drequest$preparation$tables[[1]]$table_id,
    columns=c(value=3),pattern_id="ymd-dash")),"tester")
  expect_length(geographic_groups(dated),1)
  expect_equal(geographic_groups(dated)[[1]]$status,"confirmed")
  request<-prepare_geographic_information(repo,f$v$version_id,dated$config_id)
  again<-save_geographic_declarations(repo,request,list(geo_declaration(request$preparation$tables[[1]])),"tester",TRUE)
  expect_length(again$validation_spec$date_mappings,1)
  edited<-save_configuration(repo,f$v$version_id,parsers=again$parsers,
    expected_revision=again$revision,actor_id="tester")
  expect_length(geographic_groups(edited),1)
  expect_equal(geographic_groups(edited)[[1]]$status,"confirmed")
})

test_that("source and lifecycle boundaries reject stale or foreign geographic saves", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("lat,lon,code\n41,12,IT\n"))
  other<-full_fixture(repo,write_fixture("lat,lon,code\n51,0,GB\n"))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  foreign<-prepare_geographic_information(repo,other$v$version_id,other$cfg$config_id)
  expect_error(save_geographic_declarations(repo,r,list(geo_declaration(foreign$preparation$tables[[1]])),"tester",TRUE),"readable")
  set_workspace_state(repo,f$v$version_id,"removed",0,"geo-remove","tester")
  set_workspace_state(repo,f$v$version_id,"active",1,"geo-restore","tester")
  expect_error(save_geographic_declarations(repo,r,list(geo_declaration(r$preparation$tables[[1]])),"tester",TRUE),"stale workspace")
  expect_equal(nrow(list_configurations(repo,f$v$version_id)),1)
  expect_equal(nrow(list_configurations(repo,other$v$version_id)),1)
})
