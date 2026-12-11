test_that("explicit mapping-ID replacement stays within the reviewed source tables",{
  repo<-new_test_repo()
  v<-register_input(c(write_fixture("length_mm\n1\n"),write_fixture("length_mm\n2\n")),list(),repo)
  cfg<-make_config(repo,v$version_id);prep<-read_validation_tables(repo,v$version_id,cfg$config_id)
  maps<-lapply(prep$tables,function(t)new_unit_source_mapping(t,0,list(kind="header",expression="mm"),
    confirmation=unit_confirm(),mapping_id="length"))
  saved<-save_unit_information(repo,v$version_id,maps,1,"tester")
  revised<-save_unit_information(repo,v$version_id,list(maps[[1]]),saved$revision,"tester",replace_mapping_ids="length")
  expect_length(unit_source_mappings(revised),2)
  expect_setequal(vapply(unit_source_mappings(revised),function(m)m$table$resource_id,character(1)),v$resource_ids)
})
