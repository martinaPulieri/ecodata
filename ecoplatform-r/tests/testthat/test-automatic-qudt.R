test_that("Run checks automatically freezes QUDT and persists grouped exceptions", {
  x<-unit_fixture("value,unit\n1,mm\n2,mm\n3,local_scale_A_984\n4,local_scale_A_984\n5,\n6,cm\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="column",position=1),confirmation=unit_confirm())
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","auto-units",0L,families="structure")
  run<-get_validation_run(x$repo,op$operation_id)
  expect_true("units"%in%unlist(run$request$families))
  expect_equal(run$frozen$unit_catalogue$version,"3.5.4")
  execute_validation_run(x$repo$root,op$operation_id,"unit-worker")
  summary<-get_validation_summary(x$repo,op$operation_id)
  expect_equal(summary$unit_counts$listed,3)
  expect_equal(summary$unit_counts$not_found,2)
  expect_equal(summary$unit_counts$missing,1)
  findings<-query_validation_details(x$repo,op$operation_id,"units")
  expect_equal(findings$total,2)
  unknown<-query_validation_details(x$repo,op$operation_id,"units",status="not_found")$records[[1]]
  expect_equal(unlist(unknown$row_numbers),c(3,4))
  expect_equal(unknown$affected_rows,2)
  expect_equal(unknown$expression,"local_scale_A_984")
  expect_true(verify_input(x$repo,x$f$v$version_id)$ok)
  expect_equal(submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","auto-units",0L,families="structure")$operation_id,op$operation_id)
})

test_that("units-only runs assess literal source despite legacy interpretation", {
  x<-unit_fixture("Score (local_scale_A_984)\n<0.5\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="header",expression="local_scale_A_984"),confirmation=unit_confirm())
  m$vocabulary_review<-check_unit_vocabulary(x$table,m,decisions=list(list(expression="local_scale_A_984",action="select",uri="http://qudt.org/vocab/unit/MilliM")))
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","only-units",0L,families="units")
  execute_validation_run(x$repo$root,op$operation_id,"only-worker")
  s<-get_validation_summary(x$repo,op$operation_id)
  expect_equal(s$unit_counts$not_found,1)
  expect_equal(s$unit_counts$listed,0)
  expect_true("units"%in%unname(results_navigation_choices(s$run)))
  expect_equal(read_validation_tables(x$repo,x$f$v$version_id,cfg$config_id)$tables[[1]]$data[[1]],"<0.5")
})

test_that("incomplete associations and explicit row limits cannot pass", {
  x<-unit_fixture("value,unit\n1,mm\n2,cm\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="unknown"))
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","draft-units",0L,families="units")
  execute_validation_run(x$repo$root,op$operation_id,"draft-worker")
  s<-get_validation_summary(x$repo,op$operation_id)
  expect_equal(s$unit_counts$not_assessed,2)
  expect_equal(s$run$status,"completed_with_limitations")
  expect_equal(query_validation_details(x$repo,op$operation_id,"units",status="not_assessed")$total,1)
  m<-new_unit_source_mapping(x$table,0,list(kind="column",position=1),confirmation=unit_confirm(),mapping_id=m$mapping_id)
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),2,"tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","limited-units",0L,families="units",max_output_rows=1)
  execute_validation_run(x$repo$root,op$operation_id,"limit-worker")
  expect_equal(get_validation_summary(x$repo,op$operation_id)$unit_counts$not_assessed,2)
  expect_length(query_validation_details(x$repo,op$operation_id,"units")$records[[1]]$row_locators,0)
})

test_that("successful units create coverage without findings and Results need no live catalogue", {
  x<-unit_fixture("value,unit\n1,mm\n2,cm\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="column",position=1),confirmation=unit_confirm())
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","all-listed",0L,families="units")
  execute_validation_run(x$repo$root,op$operation_id,"all-worker")
  testthat::with_mocked_bindings({
    s<-get_validation_summary(x$repo,op$operation_id)
    expect_equal(s$run$status,"completed")
    expect_equal(s$unit_counts$listed,2)
    expect_equal(query_validation_details(x$repo,op$operation_id,"units")$total,0)
    expect_match(as.character(unit_results_summary_ui(s)),"No QUDT mismatches found")
    expect_equal(query_validation_details(x$repo,op$operation_id,"checks")$records[[1]]$evaluated_count,2)
  },qudt_catalogue=function()stop("Results must not access the current catalogue"),.package="ecodata")
})

test_that("custom annotations do not hide unmatched expressions and scoped inline values stay original", {
  x<-unit_fixture("type,value\na,<0.5 local_scale_A_984\nb,2 mm\na,3 local_scale_A_984\n")
  m<-new_unit_source_mapping(x$table,1,list(kind="value"),scope=list(type_position=0,type_value="a"),confirmation=unit_confirm())
  m$vocabulary_review<-check_unit_vocabulary(x$table,m,decisions=list(list(expression="local_scale_A_984",action="custom",description="Protocol score")))
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","scoped-custom",0L,families="units")
  execute_validation_run(x$repo$root,op$operation_id,"custom-worker")
  s<-get_validation_summary(x$repo,op$operation_id)
  expect_equal(s$unit_counts$not_found,2)
  expect_equal(s$unit_counts$custom,2)
  finding<-query_validation_details(x$repo,op$operation_id,"units")$records[[1]]
  expect_equal(unlist(finding$row_numbers),c(1,3))
  expect_equal(finding$custom_declaration,"Protocol score")
  expect_equal(finding$examples[[1]]$measurement_values[[1]],"<0.5 local_scale_A_984")
  expect_true(verify_input(x$repo,x$f$v$version_id)$ok)
})

test_that("ambiguous matches stay ambiguous when one candidate is deprecated", {
  x<-unit_fixture("value,unit\n1,x\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="column",position=1),confirmation=unit_confirm())
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","ambiguous-deprecated",0L,families="units")
  frozen<-get_validation_run(x$repo,op$operation_id)$frozen
  catalogue<-list(manifest=frozen$unit_catalogue,
    units=data.frame(uri=c("u:a","u:b"),label=c("Alpha","Beta"),symbol=c("x","x"),deprecated=c(TRUE,FALSE),replacement=c("","")),
    terms=data.frame(uri=c("u:a","u:b"),text=c("x","x"),kind=c("symbol","symbol"),language=c("","")))
  testthat::with_mocked_bindings({
    r<-run_unit_family(x$repo,frozen,list(max_output_rows=100))
    expect_equal(r$mappings[[1]]$findings[[1]]$classification,"ambiguous")
    expect_length(r$mappings[[1]]$findings[[1]]$candidates,2)
  },qudt_catalogue=function()catalogue,.package="ecodata")
})

test_that("cancelled and changed-source assessments cannot expose passing unit results", {
  x<-unit_fixture();m<-new_unit_source_mapping(x$table,1,list(kind="header",expression="mm"),confirmation=unit_confirm())
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","unit-integrity",0L,families="units")
  frozen<-get_validation_run(x$repo,op$operation_id)$frozen
  r<-run_unit_family(x$repo,frozen,list(max_output_rows=100),cancelled=function()TRUE)
  expect_equal(r$status,"cancelled");expect_length(r$mappings,0)
  r<-run_unit_family(x$repo,frozen,list(max_output_rows=100))
  bad<-invalidate_unit_sources(r,x$table$resource_id)
  expect_equal(bad$mappings[[1]]$evaluated_rows,0)
  expect_length(bad$mappings[[1]]$findings,0)
  expect_null(bad$mappings[[1]]$summary)
  frozen$unit_catalogue$catalogue_sha256<-paste(rep("0",64),collapse="")
  expect_error(run_unit_family(x$repo,frozen,list(max_output_rows=100)),"catalogue differs")
})

test_that("inline unit findings identify only the actually affected measurement field", {
  x<-unit_fixture("a,b\n2 local_scale_A_984,3 mm\n")
  m<-new_unit_source_mapping(x$table,c(0,1),list(kind="value"),confirmation=unit_confirm())
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","inline-fields",0L,families="units")
  execute_validation_run(x$repo$root,op$operation_id,"inline-worker")
  r<-query_validation_details(x$repo,op$operation_id,"units")$records[[1]]
  expect_equal(r$measurement,"a")
  expect_equal(unlist(r$value_positions),0)
  expect_equal(unlist(r$examples[[1]]$measurement_values),"2 local_scale_A_984")
})

test_that("stale schemas do not access retired scope or measurement positions", {
  x<-unit_fixture("a,b,type\n1,2,length\n")
  m<-new_unit_source_mapping(x$table,1,list(kind="manual",expression="mm",reference="Protocol"),
    scope=list(type_position=2,type_value="length"),confirmation=unit_confirm())
  cfg<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  parsers<-cfg$parsers;parsers[[1]]$delimiter<-";"
  changed<-save_configuration(x$repo,x$f$v$version_id,parsers=parsers,expected_revision=2,actor_id="tester")
  op<-submit_validation_run(x$repo,x$f$v$version_id,changed$config_id,"tester","stale-schema",0L,families="units")
  execute_validation_run(x$repo$root,op$operation_id,"stale-worker")
  run<-get_validation_run(x$repo,op$operation_id)
  expect_false(any(run$progress$family=="units"&run$progress$status=="failed"))
  s<-get_validation_summary(x$repo,op$operation_id)
  expect_equal(Filter(function(m)m$family=="units",s$mappings)[[1]]$evaluated_rows,0)
  expect_match(as.character(unit_results_summary_ui(s)),"incomplete",ignore.case=TRUE)
})

test_that("unsuccessful or empty unit execution never reports no mismatches", {
  for(state in c("queued","running","failed","cancelled","not_applicable")){
    s<-list(unit_counts=empty_unit_counts(),mappings=list(),
      run=list(progress=data.frame(family="units",status=state),frozen=list(unit_catalogue=list(version="test"))))
    expect_false(grepl("No QUDT mismatches found",as.character(unit_results_summary_ui(s)),fixed=TRUE))
  }
})
