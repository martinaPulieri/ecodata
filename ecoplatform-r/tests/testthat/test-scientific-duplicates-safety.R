scientific_fixture <- function(repo,text='id,taxon,date,place,replicate,value\n1,Q,2020,A,1,5\n2,Q,2020,A,1,5\n3,Q,2020,A,1,7\n4,Q,2020,,1,5\n') {
  f<-full_fixture(repo,write_fixture(text));request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  declaration<-list(table_id=request$preparation$tables[[1]]$table_id,profile="abundance",assess_conflicts=TRUE,
    columns=list(taxon=1L,date=2L,location=3L,context=4L,values=5L),location_precision="country")
  cfg<-save_scientific_duplicate_declarations(repo,request,list(declaration),"tester",TRUE)
  list(v=f$v,cfg=cfg)
}

test_that("scientific budgets retain whole groups, not partial conflict evidence", {
  repo<-new_test_repo();f<-scientific_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","scientific-budget",0L,
    families="scientific_duplicates",max_output_rows=3L)
  execute_validation_run(repo$root,op$operation_id,"scientific-budget-worker")
  s<-get_validation_summary(repo,op$operation_id)$scientific_duplicate_counts
  expect_equal(s$affected_rows,3L);expect_equal(s$matching_groups,1L);expect_equal(s$conflicting_groups,1L)
  expect_equal(s$saved_findings,2L);expect_equal(s$omitted_findings,1L)
  expect_equal(s$saved_members,3L);expect_equal(s$omitted_members,3L)
  expect_equal(query_validation_details(repo,op$operation_id,"scientific_duplicates",status="conflicting")$total,0L)
  g<-query_validation_details(repo,op$operation_id,"scientific_duplicates",status="matching")$records[[1]]
  expect_match(g$reason,"Country-only",fixed=TRUE)
  expect_equal(get_validation_run(repo,op$operation_id)$status,"completed_with_limitations")
})

test_that("scientific cancellation and source races discard affected evidence", {
  repo<-new_test_repo();f<-scientific_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","scientific-cancel",0L,families="scientific_duplicates")
  scan<-find_scientific_duplicates
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op$operation_id,"scientific-cancel-worker")},
    find_scientific_duplicates=function(data,profile,columns,missing_markers,cancelled,assess_conflicts){
      cancel_validation_run(repo,op$operation_id,"tester");scan(data,profile,columns,missing_markers,cancelled,assess_conflicts)
    },.package="ecodata")
  expect_equal(get_validation_run(repo,op$operation_id)$status,"cancelled")
  expect_equal(query_validation_details(repo,op$operation_id,"scientific_duplicates")$total,0L)
  op2<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","scientific-race",0L,families="scientific_duplicates")
  persist<-persist_validation_result
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op2$operation_id,"scientific-race-worker")},
    persist_validation_result=function(repo,operation_id,token,result){
      writeBin(charToRaw("changed"),get_input(repo,f$v$version_id)$resources$owned_path)
      persist(repo,operation_id,token,result)
    },.package="ecodata")
  expect_equal(query_validation_details(repo,op2$operation_id,"scientific_duplicates")$total,0L)
  expect_equal(get_validation_summary(repo,op2$operation_id)$scientific_duplicate_counts$affected_rows,0L)
  expect_equal(get_validation_run(repo,op2$operation_id)$status,"completed_with_limitations")
})

test_that("queued scientific runs retain their confirmation after configuration changes", {
  repo<-new_test_repo();f<-scientific_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","scientific-frozen",0L,families="scientific_duplicates")
  parsers<-f$cfg$parsers;parsers[[1]]$decimal_mark<-","
  changed<-save_configuration(repo,f$v$version_id,parsers=parsers,metadata=f$cfg$metadata,schema=f$cfg$schema,
    actor_id="tester",expected_revision=f$cfg$revision)
  execute_validation_run(repo$root,op$operation_id,"scientific-frozen-worker")
  expect_equal(get_validation_summary(repo,op$operation_id)$scientific_duplicate_counts$matching_groups,1L)
  op2<-submit_validation_run(repo,f$v$version_id,changed$config_id,"tester","scientific-stale",0L,families="scientific_duplicates")
  execute_validation_run(repo$root,op2$operation_id,"scientific-stale-worker")
  expect_equal(get_validation_summary(repo,op2$operation_id)$scientific_duplicate_counts$assessed_rows,0L)
  expect_equal(get_validation_run(repo,op2$operation_id)$status,"completed_with_limitations")
})

test_that("scientific comparisons do not cross tables and preserve duplicate header positions", {
  repo<-new_test_repo()
  v<-register_input(c(write_fixture('same,same,same,same\nQ,2020,A,5\n'),
    write_fixture('same,same,same,same\nQ,2020,A,5\n')),list(),repo,original_names=c("one.csv","two.csv"))
  cfg<-make_config(repo,v$version_id);request<-prepare_date_information(repo,v$version_id,cfg$config_id)
  declarations<-lapply(request$preparation$tables,function(t)list(table_id=t$table_id,profile="abundance",
    columns=list(taxon=0L,date=1L,location=2L,values=3L)))
  cfg<-save_scientific_duplicate_declarations(repo,request,declarations,"tester",TRUE)
  op<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","scientific-tables",0L,families="scientific_duplicates")
  execute_validation_run(repo$root,op$operation_id,"scientific-tables-worker")
  s<-get_validation_summary(repo,op$operation_id)$scientific_duplicate_counts
  expect_equal(s$assessed_rows,2L);expect_equal(s$matching_groups,0L)
  expect_true(verify_input(repo,v$version_id)$ok)
})

test_that("partial scientific reads disclose unknown population and retain exact coverage", {
  repo<-new_test_repo();f<-scientific_fixture(repo)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","scientific-partial",0L,families="scientific_duplicates")
  frozen<-get_validation_run(repo,op$operation_id)$frozen
  prep<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id,max_rows=2L)
  testthat::with_mocked_bindings({
    m<-run_scientific_duplicate_family(repo,frozen,list(max_output_rows=10L),function()FALSE)$mappings[[1]]
    expect_equal(m$summary$matching_rows,2L);expect_null(m$population_count)
    expect_equal(m$status,"completed_with_limitations");expect_equal(m$checks[[1]]$coverage,"unknown")
  },read_validation_tables=function(...)prep,.package="ecodata")
  frozen$scientific_duplicate_rules$snapshot$scope<-"changed"
  expect_error(run_scientific_duplicate_family(repo,frozen,list(max_output_rows=10L),function()FALSE),"integrity")
})

test_that("historical metadata cannot resurrect a retired scientific confirmation", {
  repo<-new_test_repo();f<-scientific_fixture(repo)
  parsers<-f$cfg$parsers;parsers[[1]]$decimal_mark<-","
  changed<-save_configuration(repo,f$v$version_id,parsers=parsers,metadata=f$cfg$metadata,schema=f$cfg$schema,
    expected_revision=f$cfg$revision,actor_id="tester")
  reverted<-save_configuration(repo,f$v$version_id,parsers=f$cfg$parsers,metadata=changed$metadata,schema=f$cfg$schema,
    expected_revision=changed$revision,actor_id="tester")
  replay<-save_configuration(repo,f$v$version_id,parsers=f$cfg$parsers,metadata=f$cfg$metadata,schema=f$cfg$schema,
    expected_revision=reverted$revision,actor_id="tester")
  expect_equal(scientific_duplicate_comparisons(replay)[[1]]$status,"stale")
  request<-prepare_date_information(repo,f$v$version_id,replay$config_id)
  fresh<-save_scientific_duplicate_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    profile="abundance",columns=list(taxon=1L,date=2L,location=3L,context=4L,values=5L))),"tester",TRUE)
  expect_equal(scientific_duplicate_comparisons(fresh)[[1]]$status,"confirmed")
  replay2<-save_configuration(repo,f$v$version_id,parsers=f$cfg$parsers,metadata=f$cfg$metadata,schema=f$cfg$schema,
    expected_revision=fresh$revision,actor_id="tester")
  expect_equal(scientific_duplicate_comparisons(replay2)[[1]]$status,"stale")
})
