test_that("confirmed groups update two archive members in one version and preserve sibling bytes", {
  repo<-new_test_repo()
  path<-plain_zip_fixture(list("a.csv"='id,place\n1," coast "\n',"b.csv"='id,note\n2," sandy "\n',"citation.txt"="Original citation"))
  v<-register_input(path,list(),repo)
  cfg<-make_config(repo,v$version_id)
  for(member in c("a.csv","b.csv")) {
    saved<-approve_zip_settings(repo,v$version_id,cfg$config_id,member)
    cfg<-get_configuration(repo,saved$config_id)
  }
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","guided-archive-source",families="structure")
  execute_validation_run(repo$root,run$operation_id,"test")
  tables<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables
  tables<-Filter(function(t)t$member%in%c("a.csv","b.csv"),tables)
  plans<-lapply(tables,function(t)prepare_whitespace_cleaning(repo,v$version_id,cfg$config_id,t$table_id,1L,run$operation_id))
  applied<-apply_whitespace_cleaning(repo,cleaning_review_batch(plans),"tester","guided-archive-apply")
  output<-get_input(repo,applied$version_id)$resources$owned_path
  source<-get_input(repo,v$version_id)$resources$owned_path
  actual<-read_validation_tables(repo,applied$version_id,applied$config_id)$tables
  actual<-Filter(function(t)t$member%in%c("a.csv","b.csv"),actual)
  expect_identical(actual[[1]]$data[[2]],"coast")
  expect_identical(actual[[2]]$data[[2]],"sandy")
  expect_identical(read_member(output,"citation.txt",1000),read_member(source,"citation.txt",1000))
  expect_equal(nrow(list_inputs(repo)),2L)
  expect_equal(get_input(repo,applied$version_id)$metadata$cleaning$change_count,2L)
})
