# Uses existing managed-run snapshots, full-table quotas and atomic persistence.
# Output budgets count member rows, not just groups, to bound large findings.
duplicate_mapping_check <- function(m,rules) lapply(names(rules$rules),function(id){
  copied<-id=="DUP-05";s<-if(copied)m$copied_summary else m$summary
  evaluated<-if(copied)s$evaluated_rows else m$evaluated_rows
  blocked<-m$status%in%c("not_evaluated","unreadable")||(copied&&evaluated==0L)
  list(rule_id=id,rule_version=rules$rules[[id]]$version,table_id=m$table_id,mapping_id=m$mapping_id,
    applicability=if(blocked)"prerequisites_missing" else "applicable",
    execution_state=if(blocked)"not_started" else "completed",
    population_count=m$population_count,evaluated_count=evaluated,unit="data rows",
    coverage=if(is.null(m$population_count))"unknown" else if(evaluated==m$population_count)"complete" else "partial",
    affected_targets=s$affected_rows,
    reason=if(copied)paste("Copied content excludes only current confirmed Record ID columns.",
      if(blocked)"Not assessed: confirm Record IDs and readable table settings." else paste(s$omitted_groups,"whole groups omitted from saved details.")) else m$reason)
})

bind_copied_group <- function(table,data,rows,index,ids,snapshot) {
  result<-bind_duplicate_group(table,data,rows,index,snapshot)
  result$rule_id<-"DUP-05";result$rule_version<-snapshot$snapshot$rules[["DUP-05"]]$version
  result$classification<-"copied_content";result$group_id<-paste0(table$table_id,":copied:",index)
  result$record_id_columns<-as.list(ids);result$original_row<-NULL
  result$original_rows<-lapply(rows,function(row)unname(as.list(vapply(data,function(col)col[[row]],character(1)))))
  result$original_values<-lapply(result$original_rows,json_text)
  result$reason<-"All source content agrees exactly after excluding explicitly confirmed record IDs, which differ within this group. Review candidate copies; no record was changed or removed."
  result$record_hash<-NULL
  seal_result(result)
}

bind_duplicate_group <- function(table,data,rows,index,snapshot) {
  original<-unname(as.list(vapply(data,function(column)column[[rows[[1]]]],character(1))))
  row_json<-json_text(original)
  seal_result(list(contract_version="exact-duplicate-group-1.0",kind="finding",family="duplicates",
    rule_id="DUP-01",rule_version=snapshot$snapshot$rules[["DUP-01"]]$version,
    severity=snapshot$snapshot$rules[["DUP-01"]]$severity,catalogue_sha256=snapshot$sha256,
    version_id=table$version_id,resource_id=table$resource_id,table_id=table$table_id,
    mapping_id=paste0(table$table_id,":duplicates"),group_id=paste0(table$table_id,":exact:",index),
    headers=table$headers,original_row=original,row_numbers=unname(as.list(rows)),member_count=length(rows),
    row_locators=as.list(vapply(rows,function(row)row_locator(table$table_id,row),character(1))),
    original_values=as.list(rep(row_json,length(rows))),
    reason="Every decoded source column is identical, including source IDs. Separate observations may be indistinguishable when sampling context is absent. No record was removed or changed."))
}

run_duplicate_family <- function(repo,frozen,limits,cancelled,progress=function(message)NULL) {
  if(!is.null(user_duplicate_settings(frozen$configuration)))return(run_user_duplicate_family(repo,frozen,limits,cancelled,progress))
  snapshot<-frozen$duplicate_rules
  if(is.null(snapshot)||!snapshot$version%in%c("exact-duplicates-1.0","exact-duplicates-1.1")||
     !identical(hash_text(json_text(snapshot$snapshot)),snapshot$sha256))stop("Frozen duplicate rules integrity mismatch")
  progress("Reading every source column for exact comparison within each table")
  prepared<-read_validation_tables(repo,frozen$version_id,frozen$config_id,cancelled=cancelled,
    expected_workspace_revision=frozen$workspace_revision)
  remaining<-limits$max_output_rows
  mappings<-lapply(prepared$tables,function(t){
    if(cancelled())read_stop("cancelled","Exact repeated-row check cancelled before table")
    m<-list(resource_id=t$resource_id,table_id=t$table_id,mapping_id=paste0(t$table_id,":duplicates"),
      member=t$member,status="not_evaluated",population_count=NULL,evaluated_rows=0L,unclassified_rows=NULL,
      summary=empty_duplicate_summary(),copied_summary=empty_copied_summary(),findings=list(),rows=list(),checks=list(),reason=t$reason)
    readable<-t$status%in%c("complete","limited")&&!is.null(t$data)&&!is.null(t$schema)
    pending<-isTRUE(t$settings_pending)||clarification_parser_pending(prepared$configuration,t$resource_id)
    if(!readable||pending) {
      if(pending)m$reason<-"Parser settings require explicit confirmation before exact repeated-row assessment"
      m$checks<-duplicate_mapping_check(m,snapshot$snapshot);return(m)
    }
    progress(paste("Comparing every column:",if(is.null(t$member))t$table_id else t$member))
    found<-find_exact_repeated_rows(t$data,cancelled)
    m$summary<-found$summary;m$evaluated_rows<-nrow(t$data)
    m$population_count<-if(t$status=="complete")nrow(t$data) else NULL
    m$unclassified_rows<-if(is.null(m$population_count))NULL else 0L
    for(i in seq_along(found$groups)) {
      if(cancelled())read_stop("cancelled","Exact repeated-row check cancelled while preparing groups")
      rows<-found$groups[[i]]
      if(length(rows)>remaining)next
      m$findings[[length(m$findings)+1L]]<-bind_duplicate_group(t$schema,t$data,rows,i,snapshot)
      remaining<<-remaining-length(rows)
      m$summary$saved_members<-m$summary$saved_members+length(rows)
    }
    m$summary$saved_groups<-length(m$findings)
    m$summary$omitted_groups<-m$summary$repeated_groups-m$summary$saved_groups
    m$summary$omitted_members<-m$summary$affected_rows-m$summary$saved_members
    comparison<-scientific_duplicate_comparisons(frozen$configuration,t$table_id)
    if(snapshot$version=="exact-duplicates-1.1"&&length(comparison)==1L&&identical(comparison[[1]]$status,"confirmed")){
      cmp<-comparison[[1]]
      resource<-Filter(function(r)identical(r$resource_id,t$resource_id),prepared$resources)
      valid<-contract_equal(cmp$table,t$schema)&&identical(cmp$reading_hash,scientific_reading_hash(t))&&
        length(resource)==1L&&identical(cmp$source_sha256,resource[[1]]$sha256)
      ids<-unlist(cmp$record_id_columns,use.names=FALSE)
      if(valid&&length(ids)){
        copied<-find_copied_content(t$data,ids,cancelled);m$copied_summary<-copied$summary
        for(i in seq_along(copied$groups)){
          if(cancelled())read_stop("cancelled","Copied-content evidence cancelled")
          rows<-copied$groups[[i]];if(length(rows)>remaining)next
          m$findings[[length(m$findings)+1L]]<-bind_copied_group(t$schema,t$data,rows,i,ids,snapshot)
          remaining<<-remaining-length(rows)
          m$copied_summary$saved_groups<-m$copied_summary$saved_groups+1L
          m$copied_summary$saved_members<-m$copied_summary$saved_members+length(rows)
        }
        m$copied_summary$omitted_groups<-m$copied_summary$copied_groups-m$copied_summary$saved_groups
        m$copied_summary$omitted_members<-m$copied_summary$affected_rows-m$copied_summary$saved_members
        m$copied_summary$unique_content_rows<-length(unique(unlist(c(found$groups,copied$groups),use.names=FALSE)))
      }
    }
    m$copied_summary$unique_content_rows<-max(m$copied_summary$unique_content_rows,m$summary$affected_rows)
    m$status<-if(t$status=="complete"&&m$summary$omitted_groups==0L&&m$copied_summary$omitted_groups==0L)"completed" else "completed_with_limitations"
    m$reason<-paste("Exact decoded values across all source columns; within this table only.",
      if(t$status=="complete")"All data rows assessed." else paste("Partial table only:",t$reason),
      paste(m$summary$omitted_groups,"whole groups /",m$summary$omitted_members,
        "members omitted from details by the shared member-row budget; detection counts cover all assessed rows."))
    m$checks<-duplicate_mapping_check(m,snapshot$snapshot);m
  })
  list(contract_version="exact-duplicates-family-1.0",engine_version=snapshot$snapshot$engine_version,
    rules=snapshot,status=if(length(mappings)&&all(vapply(mappings,function(m)m$status=="completed",logical(1))))
      "completed" else "completed_with_limitations",mappings=mappings)
}

invalidate_duplicate_sources <- function(result,bad) {
  if(identical(result$contract_version,"user-duplicates-family-1.0")){
    for(i in seq_along(result$mappings))if(result$mappings[[i]]$resource_id%in%bad){
      m<-result$mappings[[i]];m$status<-"unreadable";m$population_count<-NULL;m$evaluated_rows<-0L;m$unclassified_rows<-NULL
      m$findings<-list();m$rows<-list();m$summary<-empty_duplicate_summary();m$user_unique_rows<-0L
      m$reason<-"Source integrity changed before result commit; user comparison findings discarded"
      m$checks<-lapply(m$checks,function(c){c$applicability<-"prerequisites_missing";c$execution_state<-"not_started";c$population_count<-NULL;c$evaluated_count<-0L;c$coverage<-"unknown";c$reason<-m$reason;c})
      result$mappings[[i]]<-m;result$status<-"completed_with_limitations"
    }
    return(result)
  }
  for(i in seq_along(result$mappings))if(result$mappings[[i]]$resource_id%in%bad){
    m<-result$mappings[[i]];m$status<-"unreadable";m$population_count<-NULL;m$evaluated_rows<-0L;m$unclassified_rows<-NULL
    m$findings<-list();m$rows<-list();m$summary<-empty_duplicate_summary();m$copied_summary<-empty_copied_summary()
    m$reason<-"Source integrity changed before result commit; exact-row findings discarded"
    m$checks<-duplicate_mapping_check(m,result$rules$snapshot)
    result$mappings[[i]]<-m;result$status<-"completed_with_limitations"
  }
  result
}
