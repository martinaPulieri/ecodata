# Launch a fresh review workspace; original files and existing runtimes are untouched.
# Usage: Rscript --vanilla tools/manual-datum-interface.R <csv-path> [port]
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
args<-commandArgs(trailingOnly=TRUE)
if(!length(args))stop("Supply a local CSV for review")
root<-tempfile("ecodata-datum-review-")
repo<-open_repository(root)
v<-register_input(args[[1]],list(title="Geodetic Datum interface review"),repo)
cfg<-save_configuration(repo,v$version_id,actor_id="interface-reviewer")
parsers<-cfg$parsers
for(id in names(parsers))parsers[[id]]$decimal_mark<-","
cfg<-save_configuration(repo,v$version_id,parsers=parsers,expected_revision=cfg$revision,actor_id="interface-reviewer")
stopifnot(verify_input(repo,v$version_id)$ok)
cat("Review runtime:",root,"\nSource version:",v$version_id,"\n")
close_repository(repo)
port<-if(length(args)>1L)as.integer(args[[2]]) else 8792L
shiny::runApp(run_app(root),host="127.0.0.1",port=port,launch.browser=FALSE)
