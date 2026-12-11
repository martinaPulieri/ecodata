# Reproduce the user's lifeStage example in an isolated repository.
.libPaths(c(Sys.getenv("ECODATA_R_LIBRARY"),.libPaths()))
Sys.setenv(ECOPORTAL_API_KEY="")
port<-as.integer(Sys.getenv("ECODATA_DEMO_PORT","8915"))
pkgload::load_all(Sys.getenv("ECODATA_DEMO_SOURCE","."),quiet=TRUE)
workspace<-normalizePath("../../..",winslash="/")
out<-file.path(workspace,"output","categorical-comparisons")
dir.create(out,recursive=TRUE,showWarnings=FALSE)
source<-file.path(workspace,"data_examples","Abundance_and_biomass_fluxes_MDI_2016_2023_ERROR.txt")
before<-digest::digest(file=source,algo="sha256")
runtime<-file.path(Sys.getenv("TEMP"),paste0("ecodata-category-consistency-",format(Sys.time(),"%Y%m%d-%H%M%S")))
repo<-open_repository(runtime)
v<-register_input(source,list(title="lifeStage consistency review"),repo)
parser<-ecodata:::default_parser(basename(source));parser$delimiter<-";"
cfg<-save_configuration(repo,v$version_id,parsers=stats::setNames(list(parser),v$resource_ids[[1]]),actor_id="consistency-demo")
request<-prepare_date_information(repo,v$version_id,cfg$config_id,families="categories")
t<-request$preparation$tables[[1]]
position<-match("lifeStage",t$schema$original_headers)-1L
if(is.na(position))position<-13L
stopifnot(ecodata:::column_contract(t$schema,position)$original_header=="lifeStage")
draft<-list(config_id=cfg$config_id,config_hash=cfg$context_hash,workspace_revision=0L,
  preparation=request$preparation,declarations=list(list(table_id=t$table_id,position=position,mode="none",acronym="",
    consistency=as.list(c("case","whitespace","similar_labels")))))
metadata<-ecodata:::category_draft_metadata(repo,cfg,draft,"consistency-demo")
cfg<-save_configuration(repo,v$version_id,parsers=cfg$parsers,metadata=metadata,schema=cfg$schema,
  expected_revision=cfg$revision,actor_id="consistency-demo")
op<-submit_validation_run(repo,v$version_id,cfg$config_id,"consistency-demo","lifeStage-consistency",families="categories")
start_validation_worker(repo,op$operation_id)
deadline<-Sys.time()+120
repeat {
  refresh_validation_workers(repo);run<-get_validation_run(repo,op$operation_id)
  if(!run$status%in%c("queued","running"))break
  if(Sys.time()>deadline)stop("Demo worker timed out")
  Sys.sleep(0.1)
}
stopifnot(run$status=="completed",verify_input(repo,v$version_id)$ok,
  identical(before,digest::digest(file=source,algo="sha256")))
summary<-get_validation_summary(repo,op$operation_id)
records<-query_validation_details(repo,op$operation_id,"categories",page_size=200)$records
issues<-query_results_issues(repo,op$operation_id,"categories",page_size=200)$records
stopifnot(length(issues)==3L,
  sum(vapply(issues,function(e)e$severity=="warning",logical(1)))==2L,
  sum(vapply(issues,function(e)e$severity=="information",logical(1)))==1L)
for(row in c(6L,8L,20L))stopifnot(any(vapply(issues,function(e)row%in%unlist(e$record$row_numbers),logical(1))))
frame<-do.call(rbind,lapply(records,function(r)ecodata:::category_inventory_record(r,basename(source))))
write.csv(frame,file.path(out,"lifeStage-inventory.csv"),row.names=FALSE,fileEncoding="UTF-8")
html<-shiny::tags$html(shiny::tags$head(shiny::tags$meta(charset="utf-8"),shiny::tags$title("lifeStage consistency results"),
  shiny::tags$style("body{font-family:system-ui;margin:32px;color:#18362e}table{border-collapse:collapse;width:100%;margin:16px 0}td,th{padding:10px;border-bottom:1px solid #d5e0dc;text-align:left;vertical-align:top}pre{white-space:pre-wrap;overflow-wrap:anywhere}.issue-severity,.issue-check-name{display:block;font-size:12px;color:#5a6c64}.issue-source{font-size:13px}")),
  shiny::tags$body(shiny::h1("lifeStage: No dictionary consistency checks"),
    shiny::p("Saved validation on the supplied 2,082-row dataset. Membership is unassessed. Source values are unchanged."),
    shiny::p("3 findings: 2 warnings and 1 review suggestion. Rows 6, 8 and 20 are flagged; common spellings appear as comparison values, not separate warnings."),
    ecodata:::category_summary_ui(summary),ecodata:::results_issue_table(issues,run,summary)))
writeLines(enc2utf8(as.character(html)),file.path(out,"lifeStage-results.html"),useBytes=TRUE)
writeLines(jsonlite::toJSON(list(runtime=runtime,operation_id=op$operation_id,config_id=cfg$config_id,
  version_id=v$version_id,port=port),auto_unbox=TRUE,pretty=TRUE),file.path(out,"demo-context.json"))
close_repository(repo)
repo<-open_repository(runtime)
stopifnot(identical(query_validation_details(repo,op$operation_id,"categories",page_size=200)$records,records))
close_repository(repo)
cat("Status:",run$status,"\nRows:",sum(frame$Count),"\n")
print(frame[!frame$Classification%in%c("Membership not assessed","Comparison value"),c("Original","Count","Classification","Example source rows","Comparison labels","Comparison counts")],row.names=FALSE)
cat("Report:",file.path(out,"lifeStage-results.html"),"\nRuntime:",runtime,"\n")
if("--serve"%in%commandArgs(TRUE))shiny::runApp(run_app(runtime),host="127.0.0.1",port=port,launch.browser=FALSE)
