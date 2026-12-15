# Calendar saving reuses the lexical worker's exact original rows. No second read
# or session-owned worker can race the managed run's atomic finalisation.
freeze_calendar_rules<-function() {
  catalogue_snapshot(read_validation_catalogue("calendar-rules-1.1","calendar-rules-1.1"))
}

validation_run_families<-function(run) {
  c(unlist(run$request$families),if(!is.null(run$frozen$calendar_rules))"calendar")
}

finish_calendar_evaluation<-function(output) {
  states<-vapply(output$mappings,function(m)m$status,character(1))
  output$status<-if(any(states=="cancelled"))"cancelled" else
    if(length(states)&&all(states=="completed"))"completed" else "completed_with_limitations"
  output$result_hash<-NULL;output$result_hash<-hash_text(json_text(output))
  contract_copy(output)
}

saved_calendar_evaluation<-function(dates,rules,cancelled=function()FALSE,progress=function(message)NULL) {
  if(!rules$version%in%c("calendar-rules-1.0","calendar-rules-1.1")||
    !contract_equal(rules,catalogue_snapshot(read_validation_catalogue(rules$version,rules$version))))
    stop("Unsupported frozen calendar rules")
  if(is.null(dates$contract_version))return(list(status="failed",error="Date prerequisites failed; calendar assessment unavailable",rules=rules,mappings=list()))
  labels<-rules$snapshot$classifications
  mappings<-lapply(dates$mappings,function(m){
    poll_linkage_cancellation(cancelled)
    rows<-vector("list",length(m$rows));cache<-new.env(parent=emptyenv());cached<-0L
    catalogue<-if(is.null(m$context))NULL else m$context$validation_spec$patterns$snapshot
    declaration<-if(is.null(m$context))NULL else m$context$validation_spec$date_mappings[[1]]$declared_pattern
    pattern_disabled<-!is.null(declaration)&&!declaration%in%unlist(m$context$validation_spec$enabled_patterns)
    for(batch in validation_row_batches(length(rows))) {
      poll_linkage_cancellation(cancelled)
      for(i in batch) {
        if((i-1L)%%128L==0L)poll_linkage_cancellation(cancelled)
        r<-m$rows[[i]];mapping<-r$mapping
        approved_pattern<-cleaning_approved_record_pattern(r)
        ready<-identical(m$status,"completed")&&!identical(r$status,"not_evaluated")&&(!pattern_disabled||!is.null(approved_pattern))
        # A pattern-shaped value rejected by the lexical engine has conflicting
        # declarations (for example a different recorded date order), not a
        # successfully matched format. Do not bypass that gate with the core.
        conflict<-ready&&!is.null(mapping$declared_pattern)&&identical(r$status,"unrecognised")&&
          date_pattern_match(r$original_values,catalogue$patterns[[mapping$declared_pattern]])
        ready<-ready&&!conflict
        effective_pattern<-if(!is.null(approved_pattern))approved_pattern else mapping$declared_pattern
        key<-hash_text(json_text(list(r$original_values,ready,effective_pattern)))
        if(exists(key,envir=cache,inherits=FALSE))a<-get(key,envir=cache) else {
          a<-calendar_date_from_catalogue(r$original_values,effective_pattern,
            ready&&isTRUE(mapping$confirmed),catalogue,
            if(identical(rules$version,"calendar-rules-1.1")&&is.null(approved_pattern))mapping$century_policy else NULL)
          if(identical(rules$version,"calendar-rules-1.0")) {
            a$contract_version<-rules$snapshot$assessment_contract
            a$engine_version<-rules$snapshot$engine_version;a$policy_version<-rules$snapshot$policy_version
            a$century_policy<-NULL;a$year_resolution<-NULL
          }
          if(!ready) {
            a$format_status<-"not_assessed";a$calendar_status<-"not_assessed";a$classification<-"not_assessed"
            a$reason<-if(pattern_disabled)"declared_pattern_disabled" else if(conflict)"conflicting_format_declarations" else "lexical_prerequisites_unavailable"
            a$explanation<-if(pattern_disabled)"The declared date pattern is disabled in this run's frozen configuration; calendar checks were not run." else
              if(conflict)"The frozen format declarations conflict and lexical matching did not accept the value; calendar checks were not run." else m$reason
          }
          if(cached<1000L){assign(key,a,envir=cache);cached<-cached+1L}
        }
        rows[[i]]<-seal_result(list(kind="calendar",contract_version="calendar-row-1.0",
          config_id=r$config_id,version_id=r$version_id,context_hash=r$context_hash,
          rule_id=rules$snapshot$policy_version,rule_catalogue_version=rules$version,rule_snapshot_hash=rules$sha256,
          mapping_id=r$mapping_id,table_id=r$table_id,resource_id=m$resource_id,
          row_number=r$row_number,row_locator=r$row_locator,mapping=mapping,
          original_values=r$original_values,status=a$classification,assessment=a))
      }
      progress(paste("Calendar:",max(batch),"/",length(rows),"rows classified for",m$mapping_id))
    }
    counts<-stats::setNames(lapply(names(labels),function(k)sum(vapply(rows,function(r)r$status==k,logical(1)))),names(labels))
    limitations<-counts$not_assessed>0||counts$not_fully_assessable>0
    list(mapping_id=m$mapping_id,resource_id=m$resource_id,table_id=m$table_id,context=m$context,
      status=if(identical(m$status,"completed")&&limitations)"completed_with_limitations" else m$status,
      reason=if(!identical(m$status,"completed"))m$reason else if(limitations)"Some calendar components could not be fully assessed; see classifications" else
        "Calendar components assessed at their supplied precision; time, timezone and interval ordering not assessed",
      population_count=m$population_count,evaluated_rows=if(identical(m$status,"completed"))length(rows) else 0L,
      not_evaluated_rows=if(is.null(m$population_count))NULL else m$population_count-if(identical(m$status,"completed"))length(rows) else 0L,
      unclassified_rows=if(is.null(m$population_count))NULL else m$population_count-length(rows),
      rows=rows,summary=list(counts=counts),checks=list(),findings=list())
  })
  finish_calendar_evaluation(list(contract_version="calendar-evaluation-1.0",engine_version=rules$snapshot$engine_version,
    rules=rules,value_conversion=FALSE,version_id=dates$version_id,config_id=dates$config_id,
    config_hash=dates$config_hash,limits=dates$limits,mappings=mappings))
}

invalidate_calendar_sources<-function(output,bad) {
  for(i in seq_along(output$mappings))if(any(output$mappings[[i]]$resource_id%in%bad)) {
    m<-output$mappings[[i]];m$rows<-list();m$summary<-NULL;m$population_count<-NULL
    m$evaluated_rows<-0L;m$not_evaluated_rows<-NULL;m$unclassified_rows<-NULL;m$status<-"unreadable"
    m$reason<-"Source integrity changed before result commit";output$mappings[[i]]<-m
  }
  if(is.null(output$contract_version))output else finish_calendar_evaluation(output)
}
