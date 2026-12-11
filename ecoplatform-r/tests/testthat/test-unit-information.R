test_that("unit mappings keep positional fields and separate review from resolution",{
  x<-unit_fixture("value,value\n0,1\n")
  m<-new_unit_source_mapping(x$table,c(0,1),list(kind="unknown"),confirmation=unit_confirm())
  expect_equal(m$value_columns[[2]]$position,1)
  expect_equal(m$value_columns[[1]]$original_header,"value")
  expect_equal(m$confirmation$state,"confirmed")
  r<-resolve_unit_sources(x$table,list(m))
  expect_equal(r$records$status,c("unknown","unknown"))
  expect_equal(r$coverage$evaluated,2)
  expect_error(new_unit_source_mapping(x$table,2,list(kind="unknown")),"outside")
  dimensionless<-new_unit_source_mapping(x$table,0,list(kind="dimensionless"),confirmation=unit_confirm())
  expect_equal(resolve_unit_sources(x$table,list(dimensionless))$records$status,"dimensionless")
})

test_that("unit proposals preserve spelling and never confirm measurement roles",{
  x<-unit_fixture();s<-suggest_unit_sources(x$table)
  expect_equal(s$headers[[1]]$expression,"°C")
  expect_equal(s$headers[[2]]$expression,"mm")
  expect_equal(s$unit_columns,3)
  expect_false(s$confirmed)
  expect_equal(unit_inline_parts("<0.5 mg/L")$value_expression,"<0.5")
  expect_equal(unit_inline_parts("<0.5 mg/L")$unit_expression,"mg/L")
  expect_equal(unit_inline_parts("<0.5 mg/L")$qualifier,"<")
  expect_equal(unit_inline_parts("12")$status,"missing")
  expect_equal(unit_inline_parts("12 mg/L or g/L")$status,"ambiguous")
})

test_that("unit columns and inline expressions resolve every row without conversion",{
  x<-unit_fixture()
  m<-new_unit_source_mapping(x$table,2,list(kind="column",position=3),confirmation=unit_confirm())
  r<-resolve_unit_sources(x$table,list(m))
  expect_equal(r$records$original_value,c("<0.5 mg/L","0.8 mg/L"))
  expect_equal(r$records$status,c("available","missing"))
  expect_equal(r$records$unit_expression,c("mg/L",""))
  expect_equal(r$records$record_id,x$table$record_ids)
  trace<-x$table;trace$data[[3]]<-c("trace","not measured")
  mi<-new_unit_source_mapping(trace,2,list(kind="value"),confirmation=unit_confirm())
  expect_equal(resolve_unit_sources(trace,list(mi))$records$status,c("ambiguous","ambiguous"))
  m2<-new_unit_source_mapping(x$table,2,list(kind="value"),confirmation=unit_confirm())
  rr<-resolve_unit_sources(x$table,list(m2),row_selection=2)
  expect_equal(rr$records$unit_expression,"mg/L")
  expect_equal(rr$coverage$evaluated,1)
  expect_false(rr$coverage$complete)
})

test_that("scopes and overlapping declarations keep each row-field once",{
  x<-unit_fixture()
  a<-new_unit_source_mapping(x$table,0,list(kind="header",expression="°C"),confirmation=unit_confirm())
  b<-new_unit_source_mapping(x$table,0,list(kind="manual",expression="K",reference="Protocol §3"),
    scope=list(type_position=4,type_value="oxygen",rows=c(2,2)),confirmation=unit_confirm())
  r<-resolve_unit_sources(x$table,list(a,b))
  expect_equal(r$records$status,c("available","conflicting"))
  expect_equal(nrow(r$records),2)
  expect_length(r$evidence[[2]],2)
  expect_equal(r$records$unit_expression[[2]],"°C | K")
  expect_equal(r$coverage$evaluated,2)
})

test_that("metadata and dictionary links are positional and ambiguous codes never multiply rows",{
  x<-unit_fixture()
  dict<-x$table;dict$table_id<-paste0(x$table$resource_id,":dictionary")
  dict$schema<-new_validation_table(dict$version_id,dict$resource_id,c("code","unit"),"dictionary")
  dict$data<-data.frame(code=c("U1","U2","U2"),unit=c("mg/L","g/L","mg/L"))
  dict$record_ids<-c("dict:1","dict:2","dict:3");dict$loaded_rows<-3L
  dict$population_count<-3L
  m<-new_unit_source_mapping(x$table,2,list(kind="lookup",position=5,table_id=dict$table_id,key_position=0,unit_position=1),confirmation=unit_confirm())
  r<-resolve_unit_sources(x$table,list(m),list(dict))
  expect_equal(r$records$status,c("available","ambiguous"))
  expect_equal(nrow(r$records),2)
  expect_equal(r$evidence[[1]][[1]]$original_code,"U1")
  mm<-new_unit_source_mapping(x$table,0,list(kind="metadata",expression="K",reference="README section 2: temperature in K"),confirmation=unit_confirm())
  expect_equal(resolve_unit_sources(x$table,list(mm))$records$unit_expression,c("K","K"))
  bad<-m;bad$table$resource_id<-"foreign"
  expect_error(resolve_unit_sources(x$table,list(bad),list(dict)),"context")
})

test_that("saving unit information is immutable, preserves other settings and does not run checks",{
  x<-unit_fixture();repo<-x$repo
  m<-new_unit_source_mapping(x$table,1,list(kind="header",expression="mm"),confirmation=unit_confirm())
  saved<-save_unit_information(repo,x$f$v$version_id,list(m),1,"tester")
  expect_length(unit_source_mappings(saved),1)
  expect_equal(saved$revision,2)
  expect_null(get_configuration(repo,x$f$cfg$config_id)$metadata$unit_information)
  expect_equal(nrow(list_validation_runs(repo)),0)
  expect_true(verify_input(repo,x$f$v$version_id)$ok)
  expect_error(save_unit_information(repo,x$f$v$version_id,list(m),1,"tester"),"stale")
  parsers<-saved$parsers;parsers[[1]]$decimal_mark<-","
  changed<-save_configuration(repo,x$f$v$version_id,parsers=parsers,expected_revision=2,actor_id="tester")
  expect_equal(unit_source_mappings(changed)[[1]]$confirmation$state,"stale")
  reverted<-save_configuration(repo,x$f$v$version_id,parsers=saved$parsers,expected_revision=3,actor_id="tester")
  expect_equal(unit_source_mappings(reverted)[[1]]$confirmation$state,"stale")
  close_repository(repo)
  reopened<-open_repository(repo$root);on.exit(close_repository(reopened),add=TRUE)
  expect_equal(unit_source_mappings(get_configuration(reopened,saved$config_id))[[1]]$source$expression,"mm")
})

test_that("incomplete source drafts can be saved but cannot claim confirmation",{
  x<-unit_fixture()
  m<-new_unit_source_mapping(x$table,0,list(kind="metadata",expression="",reference=""))
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  expect_equal(unit_source_mappings(saved)[[1]]$confirmation$state,"suggested")
  expect_equal(resolve_unit_sources(x$table,list(m))$records$status,c("not_evaluated","not_evaluated"))
  expect_error(new_unit_source_mapping(x$table,0,list(kind="metadata",expression="",reference=""),confirmation=unit_confirm()),"expression|evidence")
  for(kind in c("column","lookup")){
    draft<-new_unit_source_mapping(x$table,0,list(kind=kind))
    expect_equal(resolve_unit_sources(x$table,list(draft))$records$status,c("not_evaluated","not_evaluated"))
  }
})

test_that("saved associations can be revised without losing source provenance",{
  x<-unit_fixture();m<-new_unit_source_mapping(x$table,1,list(kind="header",expression="mm"),confirmation=unit_confirm())
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  again<-save_unit_information(x$repo,x$f$v$version_id,unit_source_mappings(saved),2,"tester")
  expect_equal(again$revision,3)
  expect_equal(unit_source_mappings(again)[[1]]$source_sha256,x$preparation$resources[[1]]$sha256)
  expect_equal(unit_inline_parts("2020-03-15")$status,"ambiguous")
})

test_that("descriptor unit defaults remain traceable metadata suggestions",{
  repo<-new_test_repo()
  descriptor<-paste0('<archive xmlns="http://rs.tdwg.org/dwc/text/"><core rowType="http://rs.tdwg.org/dwc/terms/MeasurementOrFact" fieldsTerminatedBy="," ignoreHeaderLines="1">',
    '<files><location>core.csv</location></files><id index="0"/>',
    '<field index="1" term="http://rs.tdwg.org/dwc/terms/measurementValue"/>',
    '<field term="http://rs.tdwg.org/dwc/terms/measurementUnit" default="mg/L"/></core></archive>')
  f<-full_fixture(repo,full_archive(core="id,value\n001,7.2\n",descriptor=descriptor,include_extension=FALSE))
  t<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)$tables[[1]]
  hints<-suggest_unit_sources(t)
  expect_equal(hints$metadata[[1]]$expression,"mg/L")
  expect_match(hints$metadata[[1]]$reference,"meta.xml",fixed=TRUE)
  expect_false(hints$confirmed)
})

test_that("old confirmed payloads cannot revive a retired unit decision",{
  x<-unit_fixture();m<-new_unit_source_mapping(x$table,1,list(kind="header",expression="mm"),confirmation=unit_confirm())
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  parsers<-saved$parsers;parsers[[1]]$decimal_mark<-","
  changed<-save_configuration(x$repo,x$f$v$version_id,parsers=parsers,expected_revision=2,actor_id="tester")
  reverted<-save_configuration(x$repo,x$f$v$version_id,parsers=saved$parsers,expected_revision=3,actor_id="tester")
  expect_error(save_unit_information(x$repo,x$f$v$version_id,unit_source_mappings(saved),reverted$revision,"tester"),"review|stale")
})

test_that("confirmed metadata locators must exist, while incomplete drafts remain savable",{
  x<-unit_fixture()
  m<-new_unit_source_mapping(x$table,0,list(kind="metadata",table_id=x$table$table_id,unit_position=3,row=900,reference="Row 900"),confirmation=unit_confirm())
  expect_error(save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester"),"row|locator")
  m$confirmation$state<-"suggested"
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  expect_equal(unit_source_mappings(saved)[[1]]$confirmation$state,"suggested")
})

test_that("registered metadata excerpts retain immutable resource identity and exact locator",{
  x<-unit_fixture()
  source<-list(kind="metadata",expression="mg/L",reference="Source protocol excerpt",resource_id=x$table$resource_id,
    locator="Protocol section 3",excerpt="Oxygen is reported in mg/L.")
  m<-new_unit_source_mapping(x$table,2,source,confirmation=unit_confirm())
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  stored<-unit_source_mappings(saved)[[1]]$source
  expect_equal(stored$resource_sha256,x$preparation$resources[[1]]$sha256)
  expect_equal(stored$locator,"Protocol section 3")
  expect_equal(stored$excerpt,"Oxygen is reported in mg/L.")
})
