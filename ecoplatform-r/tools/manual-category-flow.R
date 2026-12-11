# Synthetic approved-flow demonstration. Run from ecoplatform-r/ with --serve.
.libPaths(c(Sys.getenv("ECODATA_R_LIBRARY"),.libPaths()))
Sys.setenv(ECOPORTAL_API_KEY="")
pkgload::load_all(Sys.getenv("ECODATA_DEMO_SOURCE","."),quiet=TRUE)
out<-file.path(normalizePath("../../..",winslash="/"),"output","categorical-flow")
dir.create(out,recursive=TRUE,showWarnings=FALSE)
runtime<-file.path(Sys.getenv("TEMP"),paste0("ecodata-category-flow-",format(Sys.time(),"%Y%m%d-%H%M%S")))
repo<-open_repository(runtime)
source<-file.path(out,"categorical-example.csv")
writeBin(charToRaw(paste0("id,habitat,siteCode\n",
  "1,marine,01\n2,marine,01\n3,Marine,1\n4,marine ,01\n5, MARINE ,02\n",
  "6,marien,02\n7,terrestrial,03\n8,,03\n9,   ,03\n")),source)
v<-register_input(source,list(title="Approved categorical flow (synthetic)"),repo)
cfg<-save_configuration(repo,v$version_id,actor_id="categorical-demo")
run_flow<-function(cfg,mode,columns,key){
  request<-prepare_date_information(repo,v$version_id,cfg$config_id,families="categories")
  table<-request$tables[[1]]
  # Preparation tables live in the source-bound read contract.
  if(is.null(table))table<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
  draft<-list(config_id=cfg$config_id,config_hash=cfg$context_hash,workspace_revision=0L,
    preparation=request$preparation,declarations=lapply(columns,function(pos)
      list(table_id=table$table_id,position=pos,mode=mode,acronym="")))
  metadata<-ecodata:::category_draft_metadata(repo,cfg,draft,"categorical-demo")
  saved_cfg<-save_configuration(repo,v$version_id,parsers=cfg$parsers,metadata=metadata,
    schema=cfg$schema,expected_revision=cfg$revision,actor_id="categorical-demo")
  op<-submit_validation_run(repo,v$version_id,saved_cfg$config_id,"categorical-demo",key,families="categories")
  start_validation_worker(repo,op$operation_id)
  deadline<-Sys.time()+120
  repeat {
    refresh_validation_workers(repo);run<-get_validation_run(repo,op$operation_id)
    if(!run$status%in%c("queued","running"))break
    if(Sys.time()>deadline)stop("Demo worker timed out")
    Sys.sleep(0.1)
  }
  stopifnot(verify_input(repo,v$version_id)$ok)
  list(cfg=saved_cfg,run=run,id=op$operation_id,
    records=query_validation_details(repo,op$operation_id,"categories",page_size=200)$records,
    summary=get_validation_summary(repo,op$operation_id))
}
inventory<-run_flow(cfg,"none",c(1L,2L),"demo-no-dictionary")
stopifnot(inventory$run$status=="completed")
controlled<-run_flow(inventory$cfg,"controlled",1L,"demo-empty-ecoportal")
stopifnot(controlled$run$status=="completed_with_limitations")
frame<-do.call(rbind,lapply(controlled$records,function(r)
  ecodata:::category_inventory_record(r,"categorical-example.csv")))
write.csv(frame,file.path(out,"saved-category-inventory.csv"),row.names=FALSE,fileEncoding="UTF-8")
table_html<-function(df)shiny::tags$table(shiny::tags$thead(shiny::tags$tr(lapply(names(df),shiny::tags$th))),
  shiny::tags$tbody(lapply(seq_len(nrow(df)),function(i)shiny::tags$tr(lapply(df[i,,drop=FALSE],function(x)shiny::tags$td(as.character(x)))))))
report<-shiny::tags$html(shiny::tags$head(shiny::tags$meta(charset="utf-8"),
  shiny::tags$title("Categorical flow: saved results"),
  shiny::tags$style("body{font-family:system-ui;margin:36px;color:#18362e}table{border-collapse:collapse;font-size:14px;width:100%;margin:24px 0}td,th{border-bottom:1px solid #d5e0dc;padding:10px;text-align:left;vertical-align:top}th{background:#edf4f1}h1{font-size:30px}")),
  shiny::tags$body(shiny::tags$h1("Categorical flow: saved results"),
    shiny::tags$p("Synthetic source; actual saved configurations and background validation. Original values preserved."),
    shiny::tags$p(paste("No dictionary:",inventory$run$status,"— configuration revision",inventory$cfg$revision)),
    shiny::tags$p(paste("Controlled vocabulary, empty EcoPortal key:",controlled$run$status,"— configuration revision",controlled$cfg$revision)),
    ecodata:::category_summary_ui(controlled$summary),shiny::tags$h2("Saved category inventory"),table_html(frame)))
writeLines(enc2utf8(as.character(report)),file.path(out,"categorical-results.html"),useBytes=TRUE)
writeLines(jsonlite::toJSON(list(runtime=runtime,operation_id=controlled$id,config_id=controlled$cfg$config_id,
  version_id=v$version_id,port=8911L),auto_unbox=TRUE,pretty=TRUE),file.path(out,"demo-context.json"))
close_repository(repo)
repo<-open_repository(runtime)
stopifnot(identical(query_validation_details(repo,controlled$id,"categories",page_size=200)$records,controlled$records))
close_repository(repo)
print(frame[,c("Field","Original","Count","Classification")],row.names=FALSE)
cat("\nReport:",file.path(out,"categorical-results.html"),"\nRuntime:",runtime,"\n")
if("--serve"%in%commandArgs(TRUE))shiny::runApp(run_app(runtime),host="127.0.0.1",port=8911L,launch.browser=FALSE)
