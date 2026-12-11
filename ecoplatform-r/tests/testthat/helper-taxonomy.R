taxonomy_execution_fixture <- function(text, mode="values", positions=0L, ...) {
  repo<-open_repository(tempfile("taxonomy-test-"));withr::defer(close_repository(repo),envir=parent.frame())
  f<-full_fixture(repo,write_fixture(text));prep<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
  x<-list(repo=repo,f=f,table=prep$tables[[1]])
  m<-new_taxonomy_mapping(x$table,"names",mode,positions,confirmed=TRUE,...)
  metadata<-x$f$cfg$metadata;metadata$taxonomy_information<-list(mappings=list(m))
  x$cfg<-save_configuration(x$repo,x$f$v$version_id,parsers=x$f$cfg$parsers,
    metadata=metadata,schema=x$f$cfg$schema,expected_revision=1L,actor_id="tester")
  x
}
taxonomy_execute <- function(x,key="taxonomy",families="taxonomy",budget=100000L) {
  op<-submit_validation_run(x$repo,x$f$v$version_id,x$cfg$config_id,"tester",key,
    families=families,max_output_rows=budget)
  execute_validation_run(x$repo$root,op$operation_id,paste0(key,"-worker"))
  result<-get_validation_result(x$repo,op$operation_id)
  if(is.null(result))stop(utils::tail(get_validation_run(x$repo,op$operation_id)$events$reason,1))
  if(identical(result$families$taxonomy$status,"failed"))stop(result$families$taxonomy$error)
  op$operation_id
}
