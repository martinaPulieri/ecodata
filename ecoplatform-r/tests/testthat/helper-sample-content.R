sample_data <- function() {
  x<-wide_data();x$unused<-rep("",nrow(x));x$note<-rep("survey",nrow(x));x
}
sample_comparison <- function(){
  d<-wide_comparison();d$content_mode<-"all_remaining";d$record_id_columns<-0L;d$columns$values<-NULL;d
}
sample_fixture <- function(repo){
  path<-tempfile(fileext=".csv");utils::write.table(sample_data(),path,sep=",",quote=TRUE,row.names=FALSE)
  f<-full_fixture(repo,path);r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="duplicate_check")
  d<-sample_comparison();d$table_id<-r$preparation$tables[[1]]$table_id
  cfg<-save_scientific_duplicate_declarations(repo,r,list(d),"tester",TRUE)
  list(v=f$v,cfg=cfg)
}
