extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(strsplit(extra,.Platform$path.sep,fixed=TRUE)[[1]],.libPaths()))
pkgload::load_all(".",quiet=TRUE)
filter<-Sys.getenv("ECODATA_TEST_FILTER","taxonomy")
manifest<-Sys.getenv("ECODATA_TEST_MANIFEST")
if(nzchar(manifest)){
  selection<-jsonlite::fromJSON(manifest,simplifyVector=FALSE)$shards[[as.integer(Sys.getenv("ECODATA_TEST_SHARD"))]]
  filter<-paste0("^(",paste(unlist(selection),collapse="|"),")$")
  cat("Selected contexts:",length(selection),"\n")
}
r<-testthat::test_dir("tests/testthat",filter=filter,reporter="summary",stop_on_failure=FALSE)
counts<-colSums(as.data.frame(r)[,c("passed","failed","error","warning","skipped")])
print(counts)
if(sum(counts[c("failed","error","warning")]))quit(status=1)
