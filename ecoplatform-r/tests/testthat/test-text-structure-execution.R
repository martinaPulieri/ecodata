test_that("structure-only runs persist header/cell evidence without mappings or changes", {
  repo <- new_test_repo()
  f <- full_fixture(repo, write_fixture(' name ,name,note\n" a ",café,"line\ttext"\nplain,"two  spaces",µg/L\n'))
  before <- get_input(repo, f$v$version_id)$resources$sha256
  op <- submit_validation_run(repo, f$v$version_id, f$cfg$config_id, "tester", "structure-only", 0L, families = "structure")
  expect_equal(get_validation_run(repo, op$operation_id)$frozen$structure_rules$version, "text-structure-1.1")
  execute_validation_run(repo$root, op$operation_id, "structure-worker")
  result <- get_validation_result(repo, op$operation_id)$families$structure
  expect_equal(result$status, "completed")
  m <- result$mappings[[1]]
  expect_equal(m$summary$evaluated_headers, 3L)
  expect_equal(m$summary$evaluated_cells, 6L)
  expect_equal(m$summary$affected_headers, 1L)
  expect_equal(m$summary$affected_cells, 3L)
  expect_equal(m$summary$detected_findings, 4L)
  details <- query_validation_details(repo, op$operation_id, "structure", page_size = 1L)
  expect_equal(details$total, 4L); expect_length(details$records, 1L)
  all <- query_validation_details(repo, op$operation_id, "structure", page_size = 25L)$records
  header <- Filter(function(r) r$target$kind == "header", all)[[1]]
  expect_null(header$target$row_number)
  expect_equal(header$target$column_position, 0L)
  expect_match(header$target$locator, ":header:column:0", fixed = TRUE)
  expect_equal(query_validation_details(repo, op$operation_id, "structure", status = "information")$total, 1L)
  expect_true(verify_input(repo, f$v$version_id)$ok)
  expect_equal(get_input(repo, f$v$version_id)$resources$sha256, before)
  expect_equal(nrow(list_configurations(repo, f$v$version_id)), 1L)
  reopened <- open_repository(repo$root); on.exit(close_repository(reopened), add = TRUE)
  expect_identical(get_validation_summary(reopened, op$operation_id)$structure_counts$detected_findings, 4L)
})

test_that("structure scans past the preview and shares detail budget across tables", {
  repo <- new_test_repo()
  f <- full_fixture(repo,write_fixture(paste(c("value",rep("clean",24),'" late "'),collapse="\n")))
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","structure-full",0L,families="structure")
  execute_validation_run(repo$root,op$operation_id,"full-scan-worker")
  record <- query_validation_details(repo,op$operation_id,"structure")$records[[1]]
  expect_equal(record$target$row_number,25L)
  expect_equal(get_validation_summary(repo,op$operation_id)$structure_counts$evaluated_cells,25L)
  v <- register_input(c(write_fixture('" h "\n" a "\n'),write_fixture('" h "\n" b "\n')),list(),repo,
    original_names=c("one.csv","two.csv"))
  cfg <- make_config(repo,v$version_id)
  op2 <- submit_validation_run(repo,v$version_id,cfg$config_id,"tester","structure-budget",0L,families="structure",max_output_rows=1L)
  execute_validation_run(repo$root,op2$operation_id,"budget-worker")
  s <- get_validation_summary(repo,op2$operation_id)$structure_counts
  expect_equal(s$detected_findings,4L)
  expect_equal(s$saved_findings,1L)
  expect_equal(s$omitted_findings,3L)
})

test_that("structure finding limits retain exact counts and disclose omitted details", {
  repo <- new_test_repo(); f <- full_fixture(repo, write_fixture('head\n" a "\n" b "\n" c "\n'))
  op <- submit_validation_run(repo, f$v$version_id, f$cfg$config_id, "tester", "structure-limit", 0L,
    families = "structure", max_output_rows = 1L)
  execute_validation_run(repo$root, op$operation_id, "structure-limit-worker")
  m <- get_validation_result(repo, op$operation_id)$families$structure$mappings[[1]]
  expect_equal(m$summary$evaluated_cells, 3L)
  expect_equal(m$summary$affected_cells, 3L)
  expect_equal(m$summary$detected_findings, 3L)
  expect_equal(m$summary$saved_findings, 1L)
  expect_equal(m$summary$omitted_findings, 2L)
  expect_equal(m$status, "completed_with_limitations")
  expect_equal(query_validation_details(repo, op$operation_id, "structure")$total, 1L)
})

test_that("quoted formatting is informational but TSV separators are not values", {
  repo <- new_test_repo(); f <- full_fixture(repo, write_fixture('a\tb\nclean\t"first\nsecond"\n', '.tsv'))
  op <- submit_validation_run(repo, f$v$version_id, f$cfg$config_id, "tester", "structure-tsv", 0L, families = "structure")
  execute_validation_run(repo$root, op$operation_id, "structure-tsv-worker")
  details <- query_validation_details(repo, op$operation_id, "structure")
  expect_equal(details$total, 1L)
  expect_equal(details$records[[1]]$rule_id, "STR-07")
  expect_equal(details$records[[1]]$original_values[[1]], "first\nsecond")
})
