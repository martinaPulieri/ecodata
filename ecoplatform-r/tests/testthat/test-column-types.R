test_that("column profiling recognises representations without converting source text", {
  expect_true(exists("profile_structure_column", mode = "function"))
  if (!exists("profile_structure_column", mode = "function")) return()
  original <- c("001", " +2.5e-3 ", "unknown", "", " \t", "NA", "<5", "10 mg/L")
  p <- profile_structure_column(original)
  expect_identical(original, c("001", " +2.5e-3 ", "unknown", "", " \t", "NA", "<5", "10 mg/L"))
  expect_equal(p$counts, list(numeric=2L, text=4L, blank=2L, unresolved=0L))
  expect_equal(p$classification, "mixed")
  expect_equal(p$examples$numeric[[1]]$original_value, "001")
  expect_equal(p$examples$text[[1]]$row_number, 3L)
  expect_equal(p$proportions$numeric, 2/6)
  expect_equal(profile_structure_column(c("1,2", "-3,0e2"), ",")$classification, "numeric")
  expect_equal(profile_structure_column(c("1,2", "2.5"))$classification, "mixed")
  expect_equal(profile_structure_column(c("", " \n"))$classification, "undetermined")
  expect_equal(profile_structure_column(character())$classification, "undetermined")
  expect_equal(profile_structure_column(c("café", "µg/L", "α"))$classification, "text")
  expect_equal(profile_structure_column(c(".5", "1.", "-2", "+3", "1e9999", "0001"))$classification,"numeric")
  expect_equal(profile_structure_column(c("1,000", "1.000,00", "Inf", "NaN", "1e", "0x10"))$classification,"text")
  expect_error(profile_structure_column("1", ";"),"decimal mark")
})

test_that("mixed-column warnings persist separate column targets and unchanged originals", {
  repo <- new_test_repo()
  f <- full_fixture(repo, write_fixture('value,value\n001,red\n2,blue\nunknown,green\n'))
  before <- get_input(repo, f$v$version_id)$resources$sha256
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","types",0L,families="structure")
  execute_validation_run(repo$root,op$operation_id,"types-worker")
  m <- get_validation_result(repo,op$operation_id)$families$structure$mappings[[1]]
  expect_length(m$column_profiles, 2L)
  expect_equal(m$summary$mixed_columns, 1L)
  expect_equal(m$summary$affected_cells, 0L)
  findings <- query_validation_details(repo,op$operation_id,"structure")$records
  expect_length(findings, 1L)
  if (!length(findings)) return()
  r <- findings[[1]]
  expect_equal(r$target$kind,"column")
  expect_null(r$target$row_number)
  expect_equal(r$column$position,0L)
  expect_equal(r$profile$counts$numeric,2L)
  expect_equal(r$profile$examples$numeric[[1]]$original_value,"001")
  expect_match(structure_location_label(r),"Column 1",fixed=TRUE)
  expect_equal(get_validation_summary(repo,op$operation_id)$structure_counts$mixed_columns,1L)
  expect_equal(get_input(repo,f$v$version_id)$resources$sha256,before)
  expect_true(verify_input(repo,f$v$version_id)$ok)
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,
      validation_result=op$operation_id,validation_detail="structure",validation_filter="",validation_page=1,validation_page_size="25")
    expect_match(output$validation_summary$html,"Column type consistency",fixed=TRUE)
    expect_match(output$validation_summary$html,"66.7% / 33.3%",fixed=TRUE)
    expect_match(output$validation_details,"Column 1",fixed=TRUE)
    expect_match(output$validation_details,"unknown",fixed=TRUE)
    expect_false(grepl(" @",output$validation_details,fixed=TRUE))
    session$setInputs(validation_detail="findings")
    expect_match(output$validation_details,"row 1",fixed=TRUE)
  })
})

test_that("column profiles cover all rows despite shared finding detail limits", {
  repo <- new_test_repo()
  f <- full_fixture(repo,write_fixture(paste(c("value",rep("001",24),"text"),collapse="\n")))
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","type-limits",0L,families="structure")
  frozen <- get_validation_run(repo,op$operation_id)$frozen
  result <- run_structure_family(repo,frozen,list(max_output_rows=0L),function()FALSE)
  m <- result$mappings[[1]]
  expect_equal(m$summary$mixed_columns,1L)
  expect_equal(m$summary$omitted_findings,1L)
  expect_equal(m$column_profiles[[1]]$examples$text[[1]]$row_number,25L)
  expect_equal(m$checks[[8]]$evaluated_count,1L)
  expect_equal(m$checks[[8]]$unit,"columns")
  prep <- read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
  prep$tables[[1]]$status <- "limited"
  testthat::with_mocked_bindings({
    limited <- run_structure_family(repo,frozen,list(max_output_rows=10L),function()FALSE)
    expect_equal(limited$mappings[[1]]$column_profiles[[1]]$coverage,"limited")
    expect_equal(limited$status,"completed_with_limitations")
  },read_validation_tables=function(...)prep,.package="ecodata")
  invalid <- invalidate_structure_sources(result,f$v$resource_ids)
  expect_length(invalid$mappings[[1]]$column_profiles,0L)
  expect_equal(invalid$mappings[[1]]$summary$mixed_columns,0L)
  expect_error(profile_structure_column(rep("1",2001),cancelled=function()TRUE),"cancelled",ignore.case=TRUE)
})

test_that("legacy structural snapshots remain executable without claiming type checks", {
  repo <- new_test_repo(); f <- full_fixture(repo,write_fixture('value\n1\ntext\n'))
  op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","type-legacy",0L,families="structure")
  frozen <- get_validation_run(repo,op$operation_id)$frozen
  frozen$structure_rules <- catalogue_snapshot(read_validation_catalogue("text-structure-1.0","text-structure-1.0"))
  result <- run_structure_family(repo,frozen,list(max_output_rows=10L),function()FALSE)
  expect_length(result$mappings[[1]]$column_profiles,0L)
  expect_length(result$mappings[[1]]$findings,0L)
  html <- as.character(structure_column_summary_ui(list(),list(frozen=frozen)))
  expect_match(html,"not assessed",fixed=TRUE)
})
