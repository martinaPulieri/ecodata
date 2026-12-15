run_prep_scope<-function(repo){repo$table_preparation_cache<-new.env(parent=emptyenv());repo}

test_that("worker runs parse each declared table once and never reuse another run's data", {
  repo<-new_test_repo();f<-full_fixture(repo,full_archive())
  scans<-0L;scan<-read_full_table
  testthat::with_mocked_bindings({
    for(i in 1:2){
      op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester",paste0("read-once-",i),0L,
        families=c("linkage","dates","geography","structure","duplicates"))
      execute_validation_run(repo$root,op$operation_id,paste0("read-worker-",i))
      expect_true(get_validation_run(repo,op$operation_id)$status%in%c("completed","completed_with_limitations"))
      expect_equal(scans,2L*i)
      expect_equal(query_validation_details(repo,op$operation_id,"dates")$total,2)
    }
  },read_full_table=function(...) {scans<<-scans+1L;scan(...)},.package="ecodata")
  expect_null(repo$table_preparation_cache)
})

test_that("cached CSV tables retain lexical values and are protected by copy-on-modify", {
  repo<-run_prep_scope(new_test_repo());f<-full_fixture(repo,write_fixture("id,value\n001,NA\n002,0\n"))
  scans<-0L;scan<-read_full_table
  testthat::with_mocked_bindings({
    a<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    a$tables[[1]]$data[[1]][1]<-"edited downstream"
    a$tables[[1]]$schema$headers[[1]]<-"edited downstream"
    b<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    expect_equal(b$tables[[1]]$data[[1]],c("001","002"))
    expect_equal(b$tables[[1]]$data[[2]],c("NA","0"))
    expect_equal(b$tables[[1]]$schema$headers[[1]],"id")
    expect_equal(scans,1L)
  },read_full_table=function(...) {scans<<-scans+1L;scan(...)},.package="ecodata")
})

test_that("read quota and configuration changes cannot reuse incompatible cached tables", {
  repo<-run_prep_scope(new_test_repo());f<-full_fixture(repo,write_fixture("id,value\n1,2\n3,4\n"))
  scans<-0L;scan<-read_full_table
  testthat::with_mocked_bindings({
    x<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    limited<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id,max_rows=1L)
    again<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id,max_rows=1L)
    expect_equal(limited$tables[[1]]$status,"limited")
    expect_equal(limited$tables[[1]]$loaded_rows,1L)
    expect_identical(again,limited)
    expect_equal(scans,2L)
    parsers<-f$cfg$parsers;parsers[[f$v$resource_ids[1]]]$delimiter<-";"
    cfg<-save_configuration(repo,f$v$version_id,parsers=parsers,expected_revision=1L,actor_id="tester")
    changed<-read_validation_tables(repo,f$v$version_id,cfg$config_id)
    expect_equal(changed$tables[[1]]$data[[1]],c("1,2","3,4"))
    expect_equal(scans,3L)
    expect_length(ls(repo$table_preparation_cache),1L)
  },read_full_table=function(...) {scans<<-scans+1L;scan(...)},.package="ecodata")
})

test_that("plain ZIP settings and descriptor declarations survive table reuse exactly", {
  for(path in list(full_archive(),plain_zip_fixture())){
    repo<-run_prep_scope(new_test_repo());f<-full_fixture(repo,path)
    scans<-0L;scan<-read_full_table;members<-0L;read<-read_member
    testthat::with_mocked_bindings({
      a<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
      b<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
      expect_identical(b,a)
      expect_length(b$tables,2L)
      expect_equal(scans,2L)
      expect_equal(members,2L)
    },read_full_table=function(...) {scans<<-scans+1L;scan(...)},
      read_member=function(path,member,...) {if(grepl("[.](csv|tsv|txt)$",member))members<<-members+1L;read(path,member,...)},.package="ecodata")
  }
})

test_that("successful members are reused even when a sibling member is unreadable", {
  repo<-run_prep_scope(new_test_repo())
  f<-full_fixture(repo,plain_zip_fixture(list("good.csv"="id,value\n1,2\n","bad.csv"=as.raw(c(0,0)))))
  scans<-0L;scan<-read_full_table;good_reads<-0L;read<-read_member
  testthat::with_mocked_bindings({
    a<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    b<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    expect_identical(b,a)
    expect_equal(b$tables[[1]]$status,"complete")
    expect_equal(b$tables[[2]]$status,"unreadable")
    expect_equal(scans,3L) # One successful scan and two independent failed retries.
    expect_equal(good_reads,1L)
  },read_full_table=function(...) {scans<<-scans+1L;scan(...)},
    read_member=function(path,member,...) {if(member=="good.csv")good_reads<<-good_reads+1L;read(path,member,...)},.package="ecodata")
})

test_that("transient failures retry while cached hits still observe cancellation", {
  repo<-run_prep_scope(new_test_repo());f<-full_fixture(repo,write_fixture())
  scans<-0L;scan<-read_full_table
  testthat::with_mocked_bindings({
    a<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    b<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    c<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    expect_equal(a$tables[[1]]$status,"unreadable")
    expect_equal(b$tables[[1]]$status,"complete")
    expect_identical(c,b)
    expect_equal(scans,2L)
    stopped<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id,cancelled=function()TRUE)
    expect_equal(stopped$tables[[1]]$status,"cancelled")
  },read_full_table=function(...) {scans<<-scans+1L;if(scans==1L)stop("Transient read failure");scan(...)},.package="ecodata")
})

test_that("a cancelled cache miss leaves the next read free to complete", {
  repo<-run_prep_scope(new_test_repo());f<-full_fixture(repo,write_fixture())
  checks<-0L
  a<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id,cancelled=function(){checks<<-checks+1L;checks>=3L})
  expect_equal(a$tables[[1]]$status,"cancelled")
  expect_length(ls(repo$table_preparation_cache),0L)
  b<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
  c<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
  expect_equal(b$tables[[1]]$status,"complete")
  expect_identical(c,b)
  expect_length(ls(repo$table_preparation_cache),1L)
})

test_that("descriptor ZIP successes reuse data while malformed siblings retry", {
  repo<-run_prep_scope(new_test_repo())
  f<-full_fixture(repo,full_archive(extension="coreid,value\n\"unclosed"))
  scans<-0L;scan<-read_full_table;reads<-0L;read<-read_member
  testthat::with_mocked_bindings({
    a<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    b<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    expect_identical(b,a)
    expect_equal(b$tables[[1]]$status,"complete")
    expect_equal(b$tables[[2]]$status,"unreadable")
    expect_equal(scans,3L)
    expect_equal(reads,1L)
  },read_full_table=function(...) {scans<<-scans+1L;scan(...)},
    read_member=function(path,member,...) {if(member=="core.csv")reads<<-reads+1L;read(path,member,...)},.package="ecodata")
})

test_that("a family failure after preparation does not suppress successful siblings", {
  repo<-new_test_repo();f<-full_fixture(repo,full_archive())
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","family-cache-failure",0L,families=c("structure","duplicates"))
  family<-run_structure_family;scans<-0L;scan<-read_full_table
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op$operation_id,"cache-worker")},
    run_structure_family=function(...) {family(...);stop("Injected failure after preparing tables")},
    read_full_table=function(...) {scans<<-scans+1L;scan(...)},.package="ecodata")
  result<-get_validation_result(repo,op$operation_id)
  expect_equal(result$families$structure$status,"failed")
  expect_true(result$families$duplicates$status%in%c("completed","completed_with_limitations"))
  expect_length(result$families$duplicates$mappings,2L)
  expect_equal(scans,2L)
})

test_that("integrity failure evicts a resource and restored bytes are reparsed", {
  repo<-run_prep_scope(new_test_repo());text<-"id,value\n1,2\n"
  f<-full_fixture(repo,write_fixture(text));path<-get_input(repo,f$v$version_id)$resources$owned_path
  scans<-0L;scan<-read_full_table
  testthat::with_mocked_bindings({
    a<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    writeBin(charToRaw("tampered"),path)
    b<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    expect_equal(b$tables[[1]]$status,"unreadable")
    expect_false(b$resources[[1]]$integrity_ok)
    expect_length(ls(repo$table_preparation_cache),0L)
    writeBin(charToRaw(text),path)
    c<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    d<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    expect_identical(c,a);expect_identical(d,a)
    expect_equal(scans,2L)
  },read_full_table=function(...) {scans<<-scans+1L;scan(...)},.package="ecodata")
})

test_that("tampering during a cache fill cannot leave reusable unverified data", {
  repo<-run_prep_scope(new_test_repo());text<-"id,value\n1,2\n"
  f<-full_fixture(repo,write_fixture(text));path<-get_input(repo,f$v$version_id)$resources$owned_path
  verify<-verify_input;calls<-0L
  testthat::with_mocked_bindings({
    x<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
    expect_equal(x$tables[[1]]$status,"unreadable")
    expect_length(ls(repo$table_preparation_cache),0L)
  },verify_input=function(...) {calls<<-calls+1L;if(calls==2L)writeBin(charToRaw("tampered"),path);verify(...)},.package="ecodata")
})

test_that("cancellation between families still discards all scientific rows", {
  repo<-new_test_repo();f<-full_fixture(repo,full_archive())
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","cache-cancel",0L,families=c("structure","duplicates"))
  family<-run_structure_family
  testthat::with_mocked_bindings({execute_validation_run(repo$root,op$operation_id,"cache-worker")},
    run_structure_family=function(repo,frozen,...) {result<-family(repo,frozen,...);cancel_validation_run(repo,op$operation_id,"tester");result},.package="ecodata")
  expect_equal(get_validation_run(repo,op$operation_id)$status,"cancelled")
  expect_equal(query_validation_details(repo,op$operation_id,"findings")$total,0)
  expect_equal(DBI::dbGetQuery(repo$con,"SELECT count(*) AS n FROM validation_rows")$n,0)
})
