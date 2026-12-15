# Services are internal to the workspace. All writes are explicit; previews are
# read-only and bound to the exact source, configuration and lifecycle revision.
cleaning_validate_context <- function(repo,version_id,config_id,validation_id,revision=NULL) {
  cfg <- get_configuration(repo,config_id)
  if(!identical(cfg$version_id,version_id))stop("Cleaning configuration belongs to a different source")
  assert_workspace_active(repo,version_id,revision)
  if(!identical(utils::tail(list_configurations(repo,version_id)$config_id,1),config_id))
    stop("The configuration revision changed; prepare a new cleaning preview")
  run <- get_validation_run(repo,validation_id)
  if(!run$status%in%c("completed","completed_with_limitations")||
     !identical(run$frozen$version_id,version_id)||!identical(run$frozen$config_id,config_id))
    stop("Run validation for this exact source and configuration before cleaning")
  if(!verify_input(repo,version_id)$ok)stop("Source integrity failed before cleaning")
  list(configuration=cfg,run=run)
}

cleaning_preview_hash <- function(preview) {
  payload <- preview[setdiff(names(preview),"preview_hash")]
  hash_text(as.character(jsonlite::toJSON(payload,auto_unbox=TRUE,dataframe="rows",na="null",null="null",digits=NA)))
}

cleaning_application_limit <- function()100000L

# Saved Results are the authority for cleaning scope. In particular, output
# budgets may have omitted findings: a fresh scan must not authorise those cells.
cleaning_whitespace_findings <- function(repo,validation_id) {
  get_validation_run(repo,validation_id)
  DBI::dbGetQuery(repo$con,paste(
    "SELECT finding_id,json_extract(record_json,'$.table_id') AS table_id,",
    "json_extract(record_json,'$.resource_id') AS resource_id,",
    "json_extract(record_json,'$.target.row_number') AS row_number,",
    "json_extract(record_json,'$.target.column_position') AS column_position,",
    "json_extract(record_json,'$.original_values[0]') AS original_value",
    "FROM validation_findings WHERE operation_id=? AND family='structure' AND rule_id='STR-01'",
    "AND json_extract(record_json,'$.target.kind')='cell'",
    "ORDER BY table_id,row_number,column_position,finding_id"),params=list(validation_id))
}

cleaning_select_findings <- function(candidates,finding_ids=NULL) {
  available<-candidates$entries$finding_id
  if(is.null(finding_ids))finding_ids<-available
  if(!is.character(finding_ids)||anyNA(finding_ids)||anyDuplicated(finding_ids)||any(!finding_ids%in%available))
    stop("Finding selection changed; choose only the saved whitespace findings shown in this preview")
  candidates$entries<-candidates$entries[candidates$entries$finding_id%in%finding_ids,,drop=FALSE]
  candidates$changes<-candidates$entries
  candidates$selected_finding_ids<-sort(finding_ids,method="radix")
  candidates$preview_hash<-cleaning_preview_hash(candidates)
  candidates
}

cleaning_preview_from_preparation <- function(preparation,table_id,columns,validation_id,findings,finding_ids=NULL) {
  tables <- Filter(function(t)identical(t$table_id,table_id),preparation$tables)
  if(length(tables)!=1L)stop("Select one complete source table")
  preview <- whitespace_preview(tables[[1]],columns,preparation$configuration)
  flagged<-findings[findings$table_id==table_id,,drop=FALSE]
  key<-function(rows)paste(rows$row_number,rows$column_position,sep=":")
  matched<-match(key(preview$changes),key(flagged))
  keep<-!is.na(matched)
  if(any(keep))keep[keep]<-preview$changes$original_value[keep]==flagged$original_value[matched[keep]]
  changes<-preview$changes[keep,,drop=FALSE]
  changes$finding_id<-flagged$finding_id[matched[keep]]
  preview$entries<-changes
  preview$changes<-changes
  preview$version_id <- preparation$version_id
  preview$config_id <- preparation$config_id
  preview$config_hash <- preparation$config_hash
  preview$workspace_revision <- preparation$workspace_revision
  preview$table_id <- table_id
  preview$validation_id <- validation_id
  preview$resources <- preparation$resources
  cleaning_select_findings(preview,finding_ids)
}

prepare_whitespace_cleaning <- function(repo,version_id,config_id,table_id,columns,validation_id,
  expected_workspace_revision=NULL,finding_ids=NULL) {
  cleaning_validate_context(repo,version_id,config_id,validation_id,expected_workspace_revision)
  prep <- read_validation_tables(repo,version_id,config_id,expected_workspace_revision=expected_workspace_revision)
  cleaning_preview_from_preparation(prep,table_id,columns,validation_id,
    cleaning_whitespace_findings(repo,validation_id),finding_ids)
}

cleaning_existing_request <- function(repo,request_id,preview,actor_id) {
  rows <- DBI::dbGetQuery(repo$con,"SELECT version_id, metadata_json FROM dataset_versions WHERE json_extract(metadata_json,'$.cleaning.request_id')=?",params=list(request_id))
  if(!nrow(rows))return(NULL)
  if(nrow(rows)!=1L)stop("Cleaning request history is ambiguous")
  audit <- decode_json(rows$metadata_json)$cleaning
  if(!identical(audit$preview_hash,preview$preview_hash)||!identical(audit$actor_id,actor_id))
    stop("request_id was already used for a different cleaning application")
  list(version_id=rows$version_id,config_id=list_configurations(repo,rows$version_id)$config_id[1])
}

cleaning_queue_validation <- function(repo,result,preview,actor_id,request_id) tryCatch({
  source <- get_validation_run(repo,preview$validation_id)
  families <- unique(c(as.character(unlist(source$request$families,use.names=FALSE)),"structure"))
  reference <- source$request$geographic_reference
  manifest_path <- NULL
  if("geography"%in%families&&!is.null(reference$manifest)&&
     identical(reference$manifest$contract_version,"geographic-reference-manifest-1.0")) {
    # Submission freezes the small JSON file immediately. Use the original run's
    # snapshot, never a possibly changed/default reference-root manifest.
    manifest_path <- tempfile("cleaning-reference-",tmpdir=file.path(repo$root,"tmp"),fileext=".json")
    on.exit(unlink(manifest_path),add=TRUE)
    writeLines(json_text(reference$manifest),manifest_path,useBytes=TRUE)
  }
  queued <- tryCatch(submit_validation_run(repo,result$version_id,result$config_id,actor_id,
    paste0("cleaning-validation:",request_id),families=families,max_output_rows=source$request$limits$max_output_rows,
    reference_root=reference$root,reference_manifest=manifest_path),error=identity)
  if(inherits(queued,"error"))return(c(result,list(operation_id=NULL,validation_error=conditionMessage(queued))))
  c(result,list(operation_id=queued$operation_id,validation_error=NULL))
},error=function(e)c(result,list(operation_id=NULL,validation_error=conditionMessage(e))))

apply_whitespace_cleaning <- function(repo,preview,actor_id,request_id,progress=function(stage)NULL) {
  progress("checking")
  scalar_text(actor_id,"actor_id");scalar_text(request_id,"request_id")
  if(!identical(preview$preview_hash,cleaning_preview_hash(preview)))stop("Cleaning preview changed; review it again")
  if(nrow(preview$changes)>cleaning_application_limit())stop("Select at most 100,000 corrections per cleaning round; application quota exceeded")
  if(!nrow(preview$changes))stop("No changes to apply")
  old <- cleaning_existing_request(repo,request_id,preview,actor_id)
  if(!is.null(old))return(cleaning_queue_validation(repo,old,preview,actor_id,request_id))
  context <- cleaning_validate_context(repo,preview$version_id,preview$config_id,preview$validation_id,preview$workspace_revision)
  prep <- read_validation_tables(repo,preview$version_id,preview$config_id,expected_workspace_revision=preview$workspace_revision)
  actual <- cleaning_refresh_preview(repo,prep,preview)
  if(!identical(preview$preview_hash,actual$preview_hash))stop("Cleaning preview context or source changed; review it again")
  source <- get_input(repo,preview$version_id)
  resources <- source$resources
  version <- new_id(repo,"version");config <- new_id(repo,"config")
  directory <- file.path(repo$root,"inputs",version)
  if(!dir.create(directory))stop("Cannot reserve derived version storage")
  published <- FALSE
  on.exit(if(!published)unlink(directory,recursive=TRUE),add=TRUE)
  plans<-if(identical(preview$kind,"guided"))preview$plans else list(preview)
  changed_tables<-unique(vapply(plans,`[[`,character(1),"table_id"))
  replacements<-list()
  for(table_id in changed_tables) {
    table<-Filter(function(t)identical(t$table_id,table_id),prep$tables)[[1]]
    cleaned<-table$data
    for(plan in plans)if(identical(plan$table_id,table_id)) {
      progress(if(identical(plan$kind,"dates"))"standardising" else if(identical(plan$kind,"controls"))"removing_controls" else "trimming")
      for(j in seq_len(nrow(plan$changes))) {
        change<-plan$changes[j,,drop=FALSE]
        cleaned[[change$column_position+1L]][change$row_number]<-change$cleaned_value
      }
    }
    replacements[[table_id]]<-list(resource_id=table$resource_id,member=table$member,bytes=cleaning_table_bytes(table,cleaned))
  }
  progress("saving")
  derived <- resources
  for(i in seq_len(nrow(resources))) {
    derived$resource_id[i]<-new_id(repo,"resource")
    derived$owned_relative_path[i]<-paste("inputs",version,derived$resource_id[i],sep="/")
    derived$owned_path[i]<-file.path(repo$root,derived$owned_relative_path[i])
    changed<-Filter(function(x)identical(x$resource_id,resources$resource_id[i]),replacements)
    if(length(changed)) {
      if(is.null(changed[[1]]$member))writeBin(changed[[1]]$bytes,derived$owned_path[i]) else {
        work <- tempfile("cleaning-archive-",tmpdir=file.path(repo$root,"tmp"))
        on.exit(unlink(work,recursive=TRUE),add=TRUE)
        cleaning_archive(resources$owned_path[i],stats::setNames(lapply(changed,`[[`,"bytes"),vapply(changed,`[[`,character(1),"member")),derived$owned_path[i],work)
      }
    } else if(!file.copy(resources$owned_path[i],derived$owned_path[i],overwrite=FALSE))stop("Cannot copy unchanged resource")
    derived$sha256[i]<-hash_file(derived$owned_path[i]);derived$size_bytes[i]<-file.info(derived$owned_path[i])$size
  }
  if(any(derived$size_bytes>50*1024^2)||sum(derived$size_bytes)>200*1024^2)stop("Derived version exceeds input storage quotas")
  payload <- cleaning_remap_configuration(context$configuration,resources,derived,version)
  for(plan in plans)if(identical(plan$kind,"dates"))payload<-cleaning_date_configuration(payload,plan,derived,actor_id)
  text <- json_text(payload)
  metadata <- source$metadata
  round <- if(is.null(metadata$cleaning$round))1L else metadata$cleaning$round+1L
  metadata$cleaning <- list(rule_version=preview$rule_version,round=round,request_id=request_id,
    preview_hash=preview$preview_hash,source_version_id=preview$version_id,source_config_id=preview$config_id,
    source_validation_id=preview$validation_id,source_table_id=preview$table_id,
    columns=as.list(sort(unique(preview$changes$column_position))),
    actor_id=actor_id,applied_at=utc_now(),change_count=nrow(preview$changes),
    changes=unname(lapply(seq_len(nrow(preview$changes)),function(i)as.list(preview$changes[i,,drop=FALSE]))))
  if(identical(preview$kind,"dates"))metadata$cleaning$kind<-"dates"
  if(identical(preview$kind,"guided")) {
    metadata$cleaning$kind<-"guided"
    metadata$cleaning$source_table_ids<-as.list(changed_tables)
    metadata$cleaning$text_confirmation<-unique(unlist(lapply(plans,`[[`,"text_confirmation")))
  }
  if(identical(preview$kind,"controls")) {
    metadata$cleaning$kind<-"controls"
    metadata$cleaning$text_confirmation<-preview$text_confirmation
  }
  result <- with_write(repo$con,function() {
    existing <- cleaning_existing_request(repo,request_id,preview,actor_id)
    if(!is.null(existing))return(existing)
    cleaning_validate_context(repo,preview$version_id,preview$config_id,preview$validation_id,preview$workspace_revision)
    now<-utc_now()
    DBI::dbExecute(repo$con,"INSERT INTO dataset_versions VALUES (?,?,?,?,?)",params=list(version,source$version$dataset_id,preview$version_id,json_text(metadata),now))
    for(i in seq_len(nrow(derived)))DBI::dbExecute(repo$con,"INSERT INTO resources VALUES (?,?,?,?,?,?,?,?,?)",params=list(
      derived$resource_id[i],version,derived$ordinal[i],derived$original_name[i],derived$owned_relative_path[i],derived$sha256[i],
      derived$size_bytes[i],derived$acquisition_status[i],"verified"))
    DBI::dbExecute(repo$con,"INSERT INTO configuration_revisions VALUES (?,?,?,?,?,?,?,?)",params=list(
      config,version,1L,preview$config_id,text,hash_text(text),actor_id,now))
    list(version_id=version,config_id=config)
  })
  # A failed COMMIT must still remove this attempt's unpublished files. A
  # concurrent identical request instead returns the other writer's version.
  published <- identical(result$version_id,version)
  progress("saved")
  cleaning_queue_validation(repo,result,preview,actor_id,request_id)
}
