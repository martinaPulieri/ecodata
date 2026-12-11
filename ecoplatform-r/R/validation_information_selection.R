# Source reading is shared; format inference and relationship assessment are
# independent capabilities. UI selection never silently requests either one.
validation_information_section <- function(input,current_context,families) {
  mounted<-shiny::reactiveVal(NULL)
  shiny::observeEvent(current_context()$token,{
    mounted(if(any(families%in%input$validation_families))current_context()$token else NULL)
  },priority=30)
  shiny::observeEvent(input$validation_families,{
    if(any(families%in%input$validation_families))mounted(current_context()$token)
  },ignoreNULL=TRUE,priority=10)
  shiny::reactive(identical(mounted(),current_context()$token))
}

stable_information_tables <- function(prepared_request,current_context) {
  cache<-shiny::reactiveVal(list());signature<-NULL
  shiny::observe({
    request<-prepared_request();ctx<-current_context()
    tables<-if(is.null(request)||!identical(request$config_id,ctx$config$config_id))list() else
      Filter(function(t)identical(t$resource_id,ctx$resource_id),request$preparation$tables)
    identity<-hash_text(json_text(list(token=ctx$token,tables=lapply(tables,function(t)
      t[intersect(c("table_id","status","schema","parser","header_present","record_separator","declaration","settings_pending"),names(t))]))))
    if(!identical(identity,signature)){
      signature<<-identity;cache(tables)
    }
  },priority=15)
  shiny::reactive(cache())
}

validate_cached_information <- function(repo,preparation,version_id,config_id,revision=NULL) {
  cfg<-get_configuration(repo,config_id)
  active_revision<-assert_workspace_active(repo,version_id,revision)
  if(!identical(preparation$contract_version,"validation-preparation-1.0")||
     !identical(preparation$version_id,version_id)||!identical(preparation$config_id,config_id)||
     !identical(preparation$config_hash,cfg$context_hash)||!contract_equal(preparation$workspace_revision,active_revision))
    stop("Cached information context changed; prepare the selected checks again")
  verified<-verify_input(repo,version_id)$resources
  for(resource in preparation$resources){
    current<-verified[verified$resource_id==resource$resource_id,,drop=FALSE]
    if(nrow(current)!=1L||!isTRUE(current$ok)||!identical(resource$sha256,current$sha256[[1]]))
      stop("Cached source integrity failed; register a verified source")
  }
  if(nrow(verified)!=length(preparation$resources))stop("Cached source integrity context changed")
  invisible(TRUE)
}

validation_information_capabilities <- function(families) {
  families<-validation_selected_families(families)
  c("tables",intersect(c("dates","linkage"),families))
}

prepared_information_capabilities <- function(request) {
  if(is.null(request))return(character())
  if(!is.null(request$information_capabilities))return(unlist(request$information_capabilities,use.names=FALSE))
  # Earlier server-prepared requests remain usable by existing internal callers.
  c("tables",if(!is.null(request$date_fields))"dates",if(!is.null(request$prerequisites$linkage))"linkage")
}

validation_information_covers <- function(request,families) {
  !is.null(request)&&all(validation_information_capabilities(families)%in%prepared_information_capabilities(request))
}

selected_information_questions <- function(questions,families) {
  families<-validation_selected_families(families)
  Filter(function(q){
    if(q$type=="date_mapping")return("dates"%in%families)
    if(q$type%in%c("linkage_mapping","archive_linkage"))return("linkage"%in%families)
    # A relationship-only source issue must not block unrelated checks.
    if(identical(unlist(q$dependent_checks,use.names=FALSE),"LNK-01"))return("linkage"%in%families)
    TRUE
  },questions)
}

merge_validation_information <- function(previous,current) {
  if(is.null(previous))return(current)
  for(key in c("version_id","config_id","config_hash","workspace_revision"))
    if(!contract_equal(previous[[key]],current[[key]]))stop("Information preparation context changed")
  old<-prepared_information_capabilities(previous);new<-prepared_information_capabilities(current)
  if("dates"%in%old&&!"dates"%in%new){
    current$date_fields<-previous$date_fields
    current$prerequisites$dates<-previous$prerequisites$dates
    current$prerequisites$date_suggestions<-previous$prerequisites$date_suggestions
  }
  if("linkage"%in%old&&!"linkage"%in%new)current$prerequisites$linkage<-previous$prerequisites$linkage
  questions<-c(current$questions,previous$questions)
  if(length(questions))questions<-questions[!duplicated(vapply(questions,`[[`,character(1),"question_id"))]
  current$questions<-questions
  current$information_capabilities<-as.list(union(old,new))
  current
}
