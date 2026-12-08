wide_data <- function() data.frame(id=letters[1:6],date=rep("2020",6),place=rep("A",6),
  replica=c("I","I","II","I","I","I"),unit=c("counts","counts","counts","counts","density","counts"),
  x=rep("12",6),y=rep("41",6),TaxonA=c("0","0","0","1","0",""),TaxonB=rep("2",6),check.names=FALSE)
wide_comparison <- function() list(profile="abundance",layout="wide",replica_presence="columns",
  coordinate_type="projected",constant_crs="Gauss Boaga",constant_unit="",assess_conflicts=TRUE,
  columns=list(date=1L,location=2L,replica=3L,unit=4L,easting=5L,northing=6L,values=c(7L,8L)))
wide_fixture <- function(repo) {
  path<-tempfile(fileext=".csv");utils::write.table(wide_data(),path,sep=",",quote=TRUE,row.names=FALSE,na="")
  f<-full_fixture(repo,path);r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="duplicate_check")
  d<-wide_comparison();d$table_id<-r$preparation$tables[[1]]$table_id;d$record_id_columns<-0L
  cfg<-save_scientific_duplicate_declarations(repo,r,list(d),"tester",TRUE)
  list(v=f$v,cfg=cfg)
}
