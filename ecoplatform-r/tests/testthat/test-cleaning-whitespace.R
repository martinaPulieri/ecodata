test_that("whitespace trimming changes only the three approved boundary characters", {
  original <- c("  North Sea ", "\tCoast\t", "\u00a0Gadus morhua\u00a0", "North  Sea",
    " \t\u00a0", "", NA_character_, "NA", "NULL", " São Tomé ",
    "\u200b Coast\u200b", " line\r\nnext ", "\u2002Coast\u2002")
  expected <- c("North Sea", "Coast", "Gadus morhua", "North  Sea", " \t\u00a0", "",
    NA_character_, "NA", "NULL", "São Tomé", "\u200b Coast\u200b", " line\r\nnext ", "\u2002Coast\u2002")
  expect_identical(trim_whitespace_values(original), expected)
  expect_identical(trim_whitespace_values(expected), expected)
})

test_that("cleaning protects identifiers, multiline columns, dates and numeric fields", {
  repo <- new_test_repo()
  v <- register_input(write_fixture('occurrenceID,locality,scientificName,notes,value,eventDate\n001 ," North  Sea "," Gadus morhua "," first\nsecond ", 1 , 2020-03-07 \n002 ,   ,NA,plain, 2 , 2020-03-08 \n'), list(), repo)
  cfg <- make_config(repo, v$version_id)
  t <- read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
  cols <- whitespace_columns(t,cfg)
  expect_equal(cols$eligible,c(FALSE,TRUE,TRUE,FALSE,FALSE,FALSE))
  expect_match(cols$reason[1],"identifier",ignore.case=TRUE)
  expect_match(cols$reason[4],"multiline",ignore.case=TRUE)
  p <- whitespace_preview(t,c(1L,2L),cfg)
  expect_equal(p$changes$original_value,c(" North  Sea "," Gadus morhua "))
  expect_equal(p$changes$cleaned_value,c("North  Sea","Gadus morhua"))
  expect_equal(p$changes$row_number,c(1L,1L))
  expect_true(any(p$entries$status=="Blank - unchanged"))
  expect_error(whitespace_preview(t,0L,cfg),"protected|eligible",ignore.case=TRUE)
  expect_error(whitespace_preview(t,c(1L,1L),cfg),"distinct")
})

test_that("declared linkage keys are protected regardless of their header", {
  table <- list(status="complete",settings_pending=FALSE,table_id="resource_x:table",
    resource_id="resource_x",schema=new_validation_table("version_x","resource_x",c("code","place")),
    data=data.frame(code=" x ",place=" sea "),record_ids="resource_x:table:row:1",
    parser=default_parser("x.csv"),declaration=list(key=list(position=0L)))
  expect_false(whitespace_columns(table)$eligible[1])
  expect_true(whitespace_columns(table)$eligible[2])
})

test_that("duplicate headers are selected by position and previews retain exact source text", {
  repo <- new_test_repo()
  v <- register_input(write_fixture('place,place\n" <script> "," coast "\n'),list(),repo)
  cfg <- make_config(repo,v$version_id)
  t <- read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
  p <- whitespace_preview(t,1L,cfg)
  expect_equal(p$changes$column_position,1L)
  expect_equal(p$changes$cleaned_value,"coast")
  expect_equal(t$data[[1]]," <script> ")
})

test_that("descriptor date roles are protected even when the header has no date clue", {
  repo<-new_test_repo()
  f<-full_fixture(repo,full_archive(core='code,occurrenceID,when\n001,obs-a," 2020-03-07 "\n'))
  table<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)$tables[[1]]
  expect_false(whitespace_columns(table,f$cfg)$eligible[3])
  expect_error(whitespace_preview(table,2L,f$cfg),"protected|eligible")
})
