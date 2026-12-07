test_that("partial reads disclose unknown coverage and parser approval blocks comparisons", {
  repo <- new_test_repo();f <- full_fixture(repo,write_fixture('v\na\na\na\n'))
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","partial-exact",0L,families="duplicates")
  frozen <- get_validation_run(repo,op$operation_id)$frozen
  prep <- read_validation_tables(repo,f$v$version_id,f$cfg$config_id,max_rows=2L)
  testthat::with_mocked_bindings({
    result <- run_duplicate_family(repo,frozen,list(max_output_rows=10L),function()FALSE)
    m <- result$mappings[[1]]
    expect_equal(m$summary$affected_rows,2L)
    expect_equal(m$status,"completed_with_limitations")
    expect_null(m$population_count)
    expect_equal(m$checks[[1]]$coverage,"unknown")
    prep$tables[[1]]$settings_pending <- TRUE
    pending <- run_duplicate_family(repo,frozen,list(max_output_rows=10L),function()FALSE)$mappings[[1]]
    expect_equal(pending$status,"not_evaluated")
    expect_equal(pending$summary$evaluated_rows,0L)
    expect_length(pending$findings,0L)
  },read_validation_tables=function(...)prep,.package="ecodata")
  frozen$duplicate_rules$snapshot$comparison <- "changed"
  expect_error(run_duplicate_family(repo,frozen,list(max_output_rows=10L),function()FALSE),"integrity")
})

test_that("cancellation saves no partial duplicate groups and source races discard evidence", {
  repo <- new_test_repo(); f <- full_fixture(repo,write_fixture('v\na\na\n'))
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","cancel-exact",0L,families="duplicates")
  scan <- find_exact_repeated_rows
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op$operation_id,"cancel-exact-worker")},
    find_exact_repeated_rows=function(data,cancelled){cancel_validation_run(repo,op$operation_id,"tester");scan(data,cancelled)},.package="ecodata")
  expect_equal(get_validation_run(repo,op$operation_id)$status,"cancelled")
  expect_equal(query_validation_details(repo,op$operation_id,"duplicates")$total,0L)
  op2 <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","race-exact",0L,families="duplicates")
  persist <- persist_validation_result
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op2$operation_id,"race-exact-worker")},
    persist_validation_result=function(repo,operation_id,token,result){
      writeBin(charToRaw("changed"),get_input(repo,f$v$version_id)$resources$owned_path)
      persist(repo,operation_id,token,result)
    },.package="ecodata")
  expect_equal(query_validation_details(repo,op2$operation_id,"duplicates")$total,0L)
  expect_equal(get_validation_summary(repo,op2$operation_id)$duplicate_counts$affected_rows,0L)
  expect_equal(get_validation_run(repo,op2$operation_id)$status,"completed_with_limitations")
})

test_that("duplicates and structural checks remain independent across unreadable tables", {
  repo <- new_test_repo()
  v <- register_input(c(write_fixture('v\n" a "\n" a "\n'),write_fixture('a,b\n1,2,3\n')),list(),repo,
    original_names=c("good.csv","bad.csv"))
  cfg <- make_config(repo,v$version_id)
  op <- submit_validation_run(repo,v$version_id,cfg$config_id,"tester","siblings-exact",0L,
    families=c("duplicates","structure"))
  execute_validation_run(repo$root,op$operation_id,"siblings-exact-worker")
  s <- get_validation_summary(repo,op$operation_id)
  expect_equal(s$duplicate_counts$repeated_groups,1L)
  expect_equal(s$duplicate_counts$affected_rows,2L)
  expect_equal(s$structure_counts$affected_cells,2L)
  expect_equal(get_validation_run(repo,op$operation_id)$status,"completed_with_limitations")
  checks <- query_validation_details(repo,op$operation_id,"checks")$records
  expect_true(any(vapply(checks,function(c)c$rule_id=="DUP-01"&&c$applicability=="prerequisites_missing",logical(1))))
})

test_that("archive members are checked independently including duplicate source IDs", {
  repo <- new_test_repo();f <- full_fixture(repo,full_archive(
    core='id,occurrenceID,Date observed\n001,obs-a,2020\n001,obs-a,2020\n',
    extension='coreid,value\n001,1\n001,1\n'))
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","archive-exact",0L,
    families="duplicates",max_output_rows=3L)
  execute_validation_run(repo$root,op$operation_id,"archive-exact-worker")
  s <- get_validation_summary(repo,op$operation_id)$duplicate_counts
  expect_equal(s$repeated_groups,2L)
  expect_equal(s$affected_rows,4L)
  expect_equal(s$saved_members,2L)
  expect_equal(s$omitted_members,2L)
})

test_that("large group displays are bounded without losing saved member evidence", {
  repo <- new_test_repo();f <- full_fixture(repo,write_fixture(paste(c("value",rep("a",150L)),collapse="\n")))
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","large-group",0L,families="duplicates")
  execute_validation_run(repo$root,op$operation_id,"large-group-worker")
  g <- query_validation_details(repo,op$operation_id,"duplicates")$records[[1]]
  expect_equal(g$member_count,150L)
  expect_length(g$row_numbers,150L)
  expect_match(duplicate_rows_display(g),"first 100 of 150",fixed=TRUE)
  expect_equal(get_validation_summary(repo,op$operation_id)$duplicate_counts$additional_copies,149L)
})
