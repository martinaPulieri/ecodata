# Synthetic demonstration; no research sources or existing runtime are changed.
# Run from ecoplatform-r/: Rscript --vanilla tools/manual-categories.R [--serve]
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
out<-normalizePath(file.path("..","..","..","output"),winslash="/",mustWork=TRUE)
out<-file.path(out,"categorical-validation");dir.create(out,recursive=TRUE,showWarnings=FALSE)
runtime<-file.path(Sys.getenv("TEMP"),paste0("ecodata-categories-demo-",format(Sys.time(),"%Y%m%d-%H%M%S")))
repo<-open_repository(runtime)
source<-file.path(out,"categorical-example.csv")
writeBin(charToRaw(paste0("id,habitat,siteCode\n",
  "1,marine,01\n2,marine,01\n3,Marine,1\n4,marine ,01\n5, MARINE ,02\n",
  "6,marien,02\n7,terrestrial,03\n8,,03\n9,   ,03\n")),source)
dictionary_path<-file.path(out,"habitat-dictionary.txt")
writeLines(c("marine","terrestrial"),dictionary_path,useBytes=TRUE)
v<-register_input(source,list(title="Categorical validation demonstration (synthetic)"),repo)
cfg<-save_configuration(repo,v$version_id,actor_id="categorical-demo")
t<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
d<-ecodata:::category_dictionary_file(dictionary_path,"Synthetic habitat protocol v1")
cfg<-save_category_information(repo,v$version_id,list(new_category_mapping(t,1,d),new_category_mapping(t,2)),cfg$revision,"categorical-demo")
op<-submit_validation_run(repo,v$version_id,cfg$config_id,"categorical-demo","categorical-demo-run",families="categories")
start_validation_worker(repo,op$operation_id)
deadline<-Sys.time()+120
repeat {
  refresh_validation_workers(repo);run<-get_validation_run(repo,op$operation_id)
  if(!run$status%in%c("queued","running"))break
  if(Sys.time()>deadline)stop("Demo worker timed out")
  Sys.sleep(0.1)
}
stopifnot(run$status=="completed",verify_input(repo,v$version_id)$ok)
saved<-query_validation_details(repo,op$operation_id,"categories",page_size=200)
summary<-get_validation_summary(repo,op$operation_id)
frames<-lapply(saved$records,function(r)ecodata:::category_inventory_record(r,"categorical-example.csv"))
frame<-do.call(rbind,frames)
write.csv(frame,file.path(out,"saved-category-inventory.csv"),row.names=FALSE,fileEncoding="UTF-8")
table_html<-function(df)shiny::tags$table(shiny::tags$thead(shiny::tags$tr(lapply(names(df),shiny::tags$th))),
  shiny::tags$tbody(lapply(seq_len(nrow(df)),function(i)shiny::tags$tr(lapply(df[i,,drop=FALSE],function(x)shiny::tags$td(as.character(x)))))))
report<-shiny::tags$html(shiny::tags$head(shiny::tags$meta(charset="utf-8"),shiny::tags$title("Categorical validation — saved demonstration"),
  shiny::tags$style("body{font-family:system-ui;margin:36px;color:#18362e}table{border-collapse:collapse;font-size:14px;width:100%;margin:24px 0}td,th{border-bottom:1px solid #d5e0dc;padding:10px;text-align:left;vertical-align:top}th{background:#edf4f1}pre{white-space:pre-wrap}h1{font-size:30px}")),
  shiny::tags$body(shiny::tags$h1("Categorical validation: saved results"),
    shiny::tags$p("Synthetic example, assessed through the actual background worker. Original values remain unchanged."),
    shiny::tags$p(paste("Run:",op$operation_id,"—",run$status)),
    ecodata:::category_summary_ui(summary),shiny::tags$h2("Saved category inventory"),table_html(frame)))
writeLines(enc2utf8(as.character(report)),file.path(out,"categorical-results.html"),useBytes=TRUE)
writeLines(jsonlite::toJSON(list(runtime=runtime,operation_id=op$operation_id,config_id=cfg$config_id,
  version_id=v$version_id,port=8899L),auto_unbox=TRUE,pretty=TRUE),file.path(out,"demo-context.json"))
close_repository(repo)
# Verify saved retrieval after reopening, independently of the worker session.
repo<-open_repository(runtime)
stopifnot(identical(query_validation_details(repo,op$operation_id,"categories",page_size=200)$records,saved$records))
close_repository(repo)
print(frame[,c("Field","Original","Count","Classification")],row.names=FALSE)
cat("\nSaved report:",file.path(out,"categorical-results.html"),"\nRuntime:",runtime,"\n")
if("--serve"%in%commandArgs(TRUE))shiny::runApp(run_app(runtime),host="127.0.0.1",port=8899L,launch.browser=FALSE)
