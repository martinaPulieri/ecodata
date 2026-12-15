test_that("dataset inventory groups cleaned versions and counts actual source rows once", {
  repo<-new_test_repo();f<-cleaning_fixture(repo,'id,place\n001," coast "\n002,bay\n')
  child<-apply_whitespace_cleaning(repo,cleaning_test_preview(repo,f),"tester","handoff-clean")
  execute_validation_run(repo$root,child$operation_id,"handoff-test")
  other<-cleaning_fixture(repo,'id,value\n001,1\n',name="occurrences.csv")
  inventory<-harmonisation_inventory(repo)
  expect_length(inventory,2L)
  group<-Filter(function(x)x$dataset_id==f$v$dataset_id,inventory)[[1]]
  expect_equal(length(group$versions),2L)
  expect_equal(vapply(group$versions,`[[`,character(1),"label"),c("Original dataset","Cleaning round 1"))
  expect_equal(group$versions[[1]]$table_rows,2)
  expect_equal(group$versions[[2]]$table_rows,2)
  expect_true(group$versions[[1]]$ready)
  expect_true(group$versions[[2]]$ready)
  expect_gt(group$versions[[1]]$finding_count,0)
  expect_false(identical(inventory[[1]]$display_name,inventory[[2]]$display_name))
})

test_that("handoff saves several exact versions without changing inputs and survives reopen", {
  repo<-new_test_repo();a<-cleaning_fixture(repo);b<-cleaning_fixture(repo,'id,value\n001,1\n')
  before<-list_inputs(repo);inventory<-harmonisation_inventory(repo)
  chosen<-lapply(inventory,function(x)x$versions[[1]])
  receipt<-save_harmonisation_selection(repo,chosen,"tester","select-two")
  expect_equal(length(receipt$inputs),2L)
  expect_setequal(vapply(receipt$inputs,`[[`,character(1),"version_id"),c(a$v$version_id,b$v$version_id))
  expect_equal(list_inputs(repo),before)
  expect_equal(save_harmonisation_selection(repo,chosen,"tester","select-two")$selection_id,receipt$selection_id)
  con<-open_repository(repo$root);withr::defer(close_repository(con))
  expect_equal(latest_harmonisation_selection(con,"tester"),receipt)
  expect_error(DBI::dbExecute(repo$con,"DELETE FROM harmonisation_selections"),"immutable")
  expect_error(save_harmonisation_selection(repo,list(chosen[[1]],chosen[[1]]),"tester","twice"),"one version|duplicate")
  expect_error(save_harmonisation_selection(repo,list(),"tester","empty"),"at least one")
})

test_that("new configurations and queued validation invalidate old actions without replacing versions", {
  repo<-new_test_repo();f<-cleaning_fixture(repo)
  old<-harmonisation_inventory(repo)[[1]]$versions[[1]]
  cfg<-make_config(repo,f$v$version_id,expected_revision=f$cfg$revision)
  expect_error(save_harmonisation_selection(repo,list(old),"tester","stale-config"),"changed|validation")
  latest<-harmonisation_inventory(repo)[[1]]$versions[[1]]
  expect_false(latest$ready)
  run<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","queued-handoff",families="structure")
  queued<-harmonisation_inventory(repo)[[1]]$versions[[1]]
  expect_false(queued$ready)
  expect_match(queued$reason,"queued|progress")
  execute_validation_run(repo$root,run$operation_id,"handoff-test")
  expect_error(save_harmonisation_selection(repo,list(queued),"tester","stale-run"),"changed")
  expect_true(harmonisation_inventory(repo)[[1]]$versions[[1]]$ready)
})

test_that("removed or corrupted sources cannot be handed off and no eligible subset is silently saved", {
  repo<-new_test_repo();a<-cleaning_fixture(repo);b<-cleaning_fixture(repo)
  chosen<-lapply(harmonisation_inventory(repo),function(x)x$versions[[1]])
  set_workspace_state(repo,b$v$version_id,"removed",0L,"remove-before-handoff","tester")
  expect_error(save_harmonisation_selection(repo,chosen,"tester","removed"),"changed|removed|active")
  expect_null(latest_harmonisation_selection(repo,"tester"))
  chosen<-lapply(harmonisation_inventory(repo),function(x)x$versions[[1]])
  writeBin(charToRaw("corrupt"),get_input(repo,a$v$version_id)$resources$owned_path[1])
  expect_error(save_harmonisation_selection(repo,chosen,"tester","corrupt"),"integrity")
  expect_null(latest_harmonisation_selection(repo,"tester"))
})

test_that("selection schema upgrades v3 with a readable backup", {
  root<-tempfile("handoff-v3-");dir.create(file.path(root,"database"),recursive=TRUE)
  con<-DBI::dbConnect(RSQLite::SQLite(),file.path(root,"database/history.sqlite"))
  migrate_repository(con,target_version=3L);DBI::dbDisconnect(con)
  repo<-open_repository(root);withr::defer(close_repository(repo))
  expect_equal(DBI::dbGetQuery(repo$con,"PRAGMA user_version")[[1]],4L)
  expect_true(DBI::dbExistsTable(repo$con,"harmonisation_selections"))
  backups<-list.files(file.path(root,"backups"),full.names=TRUE,pattern="[.]sqlite$")
  expect_length(backups,1L)
  old<-DBI::dbConnect(RSQLite::SQLite(),backups[1]);withr::defer(DBI::dbDisconnect(old))
  expect_equal(DBI::dbGetQuery(old,"PRAGMA user_version")[[1]],3L)
})

test_that("multi-resource datasets and archives keep their tables together without duplicate row counts", {
  repo<-new_test_repo()
  v<-register_input(c(write_fixture('id,value\n001,1\n'),write_fixture('id,value\n001,1\n002,2\n')),
    list(title="Two resources"),repo,original_names=c("one.csv","two.csv"))
  cfg<-make_config(repo,v$version_id)
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","two-resources",families=c("structure","duplicates"))
  execute_validation_run(repo$root,run$operation_id,"test")
  f<-full_fixture(repo,full_archive())
  run<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","archive-handoff",families="structure")
  execute_validation_run(repo$root,run$operation_id,"test")
  groups<-harmonisation_inventory(repo)
  multi<-Filter(function(g)g$dataset_id==v$dataset_id,groups)[[1]]$versions[[1]]
  archive<-Filter(function(g)g$dataset_id==f$v$dataset_id,groups)[[1]]$versions[[1]]
  expect_equal(length(multi$resources),2L)
  expect_equal(multi$table_count,2L)
  expect_equal(multi$table_rows,3)
  expect_equal(length(archive$resources),1L)
  expect_equal(archive$table_count,2L)
  expect_equal(archive$table_rows,4)
})

test_that("dataset identity cannot be spoofed when saving a version", {
  repo<-new_test_repo();cleaning_fixture(repo)
  input<-harmonisation_inventory(repo)[[1]]$versions[[1]]
  input$dataset_id<-"another-dataset"
  expect_error(save_harmonisation_selection(repo,list(input),"tester","spoofed"),"changed|identity")
  expect_null(latest_harmonisation_selection(repo,"tester"))
})

test_that("historical runs disclose missing table counts instead of deriving rows from findings", {
  repo<-new_test_repo()
  original_persist<-persist_validation_result
  testthat::with_mocked_bindings({
    f<-cleaning_fixture(repo)
  },persist_validation_result=function(repo,operation_id,token,result){
    result$source_inventory<-NULL
    original_persist(repo,operation_id,token,result)
  },.package="ecodata")
  snapshot<-harmonisation_inventory(repo)[[1]]$versions[[1]]
  expect_null(snapshot$table_rows)
  expect_null(snapshot$table_count)
  expect_true(snapshot$ready)
  expect_gt(snapshot$finding_count,0)
})

test_that("unreadable sources and pending reading confirmations block the handoff", {
  repo<-new_test_repo()
  v<-register_input(write_fixture('id,value\n001,"unclosed\n'),list(title="Unreadable table"),repo)
  cfg<-make_config(repo,v$version_id)
  op<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","unreadable-handoff",families="structure")
  execute_validation_run(repo$root,op$operation_id,"test")
  snapshot<-harmonisation_inventory(repo)[[1]]$versions[[1]]
  expect_false(snapshot$ready)
  expect_match(snapshot$reason,"unreadable|reading")
})
