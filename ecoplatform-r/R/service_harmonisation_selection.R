# RF16 permits selective review; this handoff is not RF24/RF26 integration
# eligibility. Rendering reads saved metadata only. Submission checks actual bytes.

harmonisation_version_snapshot <- function(repo,version_id) {
  manifest<-get_input(repo,version_id);membership<-get_workspace_state(repo,version_id)
  configurations<-list_configurations(repo,version_id)
  config_id<-if(nrow(configurations))utils::tail(configurations$config_id,1) else NULL
  cfg<-if(is.null(config_id))NULL else get_configuration(repo,config_id)
  runs<-list_validation_runs(repo,version_id)
  runs<-runs[runs$config_id%in%config_id,,drop=FALSE]
  run<-if(nrow(runs))get_validation_run(repo,runs$operation_id[1]) else NULL
  audit<-manifest$metadata$cleaning
  label<-if(!is.null(audit))paste("Cleaning round",audit$round) else
    if(is.na(manifest$version$parent_version_id))"Original dataset" else "Source delivery"
  reason<-if(membership$state!="active")"This version was removed from the workspace." else
    if(is.null(cfg))"Save reading settings and run validation for this version." else
    if(is.null(run))"Run validation for the latest configuration revision." else
    if(!run$status%in%c("completed","completed_with_limitations"))paste("Validation",run$status,"— wait for completion or run validation again.") else ""
  saved<-if(is.null(run))data.frame() else DBI::dbGetQuery(repo$con,paste(
    "SELECT result_hash,json_extract(payload_json,'$.source_inventory') AS inventory",
    "FROM validation_results WHERE operation_id=?"),params=list(run$operation_id))
  if(!nzchar(reason)&&!nrow(saved))reason<-"No saved validation result is available."
  tables<-if(nrow(saved)&&!is.na(saved$inventory[1]))decode_json(saved$inventory[1]) else list()
  if(!nzchar(reason)&&length(tables)&&any(vapply(tables,function(t)
    !t$status%in%c("complete","limited")||isTRUE(t$settings_pending),logical(1))))
    reason<-"Some source tables are unreadable or require confirmed reading settings. Review Validation."
  if(!nzchar(reason)&&any(manifest$resources$acquisition_status=="incomplete"))reason<-"Source acquisition is marked incomplete."
  counts<-if(is.null(run))data.frame() else DBI::dbGetQuery(repo$con,
    "SELECT severity,count(*) AS count FROM validation_findings WHERE operation_id=? GROUP BY severity",params=list(run$operation_id))
  coverage<-if(is.null(run))list() else lapply(get_validation_summary(repo,run$operation_id)$mappings,
    function(m)list(family=m$family,status=m$status,table_id=m$table_id,reason=m$reason))
  if(!nzchar(reason)&&any(vapply(coverage,function(m)identical(m$status,"unreadable"),logical(1))))
    reason<-"Saved validation reports an unreadable source table. Review reading settings and rerun validation."
  result<-list(dataset_id=manifest$version$dataset_id,version_id=version_id,label=label,
    created_at=manifest$version$created_at,config_id=config_id,
    config_revision=if(is.null(cfg))NULL else cfg$revision,config_hash=if(is.null(cfg))NULL else cfg$context_hash,
    validation_id=if(is.null(run))NULL else run$operation_id,
    validation_status=if(is.null(run))"not_assessed" else run$status,
    frozen_hash=if(is.null(run))NULL else run$frozen_hash,result_hash=if(nrow(saved))saved$result_hash[1] else NULL,
    workspace_revision=membership$revision,ready=!nzchar(reason),reason=reason,
    resources=lapply(seq_len(nrow(manifest$resources)),function(i)as.list(manifest$resources[i,
      c("resource_id","original_name","sha256","size_bytes","acquisition_status"),drop=FALSE])),
    source_tables=tables,table_count=if(length(tables))length(tables) else NULL,
    table_rows=if(length(tables)&&all(vapply(tables,function(t)!is.null(t$row_count),logical(1))))
      sum(vapply(tables,function(t)t$row_count,numeric(1))) else NULL,
    finding_count=sum(counts$count),findings=if(nrow(counts))lapply(seq_len(nrow(counts)),function(i)as.list(counts[i,,drop=FALSE])) else list(),
    coverage=coverage,changes=if(is.null(audit))NULL else audit$change_count)
  result<-contract_copy(result)
  result$token<-hash_text(json_text(result))
  result
}

# Read-only inventory, grouped by dataset identity rather than filename. Original
# and derived versions are alternatives; all resources of a version travel together.
harmonisation_inventory <- function(repo) {
  versions<-list_workspace_inputs(repo,"active")
  groups<-lapply(unique(versions$dataset_id),function(dataset_id){
    rows<-versions[versions$dataset_id==dataset_id,,drop=FALSE]
    snapshots<-lapply(rows$version_id,function(id)harmonisation_version_snapshot(repo,id))
    manifest<-get_input(repo,rows$version_id[1])
    title<-manifest$metadata$title
    if(!is.character(title)||length(title)!=1L||is.na(title)||!nzchar(title))title<-paste(manifest$resources$original_name,collapse=", ")
    list(dataset_id=dataset_id,name=title,display_name=title,versions=snapshots)
  })
  titles<-vapply(groups,`[[`,character(1),"name")
  duplicate<-duplicated(titles)|duplicated(titles,fromLast=TRUE)
  for(i in which(duplicate))groups[[i]]$display_name<-paste0(titles[i]," · ",substr(groups[[i]]$dataset_id,9,16))
  groups
}

# Receipts are immutable, separately preserved from validation results (RF16/19).
get_harmonisation_selection <- function(repo,selection_id) {
  row<-one_row(repo,"harmonisation_selections","selection_id",selection_id)
  if(!identical(hash_text(row$payload_json),row$payload_hash))stop("Selection receipt integrity mismatch")
  decode_json(row$payload_json)
}

latest_harmonisation_selection <- function(repo,actor_id) {
  scalar_text(actor_id,"actor_id")
  row<-DBI::dbGetQuery(repo$con,"SELECT selection_id FROM harmonisation_selections WHERE actor_id=? ORDER BY rowid DESC LIMIT 1",params=list(actor_id))
  if(!nrow(row))NULL else get_harmonisation_selection(repo,row$selection_id)
}

# No eligible subset is substituted: the entire explicit selection must still
# match what was displayed. Repeated request IDs retrieve the same historical receipt.
save_harmonisation_selection <- function(repo,inputs,actor_id,request_id) {
  scalar_text(actor_id,"actor_id");scalar_text(request_id,"request_id")
  if(!is.list(inputs)||!length(inputs))stop("Select at least one dataset")
  for(x in inputs)for(key in c("version_id","dataset_id","token"))scalar_text(x[[key]],key)
  if(anyDuplicated(vapply(inputs,`[[`,character(1),"dataset_id")))stop("Choose only one version per dataset; duplicate datasets are not allowed")
  fingerprint<-hash_text(json_text(list(actor_id=actor_id,inputs=lapply(inputs,function(x)x[c("dataset_id","version_id","token")]))))
  with_write(repo$con,function(){
    old<-DBI::dbGetQuery(repo$con,"SELECT selection_id,request_hash FROM harmonisation_selections WHERE request_id=?",params=list(request_id))
    if(nrow(old)) {
      if(!identical(old$request_hash,fingerprint))stop("request_id was used for a different selection")
      return(get_harmonisation_selection(repo,old$selection_id))
    }
    checked<-lapply(inputs,function(x){
      current<-harmonisation_version_snapshot(repo,x$version_id)
      if(!identical(current$dataset_id,x$dataset_id)||!identical(current$token,x$token))stop("The dataset or validation context changed. Review the selection and try again.")
      if(!current$ready)stop(current$reason)
      if(!verify_input(repo,x$version_id)$ok)stop("Source integrity verification failed; no datasets were selected")
      current
    })
    receipt<-list(contract_version="harmonisation-selection-1.0",selection_id=new_id(repo,"selection"),
      policy_version="validation-handoff-1.0",actor_id=actor_id,created_at=utc_now(),inputs=checked)
    payload<-json_text(receipt)
    DBI::dbExecute(repo$con,"INSERT INTO harmonisation_selections VALUES (?,?,?,?,?,?,?)",
      params=list(receipt$selection_id,request_id,fingerprint,actor_id,receipt$created_at,payload,hash_text(payload)))
    for(x in checked)DBI::dbExecute(repo$con,"INSERT INTO harmonisation_selection_inputs VALUES (?,?,?,?,?)",
      params=list(receipt$selection_id,x$dataset_id,x$version_id,x$config_id,x$validation_id))
    get_harmonisation_selection(repo,receipt$selection_id)
  })
}
