# Version 2 assesses each full value. Only boundary spaces/tabs/NBSP may be
# removed; calendar, clock and zone must all be valid before any change.
cleaning_datetime_value<-function(value,date_order=NULL,declared_pattern=NULL) {
  blocked<-function(reason,state="unsupported")list(cleaned_value=NULL,canonical_value=NULL,pattern_id=NULL,state=state,reason=reason)
  if(!is.character(value)||length(value)!=1L||is.na(value)||grepl("\\A[ \t\u00a0]*\\z",value,perl=TRUE))return(blocked("Missing values are unchanged.","missing"))
  if(grepl("[\r\n\u0085\u2028\u2029]",value,perl=TRUE))return(blocked("Line terminators are preserved; the entire value is excluded."))
  original<-value;value<-gsub("\\A[ \t\u00a0]+|[ \t\u00a0]+\\z","",value,perl=TRUE)
  pattern<-if(is.null(declared_pattern))NULL else date_patterns("date-patterns-1.3")$patterns[[declared_pattern]]
  if(!is.null(pattern)&&!is.null(date_order)&&!identical(pattern$order,date_order))return(blocked("Conflicting saved date-order declarations; unchanged.","ambiguous"))
  full<-"\\A([0-9]{1,4}[-/.][0-9]{1,2}[-/.][0-9]{1,4})(?:[T ]([0-9]{2}:[0-9]{2}(?::[0-9]{2}(?:[.,][0-9]+)?)?(?:Z|[+-][0-9]{2}:[0-9]{2})?))?\\z"
  parts<-regmatches(value,regexec(full,value,perl=TRUE))[[1]]
  if(!length(parts))return(blocked("Unsupported or incomplete date/time. No components, century or zone are inferred."))
  date<-parts[2];clock<-if(length(parts)>=3L)parts[3] else ""
  first<-regmatches(date,regexec("\\A([0-9]{4})([-/.])([0-9]{1,2})\\2([0-9]{1,2})\\z",date,perl=TRUE))[[1]]
  candidates<-list();order_reason<-"Explicit four-digit year-first date."
  if(length(first)) {
    candidates<-list(list(year=first[2],month=first[4],day=first[5]))
  } else {
    last<-regmatches(date,regexec("\\A([0-9]{1,2})([-/.])([0-9]{1,2})\\2([0-9]{4})\\z",date,perl=TRUE))[[1]]
    if(!length(last))return(blocked("A complete date and four-digit year are required; no century is inferred.","ambiguous"))
    order<-if(!is.null(date_order)&&date_order%in%c("DMY","MDY"))date_order else
      if(!is.null(pattern)&&identical(pattern$kind,"single")&&pattern$order%in%c("DMY","MDY"))pattern$order else NULL
    orders<-if(is.null(order))c("DMY","MDY") else order
    candidates<-lapply(orders,function(o)list(year=last[5],month=if(o=="DMY")last[4] else last[2],day=if(o=="DMY")last[2] else last[4]))
    order_reason<-if(is.null(order))"Only one valid numeric date interpretation." else paste("Saved confirmed",order,"order.")
  }
  assessments<-lapply(candidates,calendar_full_date_assessment)
  valid<-vapply(assessments,function(a)identical(a$calendar_status,"valid"),logical(1))
  if(!any(valid))return(blocked(paste("Invalid Gregorian calendar date:",assessments[[1]]$explanation),"invalid"))
  canonical<-unique(vapply(candidates[valid],function(c)sprintf("%04d-%02d-%02d",as.integer(c$year),as.integer(c$month),as.integer(c$day)),character(1)))
  if(length(canonical)!=1L)return(blocked("Ambiguous day/month order; the entire original value is preserved.","ambiguous"))
  id<-"ymd-dash"
  if(nzchar(clock)) {
    t<-regmatches(clock,regexec("\\A([0-9]{2}):([0-9]{2})(?::([0-9]{2})([.,][0-9]+)?)?(Z|[+-][0-9]{2}:[0-9]{2})?\\z",clock,perl=TRUE))[[1]]
    if(!length(t)||as.integer(t[2])>23L||as.integer(t[3])>59L||(nzchar(t[4])&&as.integer(t[4])>59L))return(blocked("Invalid time; no rollover or replacement is inferred.","invalid"))
    zone<-t[6]
    if(nzchar(zone)&&zone!="Z") {
      h<-as.integer(substr(zone,2L,3L));m<-as.integer(substr(zone,5L,6L))
      if(h>14L||m>59L||(h==14L&&m!=0L))return(blocked("Invalid time-zone offset; unchanged.","invalid"))
    }
    canonical<-paste0(canonical,"T",clock);id<-"timestamp-preserved"
  }
  changed<-!identical(original,canonical)
  reason<-paste(order_reason,if(id=="timestamp-preserved")"Time, fractional precision and time zone are preserved exactly." else "Date-only precision is preserved; no time is added.")
  if(changed&&!identical(value,original))reason<-paste(reason,"Remove surrounding spaces, tabs or non-breaking spaces.")
  list(cleaned_value=if(changed)canonical else NULL,canonical_value=canonical,pattern_id=id,
    state=if(changed)"change" else "unchanged",reason=if(changed)reason else "Already canonical; unchanged.")
}
