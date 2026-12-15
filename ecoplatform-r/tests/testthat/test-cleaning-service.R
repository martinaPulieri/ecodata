test_that("cleaning publishes a new immutable version with exact values and repeatable audit", {
  repo <- new_test_repo();f <- cleaning_fixture(repo)
  original <- readBin(get_input(repo,f$v$version_id)$resources$owned_path,"raw",n=10000)
  count <- nrow(list_inputs(repo))
  p <- cleaning_test_preview(repo,f,c(1L,2L))
  expect_equal(nrow(list_inputs(repo)),count)
  applied <- apply_whitespace_cleaning(repo,p,"reviewer","clean-apply-1")
  expect_equal(nrow(list_inputs(repo)),count+1L)
  expect_equal(get_input(repo,applied$version_id)$version$parent_version_id,f$v$version_id)
  expect_identical(readBin(get_input(repo,f$v$version_id)$resources$owned_path,"raw",n=10000),original)
  t <- read_validation_tables(repo,applied$version_id,applied$config_id)$tables[[1]]
  expect_identical(t$data[[1]],c("001 ","002 "))
  expect_identical(t$data[[2]],c("North Sea","   "))
  expect_identical(t$data[[3]],c("Gadus morhua","NA"))
  expect_identical(t$data[[4]],c(" line\r\nnext ","plain"))
  audit <- get_input(repo,applied$version_id)$metadata$cleaning
  expect_equal(audit$change_count,2L)
  expect_equal(audit$changes[[1]]$original_value,"  North Sea ")
  expect_equal(audit$actor_id,"reviewer")
  expect_equal(get_validation_run(repo,applied$operation_id)$status,"queued")
  again <- apply_whitespace_cleaning(repo,p,"reviewer","clean-apply-1")
  expect_identical(again,applied)
  expect_equal(nrow(list_inputs(repo)),count+1L)
  execute_validation_run(repo$root,applied$operation_id,"cleaning-new-version")
  p2 <- prepare_whitespace_cleaning(repo,applied$version_id,applied$config_id,t$table_id,c(1L,2L),validation_id=applied$operation_id)
  expect_equal(nrow(p2$changes),0L)
  expect_error(apply_whitespace_cleaning(repo,p2,"reviewer","empty-round"),"No changes")
})

test_that("cleaning rejects stale configuration, tampered proposals and changed source bytes", {
  repo <- new_test_repo();f <- cleaning_fixture(repo);p <- cleaning_test_preview(repo,f)
  changed <- p;changed$changes$cleaned_value <- "invented"
  expect_error(apply_whitespace_cleaning(repo,changed,"reviewer","tampered"),"preview|changed",ignore.case=TRUE)
  expect_equal(nrow(list_inputs(repo)),1L)
  save_configuration(repo,f$v$version_id,actor_id="other",expected_revision=f$cfg$revision)
  expect_error(apply_whitespace_cleaning(repo,p,"reviewer","stale"),"configuration|revision",ignore.case=TRUE)
  expect_equal(nrow(list_inputs(repo)),1L)
  f2 <- cleaning_fixture(repo);p2 <- cleaning_test_preview(repo,f2)
  writeBin(charToRaw("tampered"),get_input(repo,f2$v$version_id)$resources$owned_path)
  expect_error(apply_whitespace_cleaning(repo,p2,"reviewer","bytes"),"integrity|context",ignore.case=TRUE)
})

test_that("new versions retain positional date mappings and untouched sibling resources", {
  repo <- new_test_repo()
  a <- write_fixture('place,place,eventDate\n" alpha "," beta ",2020-03-07\n')
  b <- write_fixture('id,value\n001,NA\n')
  v <- register_input(c(a,b),list(),repo,original_names=c("a.csv","b.csv"))
  t <- new_validation_table(v$version_id,v$resource_ids[1],c("place","place","eventDate"))
  m <- new_date_mapping(t,"date","sampling_date",c(value=2L),"user","tester","Confirmed field",TRUE)
  cfg <- save_configuration(repo,v$version_id,actor_id="tester",validation_spec=new_validation_spec(list(m),pattern_version="date-patterns-1.3"))
  run <- submit_validation_run(repo,v$version_id,cfg$config_id,"tester","before-cleaning",families=c("structure","dates"))
  execute_validation_run(repo$root,run$operation_id,"test")
  p <- prepare_whitespace_cleaning(repo,v$version_id,cfg$config_id,t$table_id,1L,validation_id=run$operation_id)
  result <- apply_whitespace_cleaning(repo,p,"tester","duplicate-header")
  tables <- read_validation_tables(repo,result$version_id,result$config_id)$tables
  expect_identical(tables[[1]]$data[[1]]," alpha ")
  expect_identical(tables[[1]]$data[[2]],"beta")
  expect_identical(names(tables[[1]]$data),c("place","place","eventDate"))
  resources <- get_input(repo,result$version_id)$resources
  expect_equal(hash_file(resources$owned_path[2]),hash_file(b))
  inherited <- get_configuration(repo,result$config_id)$validation_spec$date_mappings[[1]]
  expect_equal(inherited$table$version_id,result$version_id)
  expect_equal(inherited$table$resource_id,resources$resource_id[1])
  execute_validation_run(repo$root,result$operation_id,"after-cleaning")
  expect_true(get_validation_run(repo,result$operation_id)$status%in%c("completed","completed_with_limitations"))
})

test_that("a failed publication rolls back manifest, configuration and audit together", {
  repo<-new_test_repo();f<-cleaning_fixture(repo);p<-cleaning_test_preview(repo,f)
  before<-list.dirs(file.path(repo$root,"inputs"),recursive=FALSE)
  DBI::dbExecute(repo$con,"CREATE TRIGGER reject_cleaning_config BEFORE INSERT ON configuration_revisions WHEN NEW.parent_config_id IS NOT NULL BEGIN SELECT RAISE(ABORT,'injected publication failure'); END")
  expect_error(apply_whitespace_cleaning(repo,p,"tester","rollback-cleaning"),"injected publication failure")
  expect_equal(nrow(list_inputs(repo)),1L)
  expect_identical(list.dirs(file.path(repo$root,"inputs"),recursive=FALSE),before)
  expect_equal(nrow(cleaning_history(repo,f$v$version_id)),0L)
})

test_that("a commit failure does not retain an unpublished derived directory", {
  repo<-new_test_repo();f<-cleaning_fixture(repo);p<-cleaning_test_preview(repo,f)
  before<-list.dirs(file.path(repo$root,"inputs"),recursive=FALSE)
  testthat::with_mocked_bindings({
    expect_error(apply_whitespace_cleaning(repo,p,"tester","commit-failure"),"injected commit failure")
  },dbCommit=function(conn,...)stop("injected commit failure"),.package="DBI")
  expect_equal(nrow(list_inputs(repo)),1L)
  expect_identical(list.dirs(file.path(repo$root,"inputs"),recursive=FALSE),before)
})

test_that("descriptor archive cleaning preserves keys, metadata and sibling member bytes", {
  repo<-new_test_repo()
  path<-full_archive(core='code,occurrenceID,Date observed\n001 ," obs-a ","  coast "\n',extension='coreid,value\n001 ,NA\n')
  f<-full_fixture(repo,path)
  run<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","archive-before",families="structure")
  execute_validation_run(repo$root,run$operation_id,"test")
  prep<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
  core<-prep$tables[[1]]
  # The fixture descriptor declares column 0 as a key and column 2 as a date:
  # it is unsuitable as a descriptive field. Use the measurement value instead.
  extension<-prep$tables[[2]]
  expect_false(whitespace_columns(core,f$cfg)$eligible[1])
  # Add a deliberately descriptive measurement value in a separate archive.
  path2<-full_archive(extension='coreid,value\n001,"  coastal note "\n')
  f2<-full_fixture(repo,path2)
  run2<-submit_validation_run(repo,f2$v$version_id,f2$cfg$config_id,"tester","archive-before-2",families="structure")
  execute_validation_run(repo$root,run2$operation_id,"test")
  tables<-read_validation_tables(repo,f2$v$version_id,f2$cfg$config_id)$tables
  ext<-tables[[2]]
  p<-prepare_whitespace_cleaning(repo,f2$v$version_id,f2$cfg$config_id,ext$table_id,1L,validation_id=run2$operation_id)
  applied<-apply_whitespace_cleaning(repo,p,"tester","archive-clean")
  output<-get_input(repo,applied$version_id)$resources$owned_path
  old<-get_input(repo,f2$v$version_id)$resources$owned_path
  entries<-utils::unzip(old,list=TRUE)$Name
  for(member in setdiff(entries,ext$member))expect_identical(read_member(output,member,200*1024^2),read_member(old,member,200*1024^2))
  actual<-read_validation_tables(repo,applied$version_id,applied$config_id)$tables[[2]]
  expect_equal(actual$data[[2]],"coastal note")
})

test_that("plain ZIP settings and approval evidence remain usable in a further cleaning round", {
  repo<-new_test_repo()
  path<-plain_zip_fixture(list("nested/data.csv"='id,place,name\n001,"  coast "," Gadus morhua "\n',"citation.txt"="Original citation"))
  v<-register_input(path,list(),repo)
  cfg<-make_config(repo,v$version_id)
  saved<-approve_zip_settings(repo,v$version_id,cfg$config_id,"nested/data.csv")
  cfg<-get_configuration(repo,saved$config_id)
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","plain-before",families="structure")
  execute_validation_run(repo$root,run$operation_id,"test")
  t<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
  p<-prepare_whitespace_cleaning(repo,v$version_id,cfg$config_id,t$table_id,1L,validation_id=run$operation_id)
  first<-apply_whitespace_cleaning(repo,p,"tester","plain-first")
  t1<-read_validation_tables(repo,first$version_id,first$config_id)$tables[[1]]
  expect_false(t1$settings_pending)
  expect_identical(t1$data[[2]],"coast")
  expect_identical(t1$data[[3]]," Gadus morhua ")
  execute_validation_run(repo$root,first$operation_id,"test-first")
  p2<-prepare_whitespace_cleaning(repo,first$version_id,first$config_id,t1$table_id,2L,validation_id=first$operation_id)
  second<-apply_whitespace_cleaning(repo,p2,"tester","plain-second")
  t2<-read_validation_tables(repo,second$version_id,second$config_id)$tables[[1]]
  expect_identical(t2$data[[2]],"coast")
  expect_identical(t2$data[[3]],"Gadus morhua")
  expect_equal(get_input(repo,second$version_id)$metadata$cleaning$round,2L)
  expect_equal(cleaning_history(repo,second$version_id)$changes,c(1L,1L))
})

test_that("revalidation preserves an explicitly frozen geographic manifest", {
  repo<-new_test_repo()
  v<-register_input(write_fixture('id,place\n001," coast "\n'),list(),repo)
  cfg<-make_config(repo,v$version_id)
  path<-tempfile(fileext=".json")
  writeLines(json_text(list(contract_version="geographic-reference-manifest-1.0",release="custom-cleaning-reference",layers=list())),path)
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","custom-reference-before",families=c("structure","geography"),reference_manifest=path)
  execute_validation_run(repo$root,run$operation_id,"test")
  table<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
  p<-prepare_whitespace_cleaning(repo,v$version_id,cfg$config_id,table$table_id,1L,validation_id=run$operation_id)
  applied<-apply_whitespace_cleaning(repo,p,"tester","custom-reference-cleaning")
  expect_identical(get_validation_run(repo,applied$operation_id)$frozen$geographic_reference,
    get_validation_run(repo,run$operation_id)$frozen$geographic_reference)
  writeLines("changed after submission",path)
  again<-apply_whitespace_cleaning(repo,p,"tester","custom-reference-cleaning")
  expect_identical(again,applied)
})
