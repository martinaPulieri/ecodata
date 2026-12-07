test_that("exact rows group every member and preserve all column distinctions", {
  expect_true(exists("find_exact_repeated_rows", mode = "function"))
  if (!exists("find_exact_repeated_rows", mode = "function")) return()
  x <- data.frame(id=c("01","01","02","01","01","01","01"),
    value=c("5","5","5","5.0"," 5","5","5"),
    note=c("a","a","a","a","a","A","a"), check.names=FALSE)
  before <- x
  out <- find_exact_repeated_rows(x)
  expect_equal(out$groups, list(c(1L,2L,7L)))
  expect_equal(out$summary$evaluated_rows, 7L)
  expect_equal(out$summary$repeated_groups, 1L)
  expect_equal(out$summary$affected_rows, 3L)
  expect_equal(out$summary$additional_copies, 2L)
  expect_identical(x,before)
})

test_that("exact row keys cannot collide on separators or missing-looking text", {
  expect_true(exists("find_exact_repeated_rows", mode = "function"))
  if (!exists("find_exact_repeated_rows", mode = "function")) return()
  x <- data.frame(a=c("a\rb","a","","NA"," ","","caf\u00e9","cafe\u0301"),
    b=c("c","b\rc","","","","","x","x"), check.names=FALSE)
  names(x) <- c("same","same")
  out <- find_exact_repeated_rows(x)
  expect_equal(out$groups,list(c(3L,6L)))
  expect_equal(out$summary$affected_rows,2L)
  expect_equal(find_exact_repeated_rows(x[FALSE,,drop=FALSE])$groups,list())
  expect_equal(find_exact_repeated_rows(x[1,,drop=FALSE])$groups,list())
  expect_error(find_exact_repeated_rows(data.frame(a=NA_character_)),"non-NA")
  expect_error(find_exact_repeated_rows(x,cancelled=function()TRUE),"cancelled")
})

test_that("duplicate-only managed runs save groups, targets and counts after restart", {
  repo <- new_test_repo()
  f <- full_fixture(repo,write_fixture('id,value,note\n01,5,"<script>"\n01,5,"<script>"\n02,5,"<script>"\n03,7,x\n03,7,x\n03,7,x\n'))
  before <- get_input(repo,f$v$version_id)$resources$sha256
  expect_error(op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","exact-rows",0L,
    families="duplicates"),NA)
  if (!exists("op")) return()
  execute_validation_run(repo$root,op$operation_id,"exact-worker")
  result <- get_validation_result(repo,op$operation_id)$families$duplicates
  expect_equal(result$status,"completed")
  m <- result$mappings[[1]]
  expect_equal(m$summary$repeated_groups,2L)
  expect_equal(m$summary$affected_rows,5L)
  expect_equal(m$summary$additional_copies,3L)
  expect_equal(m$summary$evaluated_rows,6L)
  expect_equal(m$summary$saved_groups,2L)
  expect_equal(m$summary$saved_members,5L)
  d <- query_validation_details(repo,op$operation_id,"duplicates",page_size=1L)
  expect_equal(d$total,2L); expect_length(d$records,1L)
  groups <- query_validation_details(repo,op$operation_id,"duplicates")$records
  expect_equal(lapply(groups,function(g)unlist(g$row_numbers)),list(c(1L,2L),c(4L,5L,6L)))
  expect_equal(unlist(groups[[1]]$original_row),c("01","5","<script>"))
  expect_equal(length(groups[[1]]$row_locators),2L)
  targets <- DBI::dbGetQuery(repo$con,"SELECT * FROM validation_finding_targets")
  expect_equal(nrow(targets),5L)
  expect_equal(query_validation_details(repo,op$operation_id,"findings")$total,2L)
  expect_equal(query_validation_details(repo,op$operation_id,"checks")$records[[1]]$evaluated_count,6L)
  expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
  expect_equal(get_input(repo,f$v$version_id)$resources$sha256,before)
  expect_true(verify_input(repo,f$v$version_id)$ok)
  reopened <- open_repository(repo$root); on.exit(close_repository(reopened),add=TRUE)
  expect_equal(get_validation_summary(reopened,op$operation_id)$duplicate_counts$affected_rows,5L)
})

test_that("exact duplicate budgets retain complete groups and full detection counts", {
  repo <- new_test_repo()
  f <- full_fixture(repo,write_fixture('v\na\na\na\nb\nb\n'))
  expect_error(op <- submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","exact-budget",0L,
    families="duplicates",max_output_rows=2L),NA)
  if (!exists("op")) return()
  execute_validation_run(repo$root,op$operation_id,"budget-worker")
  m <- get_validation_result(repo,op$operation_id)$families$duplicates$mappings[[1]]
  expect_equal(m$status,"completed_with_limitations")
  expect_equal(m$summary$repeated_groups,2L)
  expect_equal(m$summary$affected_rows,5L)
  expect_equal(m$summary$saved_groups,1L)
  expect_equal(m$summary$saved_members,2L)
  expect_equal(m$summary$omitted_groups,1L)
  expect_equal(m$summary$omitted_members,3L)
  expect_equal(unlist(m$findings[[1]]$row_numbers),c(4L,5L))
})

test_that("separate tables never become cross-table exact duplicate groups", {
  repo <- new_test_repo()
  v <- register_input(c(write_fixture('v\na\n'),write_fixture('v\na\n')),list(),repo,
    original_names=c("one.csv","two.csv"))
  cfg <- make_config(repo,v$version_id)
  expect_error(op <- submit_validation_run(repo,v$version_id,cfg$config_id,"tester","exact-tables",0L,
    families="duplicates"),NA)
  if (!exists("op")) return()
  execute_validation_run(repo$root,op$operation_id,"tables-worker")
  s <- get_validation_summary(repo,op$operation_id)$duplicate_counts
  expect_equal(s$evaluated_rows,2L)
  expect_equal(s$repeated_groups,0L)
})
