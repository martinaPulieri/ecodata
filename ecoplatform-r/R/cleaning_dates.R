# No locale, Date coercion, century expansion or calendar rollover is permitted.
cleaning_date_value<-function(value,date_order=NULL,declared_pattern=NULL) {
  blocked<-function(reason)list(cleaned_value=NULL,reason=reason)
  if(length(value)!=1L||is.na(value)||!nzchar(value))return(blocked("Missing values are unchanged."))
  pattern<-if(is.null(declared_pattern))NULL else date_patterns("date-patterns-1.3")$patterns[[declared_pattern]]
  if(!is.null(declared_pattern)&&(is.null(pattern)||pattern$kind!="single"||!identical(as.integer(unlist(pattern$widths$year)),4L)))
    return(blocked("Partial dates, date-times and two-digit year formats are unchanged."))
  if(!is.null(pattern)&&!is.null(date_order)&&pattern$order!=date_order)
    return(blocked("Conflicting saved date-order declarations; resolve in Results."))
  parts<-regmatches(value,regexec("\\A([0-9]{4})([-/.])([0-9]{1,2})\\2([0-9]{1,2})\\z",value,perl=TRUE))[[1]]
  if(length(parts)) {
    components<-list(year=parts[2],month=parts[4],day=parts[5]);reason<-"Explicit four-digit year-first date; standardise separators and zero-padding."
  } else {
    order<-if(!is.null(pattern))pattern$order else date_order
    parts<-regmatches(value,regexec("\\A([0-9]{1,2})([-/.])([0-9]{1,2})\\2([0-9]{4})\\z",value,perl=TRUE))[[1]]
    if(!length(parts))return(blocked("Unsupported or incomplete date. Preserve precision, time, time zone and century."))
    if(is.null(order)||!order%in%c("DMY","MDY"))return(blocked("Day/month order is unconfirmed; no interpretation is inferred."))
    if(!is.null(pattern)&&!identical(parts[3],pattern$separator))return(blocked("Value does not match the confirmed field separator."))
    components<-list(year=parts[5],month=if(order=="DMY")parts[4] else parts[2],day=if(order=="DMY")parts[2] else parts[4])
    reason<-paste("Saved confirmed",order,"field format; preserve its date meaning.")
  }
  assessment<-calendar_full_date_assessment(components)
  if(assessment$calendar_status!="valid")return(blocked(paste("Invalid Gregorian calendar date:",assessment$explanation)))
  canonical<-sprintf("%04d-%02d-%02d",as.integer(components$year),as.integer(components$month),as.integer(components$day))
  if(identical(canonical,value))return(blocked("Already standard; unchanged."))
  list(cleaned_value=canonical,reason=reason)
}

cleaning_date_findings<-function(repo,validation_id) {
  get_validation_run(repo,validation_id)
  calendar<-DBI::dbGetQuery(repo$con,"SELECT record_json FROM validation_rows WHERE operation_id=? AND family='calendar' AND status IN ('impossible_date','format_mismatch','not_fully_assessable')",params=list(validation_id))
  issues<-new.env(parent=emptyenv(),hash=TRUE)
  for(text in calendar$record_json){r<-decode_json(text);h<-r$record_hash;r$record_hash<-NULL;if(!identical(h,hash_text(json_text(r))))stop("Saved calendar assessment integrity failed");assign(paste(r$table_id,r$mapping_id,r$row_number,sep="|"),r$assessment$explanation,envir=issues)}
  saved<-DBI::dbGetQuery(repo$con,"SELECT mapping_index,row_number,record_json FROM validation_rows WHERE operation_id=? AND family='dates' AND status IN ('recognised','unrecognised','ambiguous') ORDER BY mapping_index,row_number",params=list(validation_id))
  result<-data.frame(finding_id=character(),table_id=character(),resource_id=character(),row_number=integer(),column_position=integer(),
    original_header=character(),original_value=character(),cleaned_value=character(),mapping_id=character(),reason=character(),target_pattern=character(),stringsAsFactors=FALSE)
  records<-vector("list",nrow(saved))
  declared_keys<-character(nrow(saved))
  for(i in seq_len(nrow(saved))) {
    r<-decode_json(saved$record_json[i]);m<-r$mapping
    hash<-r$record_hash;r$record_hash<-NULL
    if(!identical(hash,hash_text(json_text(r))))stop("Saved date assessment integrity failed")
    if(!isTRUE(m$confirmed)||!setequal(names(m$columns),"value"))next
    declared_keys[i]<-paste(r$table_id,r$row_number,m$columns$value$position,sep="|")
    a<-cleaning_datetime_value(r$original_values$value,m$date_order,m$declared_pattern)
    calendar_key<-paste(r$table_id,r$mapping_id,r$row_number,sep="|")
    cal_issue<-exists(calendar_key,envir=issues,inherits=FALSE)
    if(a$state=="unchanged"&&r$status=="recognised"&&!cal_issue)next
    if(a$state=="unsupported"&&r$status=="recognised"&&!cal_issue)next
    if(a$state%in%c("unsupported","unchanged")&&cal_issue)a$reason<-get(calendar_key,envir=issues)
    if(a$state=="unchanged")a$reason<-"Already canonical, but saved format settings do not recognise this representation; no value correction proposed."
    pos<-m$columns$value$position
    records[[i]]<-data.frame(finding_id=paste(validation_id,"dates",saved$mapping_index[i],"row",r$row_number,sep=":"),
      table_id=r$table_id,resource_id=m$table$resource_id,row_number=r$row_number,column_position=pos,
      original_header=as.character(unlist(m$table$headers,use.names=FALSE))[pos+1L],original_value=r$original_values$value,
      cleaned_value=if(is.null(a$cleaned_value))NA_character_ else a$cleaned_value,mapping_id=m$mapping_id,reason=a$reason,
      target_pattern=if(is.null(a$pattern_id))NA_character_ else a$pattern_id,stringsAsFactors=FALSE)
  }
  records<-Filter(Negate(is.null),records)
  if(length(records))result<-do.call(rbind,records)
  key<-paste(result$table_id,result$row_number,result$column_position,sep="|")
  declared_keys<-declared_keys[nzchar(declared_keys)]
  conflicts<-unique(declared_keys[duplicated(declared_keys)|duplicated(declared_keys,fromLast=TRUE)])
  repeated<-key%in%conflicts
  if(any(repeated)){result$cleaned_value[repeated]<-NA_character_;result$reason[repeated]<-"Multiple saved date declarations refer to this cell; resolve them in Results."}
  result<-result[!duplicated(key),,drop=FALSE]
  result[order(result$table_id,result$row_number,result$column_position),,drop=FALSE]
}

cleaning_date_preview<-function(preparation,table_id,validation_id,findings,finding_ids=NULL) {
  tables<-Filter(function(t)identical(t$table_id,table_id),preparation$tables)
  if(length(tables)!=1L||!identical(tables[[1]]$status,"complete")||isTRUE(tables[[1]]$settings_pending))stop("Select a complete source table with confirmed reading settings")
  table<-tables[[1]];rows<-findings[findings$table_id==table_id,,drop=FALSE]
  protected<-whitespace_columns(table,preparation$configuration)
  keys<-protected$position[protected$reason=="Protected identifier or reference"]
  for(i in seq_len(nrow(rows))) {
    p<-rows$column_position[i];r<-rows$row_number[i]
    if(p<0L||p>=ncol(table$data)||r<1L||r>nrow(table$data)||!identical(table$data[[p+1L]][r],rows$original_value[i]))stop("Source differs from saved date Results")
  }
  keep<-rows$column_position%in%keys
  if(any(keep)){rows$cleaned_value[keep]<-NA_character_;rows$reason[keep]<-"Protected identifier or reference field; unchanged."}
  blocked<-rows[is.na(rows$cleaned_value),,drop=FALSE];changes<-rows[!is.na(rows$cleaned_value),,drop=FALSE]
  changes$row_locator<-table$record_ids[changes$row_number];changes$status<-rep("Date format standardised",nrow(changes))
  changes<-changes[,c("row_number","row_locator","column_position","original_header","original_value","cleaned_value","status","finding_id","mapping_id","reason","target_pattern"),drop=FALSE]
  preview<-list(kind="dates",rule_version="date-time-cleaning-2.0",columns=sort(unique(as.integer(changes$column_position))),entries=changes,changes=changes,blocked=blocked,
    version_id=preparation$version_id,config_id=preparation$config_id,config_hash=preparation$config_hash,workspace_revision=preparation$workspace_revision,
    table_id=table_id,validation_id=validation_id,resources=preparation$resources)
  cleaning_select_findings(preview,finding_ids)
}

prepare_date_cleaning<-function(repo,version_id,config_id,table_id,validation_id,expected_workspace_revision=NULL,finding_ids=NULL) {
  cleaning_validate_context(repo,version_id,config_id,validation_id,expected_workspace_revision)
  prep<-read_validation_tables(repo,version_id,config_id,expected_workspace_revision=expected_workspace_revision)
  cleaning_date_preview(prep,table_id,validation_id,cleaning_date_findings(repo,validation_id),finding_ids)
}

apply_date_cleaning<-function(repo,preview,actor_id,request_id,progress=function(stage)NULL) {
  if(!identical(preview$kind,"dates"))stop("A saved date-cleaning preview is required")
  apply_whitespace_cleaning(repo,preview,actor_id,request_id,progress)
}
