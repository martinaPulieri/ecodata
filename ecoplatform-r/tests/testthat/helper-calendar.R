calendar_fixture<-function(repo,text="date\n30/02/2020\n29/02/2020\n2020-02-29\n\nNA\n",pattern="dmy-slash",columns=c(value=0)) {
  f<-full_fixture(repo,write_fixture(text));r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  f$cfg<-save_date_declarations(repo,r,list(list(table_id=r$preparation$tables[[1]]$table_id,
    columns=columns,pattern_id=pattern)),"tester");f
}
calendar_run<-function(repo,f,key="calendar-saved",...) {
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester",key,families="dates",...)
  execute_validation_run(repo$root,op$operation_id,paste0(key,"-worker"));op$operation_id
}
