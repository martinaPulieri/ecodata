# Real pinned reference acceptance over synthetic observations only.
# Usage: Rscript --vanilla tools/manual-geographic-consistency.R <reference-root>
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
args<-commandArgs(trailingOnly=TRUE)
if(length(args)!=1L)stop("Supply the explicit managed local reference root")
ref<-load_geographic_reference(args[[1]])
stopifnot(all(unlist(ref$available)))
root<-tempfile("ecodata-geography-acceptance-");repo<-open_repository(root)
source<-file.path(root,"tmp","geography.csv")
writeBin(charToRaw(paste0("lat,lon,code,habitat,uncertainty\n",
  "43.7,11.2,IT,land,100\n43.7,11.2,IT,sea,100\n",
  "0,-30,IT,sea,100\n-1,33,,land,100\n",
  "43.7,11.2,IT,land,0\n0,180,,sea,100\n90,0,,sea,100\n")),source)
v<-register_input(source,list(title="Synthetic geography against pinned references"),repo)
cfg<-save_configuration(repo,v$version_id,actor_id="synthetic-reviewer")
request<-prepare_geographic_information(repo,v$version_id,cfg$config_id)
cfg<-save_geographic_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
  group_id="sampling",columns=c(latitude=0,longitude=1,country_code=2,environment=3,uncertainty=4),
  crs=list(mode="table",value="EPSG:4326",evidence="Synthetic WGS 84 coordinates"),
  environment_values=list(marine="sea",terrestrial="land"),country_context="current",
  evidence="Synthetic geographic mapping")),"synthetic-reviewer",TRUE)
before<-list_configurations(repo,v$version_id)
out<-run_geographic_consistency(repo,v$version_id,cfg$config_id,reference=ref)
rows<-out$groups[[1]]$rows
observed<-data.frame(row=seq_along(rows),country=vapply(rows,function(r)r$checks[["GEO-06"]]$reason,character(1)),
  environment=vapply(rows,function(r)r$checks[["GEO-07"]]$reason,character(1)))
print(observed)
stopifnot(length(rows)==7L,
  rows[[1]]$checks[["GEO-06"]]$outcome=="pass",
  rows[[1]]$checks[["GEO-07"]]$outcome=="pass",
  rows[[2]]$checks[["GEO-07"]]$severity=="warning",
  rows[[3]]$checks[["GEO-06"]]$outcome=="not_applicable",
  rows[[3]]$checks[["GEO-07"]]$outcome=="pass",
  rows[[4]]$checks[["GEO-07"]]$outcome=="uncertain",
  rows[[5]]$checks[["GEO-08"]]$severity=="warning",
  rows[[5]]$checks[["GEO-06"]]$outcome=="not_evaluated",
  rows[[6]]$checks[["GEO-07"]]$outcome=="pass",
  rows[[7]]$checks[["GEO-07"]]$outcome=="pass",
  all(vapply(out$groups[[1]]$summary$rules,function(c)sum(unlist(c))==7L,logical(1))),
  verify_input(repo,v$version_id)$ok,nrow(list_operations(repo))==0L,
  identical(before,list_configurations(repo,v$version_id)),!length(geographic_reference_files_ok(ref)))
close_repository(repo);repo<-open_repository(root)
stopifnot(identical(out,run_geographic_consistency(repo,v$version_id,cfg$config_id,reference=ref)))
close_repository(repo)
cat("PASS: seven independently specified geographic cases, reconciled totals, source/reference integrity, no result writes and reproducible restart\n")
cat("Reference:",ref$manifest$reference_id,ref$manifest$reference_hash,"\n")
