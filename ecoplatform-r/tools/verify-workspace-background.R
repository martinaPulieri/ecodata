# Exact submission/results comparison through real child-owned connections.
# Run from package source: Rscript --vanilla tools/verify-workspace-background.R <evidence-directory>
.libPaths(c(Sys.getenv("ECODATA_R_LIBRARY"),.libPaths()))
pkgload::load_all(".",quiet=TRUE)
args<-commandArgs(trailingOnly=TRUE);stopifnot(length(args)==1L)
destination<-normalizePath(args[[1]],winslash="/",mustWork=FALSE)
dir.create(destination,recursive=TRUE,showWarnings=FALSE)
for(file in list.files("tests/testthat",pattern="^helper.*[.]R$",full.names=TRUE))source(file)
package_path<-normalizePath(".",winslash="/")
clone_source<-function(repo){
  root<-tempfile("background-comparison-");dir.create(file.path(root,"database"),recursive=TRUE)
  stopifnot(file.copy(file.path(repo$root,"inputs"),root,recursive=TRUE))
  backup_repository(repo,file.path(root,"database","history.sqlite"));root
}
child_run<-function(root,request,legacy){
  callr::r(function(path,root,request,legacy){
    pkgload::load_all(path,quiet=TRUE)
    ns<-asNamespace("ecodata");old<-new.env(parent=ns)
    sys.source(file.path(path,"tests/fixtures/workspace-reference/submission.R"),old)
    count<-0L
    # Only nondeterministic provenance is fixed; rules, checks and all source
    # values remain real. The two cloned requests retain identical base IDs.
    make_id<-function(repo,prefix){count<<-count+1L;paste0(prefix,"_comparison_",count)}
    run<-function(){
      receipt<-tempfile();on.exit(unlink(receipt))
      get("execute_workspace_task",ns)(root,"submit",request,receipt,"comparison-worker")
    }
    testthat::with_mocked_bindings(run(),
      prepare_workspace_submission=if(legacy)old$reference_workspace_submission else get("prepare_workspace_submission",ns),
      new_id=make_id,utc_now=function()"2026-12-11T00:00:00.000000Z",.package="ecodata")
  },args=list(package_path,root,request,legacy),libpath=.libPaths(),user_profile=FALSE,system_profile=FALSE,
    env=c(callr::rcmd_safe_env(),LANG="en_US.UTF-8",LC_ALL=if(.Platform$OS.type=="windows")"English_United States.utf8" else "C.UTF-8"))
}
compare<-function(label,text=NULL,build=NULL,drafts=NULL,families=c("structure","duplicates")){
  only<-Sys.getenv("PERF_COMPARISON_ONLY","")
  if(nzchar(only)&&!identical(label,only))return(NULL)
  repo<-open_repository(tempfile("background-fixture-"));on.exit(close_repository(repo))
  f<-if(is.null(build))full_fixture(repo,write_fixture(enc2utf8(text))) else build(repo)
  information<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,0L,families=families)
  tables<-Filter(function(t)t$resource_id==f$v$resource_ids[[1]],information$preparation$tables)
  request<-list(context=list(version_id=f$v$version_id,resource_id=f$v$resource_ids[[1]],config=f$cfg,workspace_revision=0L),
    actor="tester",families=families,information=information,tables=tables,declarations=list(),
    geography=list(declarations=list(),replace_table_ids=character(),ready=FALSE),
    replacement_tables=if("dates"%in%families)vapply(Filter(function(t)t$status=="complete",tables),`[[`,character(1),"table_id") else character(),
    submission_id=paste0("comparison-",label))
  if(!is.null(f$reference))request$reference_root<-f$reference$root
  if(!is.null(drafts))request<-drafts(request)
  a<-clone_source(repo);b<-clone_source(repo)
  before<-child_run(a,request,TRUE);after<-child_run(b,request,FALSE)
  stopifnot(identical(before,after))
  ra<-open_repository(a);rb<-open_repository(b)
  on.exit({close_repository(ra);close_repository(rb)},add=TRUE)
  id<-after$operation$operation_id
  stopifnot(identical(get_validation_result(ra,id),get_validation_result(rb,id)))
  for(table in c("validation_mappings","validation_rows","validation_checks","validation_findings","validation_finding_targets")){
    query<-paste("SELECT * FROM",table,"ORDER BY rowid")
    stopifnot(identical(DBI::dbGetQuery(ra$con,query),DBI::dbGetQuery(rb$con,query)))
  }
  cat("Identical saved configuration, scientific payload and five result tables:",label,"\n")
  list(label=label,status=get_validation_run(rb,id)$status)
}
results<-list()
results$csv<-compare("quoted CSV",'id,id,value\n001,001,"a,b"\n001,001,"a,b"\n002,002,"line\nbreak É NA"\n')
results$zip<-compare("declared ZIP",build=function(repo)full_fixture(repo,full_archive()),families=c("linkage","dates","structure","duplicates"))
results$plain<-compare("approved plain ZIP",build=function(repo){
  f<-full_fixture(repo,plain_zip_fixture())
  for(member in c("Occurrence.tsv","MeasurementOrFact.tsv"))f$cfg<-approve_zip_settings(repo,f$v$version_id,f$cfg$config_id,member)
  f
})
results$malformed<-compare("malformed CSV","id,value\n1,2,extra\n")
results$dates<-compare("saved date selections","date,value\n2020-02-29,NA\n2020-02-30,\n",families=c("dates","structure"),drafts=function(r){
  r$declarations<-list(list(table_id=r$tables[[1]]$table_id,columns=c(value=0),pattern_id="ymd-dash"));r
})
results$units<-compare("unit draft submission","value,unit\n1,mm\n2,unknown_scale_938\n",families=c("units","structure"),drafts=function(r){
  t<-r$tables[[1]];m<-new_unit_source_mapping(t,0,list(kind="column",position=1),confirmation=unit_confirm())
  r$unit_draft<-list(config_id=r$context$config$config_id,config_hash=r$context$config$context_hash,
    preparation=r$information$preparation,workspace_revision=0L,mappings=list(m),replace_table_ids=t$table_id);r
})
results$categories<-compare("category draft submission","habitat\nmarine\n Marine \n",families=c("categories","structure"),drafts=function(r){
  t<-r$tables[[1]]
  r$category_draft<-list(config_id=r$context$config$config_id,config_hash=r$context$config$context_hash,
    preparation=r$information$preparation,workspace_revision=0L,
    declarations=list(list(table_id=t$table_id,position=0,mode="none")));r
})
results$geography<-compare("saved geographic mappings",build=function(repo){
  f<-geography_execution_fixture(repo);f$reference<-geography_reference_fixture()
  stopifnot(file.copy(f$reference$path,file.path(f$reference$root,"geographic-reference-manifest.json")))
  f
},families=c("geography","structure"))
saveRDS(results,file.path(destination,"equivalence.rds"))
cat("All background submission comparisons passed.\n")
