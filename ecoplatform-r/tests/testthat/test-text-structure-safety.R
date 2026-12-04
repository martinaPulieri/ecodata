test_that("structural checks coexist with date/linkage checks inside declared archives", {
  repo <- new_test_repo(); f <- full_fixture(repo, full_archive(
    core='id,occurrenceID,Date observed\n001,"obs  a",2020\n', extension='coreid,value\n001," 1 "\n'))
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","structure-mixed",0L,
    families=c("structure","dates","linkage"))
  execute_validation_run(repo$root,op$operation_id,"mixed-worker")
  summary <- get_validation_summary(repo,op$operation_id)
  expect_equal(summary$structure_counts$detected_findings,2L)
  expect_equal(summary$date_counts$recognised,1L)
  expect_equal(summary$linkage_counts$linked,1L)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("unreadable siblings never masquerade as clean structural data", {
  repo <- new_test_repo()
  v <- register_input(c(write_fixture('a\n" x "\n'),write_fixture('a,b\n1,2,3\n')),list(),repo,
    original_names=c("good.csv","bad.csv"))
  cfg <- make_config(repo,v$version_id)
  op <- submit_validation_run(repo,v$version_id,cfg$config_id,"tester","structure-siblings",0L,families="structure")
  execute_validation_run(repo$root,op$operation_id,"siblings-worker")
  result <- get_validation_result(repo,op$operation_id)$families$structure
  expect_equal(result$status,"completed_with_limitations")
  expect_true(any(vapply(result$mappings,function(m)m$status=="not_evaluated",logical(1))))
  expect_equal(query_validation_details(repo,op$operation_id,"structure")$total,1L)
})

test_that("headerless tables do not scan generated column names and limits stay explicit", {
  repo <- new_test_repo(); f <- full_fixture(repo,write_fixture('h\n" a "\n" b "\n'))
  run <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","structure-prep",0L,families="structure")
  frozen <- get_validation_run(repo,run$operation_id)$frozen
  prep <- read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
  prep$tables[[1]]$header_present <- FALSE
  prep$tables[[1]]$status <- "limited";prep$tables[[1]]$population_count <- NULL
  prep$tables[[1]]$data <- prep$tables[[1]]$data[1,,drop=FALSE]
  testthat::with_mocked_bindings({
    result <- run_structure_family(repo,frozen,list(max_output_rows=10L),function()FALSE)
    m <- result$mappings[[1]]
    expect_equal(m$summary$evaluated_headers,0L)
    expect_equal(m$summary$evaluated_cells,1L)
    expect_null(m$population_count)
    expect_equal(m$status,"completed_with_limitations")
  },read_validation_tables=function(...)prep,.package="ecodata")
  frozen$structure_rules$snapshot$rules[["STR-01"]]$severity <- "error"
  expect_error(run_structure_family(repo,frozen,list(max_output_rows=10L),function()FALSE),"integrity")
})

test_that("cancellation discards structural findings and source races invalidate their counts", {
  repo <- new_test_repo(); f <- full_fixture(repo,write_fixture('h\n" a "\n'))
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","structure-cancel",0L,families="structure")
  scan <- scan_text_structure
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op$operation_id,"cancel-worker")},
    scan_text_structure=function(values,rules,cancelled){cancel_validation_run(repo,op$operation_id,"tester");scan(values,rules,cancelled)},.package="ecodata")
  expect_equal(get_validation_run(repo,op$operation_id)$status,"cancelled")
  expect_equal(query_validation_details(repo,op$operation_id,"structure")$total,0L)
  op2 <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","structure-source-race",0L,families="structure")
  persist <- persist_validation_result
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op2$operation_id,"race-worker")},
    persist_validation_result=function(repo,operation_id,token,result){
      writeBin(charToRaw("changed"),get_input(repo,f$v$version_id)$resources$owned_path)
      persist(repo,operation_id,token,result)
    },.package="ecodata")
  expect_equal(query_validation_details(repo,op2$operation_id,"structure")$total,0L)
  expect_equal(get_validation_summary(repo,op2$operation_id)$structure_counts$detected_findings,0L)
  expect_equal(get_validation_run(repo,op2$operation_id)$status,"completed_with_limitations")
})

test_that("structural targets cannot invent row zero or mismatched header values", {
  table <- new_validation_table("version","resource",c(" a "," a "))
  hit <- scan_text_structure(" a ")[[1]]
  snapshot <- freeze_structure_rules()
  expect_error(bind_structure_finding(hit,table,0L,0L,snapshot),"start at one")
  expect_error(bind_structure_finding(hit,table,2L,NULL,snapshot),"outside")
  bad <- hit;bad$original_value <- "changed"
  expect_error(bind_structure_finding(bad,table,0L,NULL,snapshot),"header value")
  a <- bind_structure_finding(hit,table,0L,NULL,snapshot)
  b <- bind_structure_finding(hit,table,1L,NULL,snapshot)
  expect_false(identical(a$target$locator,b$target$locator))
})
