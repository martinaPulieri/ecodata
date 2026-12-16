# Presentation evidence only: no vocabulary comparison, conversion or writes.
report_rows <- function(rows) {
  rows<-sort(unique(as.numeric(unlist(rows,use.names=FALSE))))
  rows<-rows[is.finite(rows)]
  if(!length(rows))return("No exact row locations saved")
  groups<-split(rows,cumsum(c(TRUE,diff(rows)!=1)))
  paste(vapply(groups,function(g)if(length(g)>2L)paste0(g[1],"-",utils::tail(g,1)) else paste(g,collapse=", "),character(1)),collapse=", ")
}

report_unit_source <- function(mapping,manifest) {
  s<-mapping$source
  label<-names(unit_source_kinds())[match(s$kind,unit_source_kinds())]
  if(!length(label)||is.na(label))label<-s$kind
  if(!is.null(s$position))label<-paste0(label," [column ",s$position+1L,"]")
  if(!is.null(s$table_id))label<-paste(label,report_table_name(manifest,s$table_id),
    paste0("unit column ",s$unit_position+1L),if(!is.null(s$row))paste("row",s$row),sep=" / ")
  paste(c(label,s$reference,s$locator),collapse="; ")
}

report_unit_associations <- function(repo,manifest,config) {
  mappings<-unit_source_mappings(config)
  if(!length(mappings))return(list())
  # Integrity-checked, read-only interpretation of the exact selected version.
  # Failure retains declarations and explicitly marks row evidence unavailable.
  prep<-tryCatch({
    if(!isTRUE(verify_input(repo,manifest$version$version_id)$ok))stop("Source integrity failed")
    read_validation_tables(repo,manifest$version$version_id,config$config_id)
  },error=function(e)list(tables=list(),report_error=conditionMessage(e)))
  out<-list()
  for(m in mappings) {
    t<-find_prepared_table(prep,m$table$table_id)
    evidence<-tryCatch({
      if(is.null(t)||t$status!="complete"||!unit_mapping_matches(t,m))stop(report_or(prep$report_error,"Source unavailable or association context changed"))
      if(!identical(m$confirmation$state,"confirmed"))stop("Association is not confirmed")
      unit_vocabulary_evidence(t,m,prep$tables)
    },error=function(e)e)
    fields<-vapply(m$value_columns,function(v)paste0(v$original_header," [column ",v$position+1L,"]"),character(1))
    base<-list(mapping_id=m$mapping_id,table=report_table_name(manifest,m$table$table_id),
      source=report_unit_source(m,manifest),declaration=m)
    if(inherits(evidence,"error")) {
      out[[length(out)+1L]]<-c(base,list(field=paste(fields,collapse="; "),expression=m$source$expression,
        rows=NULL,state=paste("Row evidence unavailable:",conditionMessage(evidence))))
      next
    }
    for(i in seq_along(m$value_columns)) {
      facts<-evidence[evidence$value_position==m$value_columns[[i]]$position,,drop=FALSE]
      keys<-unique(facts[,c("expression","source_status"),drop=FALSE])
      if(!nrow(keys)) {
        out[[length(out)+1L]]<-c(base,list(field=fields[i],expression=m$source$expression,rows=integer(),state="No applicable data rows"))
      }
      for(j in seq_len(nrow(keys))) {
        rows<-facts$row[facts$expression==keys$expression[j]&facts$source_status==keys$source_status[j]]
        state<-switch(keys$source_status[j],available="Unit recorded",missing="Unit missing",unknown="Unit unknown; not assessed",
          dimensionless="Explicitly dimensionless",paste("Source state:",keys$source_status[j]))
        out[[length(out)+1L]]<-c(base,list(field=fields[i],expression=keys$expression[j],rows=rows,state=state))
      }
    }
  }
  out
}

report_finding <- function(entry,assessment,manifest) {
  r<-entry$record
  mapping<-r[["mapping"]];column<-r[["column"]]
  if(!is.list(mapping))mapping<-list()
  if(!is.list(column))column<-list()
  table_id<-report_or(r$table_id,report_or(entry$table_id,mapping$table$table_id))
  rows<-report_or(r$row_number,report_or(r$row_numbers,r$target$row_number))
  if(is.null(rows)&&length(r$row_locators))rows<-suppressWarnings(as.numeric(sub(":.*$","",sub(".*:row:","",unlist(r$row_locators)))))
  targets<-r$targets
  if(is.null(rows)&&length(targets))rows<-unlist(lapply(targets,function(t)t$row_number))
  fields<-report_or(r$measurement,report_or(column$original_header,
    if(length(mapping$columns))paste(vapply(mapping$columns,`[[`,character(1),"original_header"),collapse="; ") else NULL))
  if(is.null(fields)&&length(targets))fields<-paste(unique(vapply(targets,function(t)paste0("column ",t$column_position+1L),character(1))),collapse="; ")
  if(!is.null(column$position))fields<-paste0(fields," [column ",column$position+1L,"]")
  value<-report_or(r$original_value,report_or(r$original_values,report_or(r$expression,r$value)))
  reasons<-c(r$assessment$explanation,r$reason,r$explanation)
  reasons<-reasons[!is.na(reasons)&nzchar(reasons)]
  reason<-if(length(reasons))reasons[1] else switch(report_or(r$status,""),
    ambiguous="More than one saved date pattern matches; confirm the intended date order.",
    unrecognised="The original value does not match the saved date patterns.",
    report_or(r$status,report_or(r$classification,"See complete saved evidence")))
  name<-results_issue_name(entry,assessment$run,assessment$summary)
  location<-paste(report_table_name(manifest,table_id),paste("data rows",report_rows(rows)),report_or(fields,"See saved record"),sep=" / ")
  if(!is.null(r$affected_rows))location<-paste0(location,"; ",r$affected_rows," affected rows")
  if(!is.null(r$evidence_coverage))location<-paste(location,r$evidence_coverage,sep="; ")
  list(name=paste(entry$severity,name,sep=" / "),location=location,value=report_safe_json(value,FALSE),
    reason=report_or(reason,"See complete saved evidence"),
    key=report_safe_json(list(family=entry$family,rule=r$rule_id,status=r$status,classification=r$classification,
      table=report_table_name(manifest,table_id),rows=rows,fields=fields,value=value),FALSE))
}

report_findings <- function(model) {
  current<-model$current;baseline<-model$baseline
  now<-lapply(current$issues,report_finding,assessment=current,manifest=model$selected)
  old_manifest<-if(is.null(baseline$manifest))model$selected else baseline$manifest
  before<-if(length(model$rounds))lapply(baseline$issues,report_finding,assessment=baseline,manifest=old_manifest) else list()
  keys<-vapply(now,`[[`,character(1),"key")
  oldkeys<-vapply(before,`[[`,character(1),"key")
  rows<-lapply(now,function(x)c(x$name,x$location,x$value,x$reason,
    if(x$key%in%oldkeys&&length(model$rounds))"Present in baseline and current results" else "Present in selected assessment"))
  if(length(model$rounds))for(x in before)if(!x$key%in%keys)rows[[length(rows)+1L]]<-c(x$name,x$location,x$value,x$reason,
    if(!isTRUE(current$assessed))"Current state not assessed" else if(model$comparable)"Not returned by current saved assessment; see coverage" else "Baseline finding; current comparison not established")
  rows
}

report_cleaning_label <- function(kind)switch(kind,dates="Date / timestamp standardisation",controls="Invisible / control characters",whitespace="Boundary whitespace",report_or(kind,"Boundary whitespace"))
