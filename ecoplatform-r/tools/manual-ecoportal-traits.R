# Supplied dataset, isolated repository, intentionally empty EcoPortal key.
.libPaths(c(Sys.getenv("ECODATA_R_LIBRARY"),.libPaths()))
Sys.setenv(ECOPORTAL_API_KEY="")
pkgload::load_all(Sys.getenv("ECODATA_DEMO_SOURCE","."),quiet=TRUE)
workspace<-normalizePath("../../..",winslash="/")
out<-file.path(workspace,"output","ecoportal-traits-flow")
dir.create(out,recursive=TRUE,showWarnings=FALSE)
port<-as.integer(Sys.getenv("ECODATA_DEMO_PORT","8917"))
source<-file.path(workspace,"data_examples","Abundance_and_biomass_fluxes_MDI_2016_2023_ERROR.txt")
before<-digest::digest(file=source,algo="sha256")
runtime<-file.path(Sys.getenv("TEMP"),paste0("ecodata-traits-flow-",format(Sys.time(),"%Y%m%d-%H%M%S")))
repo<-open_repository(runtime)
v<-register_input(source,list(title="TRAITS_THES lifeStage flow"),repo)
parser<-ecodata:::default_parser(basename(source));parser$delimiter<-";"
cfg<-save_configuration(repo,v$version_id,parsers=stats::setNames(list(parser),v$resource_ids[[1]]),actor_id="traits-demo")
request<-prepare_date_information(repo,v$version_id,cfg$config_id,families="categories")
t<-request$preparation$tables[[1]];position<-13L
stopifnot(ecodata:::column_contract(t$schema,position)$original_header=="lifeStage")
draft<-list(config_id=cfg$config_id,config_hash=cfg$context_hash,workspace_revision=0L,
  preparation=request$preparation,declarations=list(list(table_id=t$table_id,position=position,
    mode="controlled",acronym="TRAITS_THES",scope="life_stage",consistency=as.list(c("case","whitespace","similar_labels")))))
metadata<-ecodata:::category_draft_metadata(repo,cfg,draft,"traits-demo")
cfg<-save_configuration(repo,v$version_id,parsers=cfg$parsers,metadata=metadata,schema=cfg$schema,
  expected_revision=cfg$revision,actor_id="traits-demo")
selection<-ecodata:::category_mappings(cfg)[[1]]$vocabulary
stopifnot(selection$acronym=="TRAITS_THES",selection$scope=="life_stage",selection$status=="not_configured")
op<-submit_validation_run(repo,v$version_id,cfg$config_id,"traits-demo","traits-empty-key",families="categories")
start_validation_worker(repo,op$operation_id)
deadline<-Sys.time()+120
repeat {
  refresh_validation_workers(repo);run<-get_validation_run(repo,op$operation_id)
  if(!run$status%in%c("queued","running"))break
  if(Sys.time()>deadline)stop("Demo worker timed out")
  Sys.sleep(0.1)
}
stopifnot(run$status=="completed_with_limitations",verify_input(repo,v$version_id)$ok,
  identical(before,digest::digest(file=source,algo="sha256")))
summary<-get_validation_summary(repo,op$operation_id)
stopifnot(summary$mappings[[1]]$summary$counts$not_assessed==2082)
records<-query_validation_details(repo,op$operation_id,"categories",page_size=200)$records
issues<-query_results_issues(repo,op$operation_id,"categories",page_size=200)$records
data_issues<-Filter(function(e)!identical(e$record$rule_id,"CAT-03"),issues)
notices<-Filter(function(e)identical(e$record$rule_id,"CAT-03"),issues)
stopifnot(length(data_issues)==3L,length(notices)==1L)
for(row in c(6L,8L,20L))stopifnot(any(vapply(data_issues,function(e)row%in%unlist(e$record$row_numbers),logical(1))))
frame<-do.call(rbind,lapply(records,function(r)ecodata:::category_inventory_record(r,basename(source))))
write.csv(frame,file.path(out,"lifeStage-inventory.csv"),row.names=FALSE,fileEncoding="UTF-8")
html<-shiny::tags$html(shiny::tags$head(shiny::tags$meta(charset="utf-8"),shiny::tags$title("TRAITS_THES lifeStage results"),
  shiny::tags$style("body{font-family:system-ui;margin:32px;color:#18362e}table{border-collapse:collapse;width:100%;margin:16px 0}td,th{padding:10px;border-bottom:1px solid #d5e0dc;text-align:left;vertical-align:top}pre{white-space:pre-wrap;overflow-wrap:anywhere}.issue-severity,.issue-check-name,.issue-source,.issue-value-label{display:block;font-size:12px;color:#5a6c64}.issue-comparison{border-top:1px dashed #d5e0dc;padding-top:10px;margin-top:12px}")),
  shiny::tags$body(shiny::h1("TRAITS_THES: lifeStage"),
    shiny::p("API key empty. Requested scope: life-stage concepts only; exact concept selection remains pending verification."),
    shiny::p("Membership unassessed for 2,082 rows. Three value-level consistency findings; one separate connection/assessment notice."),
    ecodata:::category_summary_ui(summary),shiny::h2("Consistency findings"),
    ecodata:::results_issue_table(data_issues,run,summary),shiny::h2("Assessment notice"),
    ecodata:::results_issue_table(notices,run,summary)))
writeLines(enc2utf8(as.character(html)),file.path(out,"traits-results.html"),useBytes=TRUE)
writeLines(jsonlite::toJSON(list(runtime=runtime,operation_id=op$operation_id,config_id=cfg$config_id,
  version_id=v$version_id,port=port),auto_unbox=TRUE,pretty=TRUE),file.path(out,"demo-context.json"))
close_repository(repo)
repo<-open_repository(runtime)
stopifnot(identical(query_validation_details(repo,op$operation_id,"categories",page_size=200)$records,records))
close_repository(repo)
cat("Status:",run$status,"\nVocabulary:",selection$acronym,"\nScope:",selection$scope,
  "\nMembership:",selection$status,"\nValue findings:",length(data_issues),"\nConnection notices:",length(notices),
  "\nReport:",file.path(out,"traits-results.html"),"\nRuntime:",runtime,"\n")
if("--serve"%in%commandArgs(TRUE))shiny::runApp(run_app(runtime),host="127.0.0.1",port=port,launch.browser=FALSE)
