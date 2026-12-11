# CAL-1.0 core. Only matched supplied components reach integer arithmetic.
# No Date/POSIXct coercion or source correction; centuries require explicit policy.
calendar_range_issues <- function(components) {
  bounds<-list(year=c(1L,9999L),month=c(1L,12L),day=c(1L,31L))
  messages<-list(year="Year must be between 0001 and 9999.",
    month="Month must be between 1 and 12.",day="Day must be between 1 and 31.")
  issues<-list()
  for(role in intersect(c("year","month","day"),names(components))) {
    value<-components[[role]]$value;range<-bounds[[role]]
    if(value<range[[1]]||value>range[[2]])issues[[length(issues)+1L]]<-
      list(component=role,code=paste0(role,"_out_of_range"),message=messages[[role]])
  }
  issues
}

calendar_partial_assessment <- function(original,precision) {
  components<-lapply(original,function(value)list(original=value,value=as.integer(value)))
  issues<-calendar_range_issues(components)
  list(calendar_status=if(length(issues))"invalid" else "valid",components=components,issues=issues,
    reason=if(length(issues))issues[[1]]$code else
      if(precision=="month")"calendar_month_year_valid" else "calendar_year_valid",
    explanation=if(length(issues))paste(vapply(issues,`[[`,character(1),"message"),collapse=" ") else
      if(precision=="month")"The supplied year and month are valid; no day was supplied or inferred." else
        "The supplied year is valid; no month or day was supplied or inferred.")
}

calendar_full_date_assessment <- function(original) {
  components<-lapply(original,function(value)list(original=value,value=as.integer(value)))
  year<-components$year$value;month<-components$month$value;day<-components$day$value
  issues<-calendar_range_issues(components)
  add<-function(component,code,message)issues[[length(issues)+1L]]<<-
    list(component=component,code=code,message=message)
  year_ok<-year>=1L&&year<=9999L
  month_ok<-month>=1L&&month<=12L
  day_ok<-day>=1L&&day<=31L
  days<-NULL
  if(year_ok&&month_ok) {
    leap<-year%%4L==0L&&(year%%100L!=0L||year%%400L==0L)
    days<-c(31L,if(leap)29L else 28L,31L,30L,31L,30L,31L,31L,30L,31L,30L,31L)[[month]]
    if(day_ok&&day>days) {
      months<-c("January","February","March","April","May","June","July","August",
        "September","October","November","December")
      add("day","day_exceeds_month_length",paste(months[[month]],original$year,"has",days,"days."))
    }
  }
  list(calendar_status=if(length(issues))"invalid" else "valid",components=components,
    days_in_month=days,issues=issues,
    reason=if(length(issues))issues[[1]]$code else "calendar_date_valid",
    explanation=if(length(issues))paste(vapply(issues,`[[`,character(1),"message"),collapse=" ") else
      "The supplied calendar-date components are valid under Gregorian rules.")
}

calendar_single_components <- function(value,pattern) {
  roles<-switch(pattern$order,YMD=c("year","month","day"),
    DMY=c("day","month","year"),MDY=c("month","day","year"))
  parts<-strsplit(value,pattern$separator,fixed=TRUE)[[1]]
  stats::setNames(as.list(parts),roles)[c("year","month","day")]
}

#' Check calendar validity after explicit date-format confirmation
#'
#' Steps 2 and 3 of CAL-1.0: a pure calendar checker, independent of Shiny, repository
#' writes and existing lexical-only runners. Missing/incomplete values, unconfirmed
#' formats and mismatches never receive a calendar verdict. Two-digit years without
#' an explicit century policy are not fully assessable. Month/year and year-only assessments check only supplied
#' components and retain their precision; no missing month or day is inferred.
#' Supported timestamp/interval checks cover calendar-date components only.
#' @param original_values Named decoded character values: value, day/month/year,
#'   month/year or year. Original strings, whitespace and leading zeros are retained.
#' @param declared_pattern Exact selected ID from the pinned date-pattern catalogue,
#'   or NULL when no format has been chosen. Unknown IDs are not assessed.
#' @param confirmed Explicit scalar logical confirmation; defaults to FALSE.
#' @param pattern_version Exact immutable date-pattern catalogue version.
#' @param century_policy Optional explicit per-field policy; NULL means unspecified.
#' @return Plain assessment with separate format/calendar outcomes, precision,
#'   scope, explanations, temporary numeric components and original strings.
#'   This core does not enable calendar checks in existing app runs or saved results.
#' @export
check_date_calendar <- function(original_values,declared_pattern=NULL,confirmed=FALSE,
  pattern_version="date-patterns-1.3",century_policy=NULL) {
  catalogue<-date_patterns(pattern_version)
  calendar_date_from_catalogue(original_values,declared_pattern,confirmed,catalogue,century_policy)
}

# Future run integration can reuse one verified catalogue per mapping, rather
# than rereading immutable definitions for every source row.
calendar_date_from_catalogue <- function(original_values,declared_pattern,confirmed,catalogue,century_policy=NULL) {
  century_policy<-validate_century_policy(century_policy)
  if(!(is.list(original_values)||is.character(original_values))||is.object(original_values))
    stop("Original values must be named decoded strings")
  values<-as.list(original_values);roles<-names(values)
  if(is.null(roles)||anyDuplicated(roles)||
    !(setequal(roles,"value")||setequal(roles,"year")||setequal(roles,c("month","year"))||
      setequal(roles,c("day","month","year"))))stop("Original values require value or named date component roles")
  lapply(values,function(value)scalar_text(value,"original text",empty=TRUE))
  if(!is.logical(confirmed)||length(confirmed)!=1L||is.na(confirmed))stop("Invalid confirmed flag")
  if(!is.null(declared_pattern))scalar_text(declared_pattern,"declared pattern")
  patterns<-catalogue$patterns
  pattern<-if(is.null(declared_pattern))NULL else patterns[[declared_pattern]]
  if(!is.null(century_policy)&&!is.null(pattern)&&!date_pattern_has_short_year(pattern))
    stop("A century policy requires a declared two-digit year format")
  split<-!setequal(roles,"value")
  precision<-if(!is.null(pattern)) {
    if(identical(pattern$kind,"partial"))if(identical(pattern$format,"YYYY"))"year" else "month" else
      if(identical(pattern$kind,"split"))if("day"%in%names(pattern$widths))"day" else
        if("month"%in%names(pattern$widths))"month" else "year" else "day"
  } else NULL
  scope<-if(is.null(pattern))NULL else if(precision%in%c("year","month"))"partial_date" else
    switch(pattern$kind,timestamp="timestamp_date",interval="interval_dates","date")
  base<-list(contract_version="calendar-date-assessment-0.2",engine_version="calendar-dates-core-0.3",
    policy_version="CAL-1.1",calendar_system="proleptic_gregorian",century_policy=century_policy,year_resolution=NULL,
    pattern_catalogue_version=catalogue$catalogue_version,declared_pattern=declared_pattern,
    confirmed=confirmed,pattern=pattern,original_values=values,precision=precision,scope=scope,
    components=NULL,days_in_month=NULL,issues=list(),endpoints=NULL,
    value_conversion=FALSE,time_validation=FALSE,interval_order_validation=FALSE)
  finish<-function(format_status,calendar_status="not_assessed",classification="not_assessed",
    reason,explanation,extra=list()) {
    result<-c(base,list(format_status=format_status,calendar_status=calendar_status,
      classification=classification,reason=reason,explanation=explanation))
    for(key in names(extra))result[key]<-extra[key]
    contract_copy(result)
  }
  # A binding/structure failure is a configuration prerequisite, never a data
  # missingness, mismatch or impossible-date finding.
  if(!is.null(pattern)&&(identical(pattern$kind,"split")!=split||
    split&&!setequal(roles,names(pattern$widths))))
    return(finish("not_assessed",reason="column_structure_mismatch",
      explanation="Selected field roles do not match the declared date structure."))
  blanks<-vapply(values,blank_contract_value,logical(1))
  if(all(blanks))return(finish("missing",classification="missing",reason="missing_values",
    explanation="All required date values are blank; calendar checks were not run."))
  if(split&&any(blanks))return(finish("incomplete",classification="incomplete",reason="missing_components",
    explanation=paste("Required components are blank:",paste(roles[blanks],collapse=", "))))
  if(!confirmed||is.null(declared_pattern))return(finish("not_assessed",reason="format_not_confirmed",
    explanation="Confirm the date format before calendar assessment."))
  if(is.null(pattern))return(finish("not_assessed",reason="unsupported_format",
    explanation="The declared format is not in the selected pattern catalogue."))
  if(!date_pattern_match(values,pattern))return(finish("mismatch",classification="format_mismatch",
    reason="format_mismatch",explanation="The original values do not match the exact confirmed format."))
  short_year<-date_pattern_has_short_year(pattern)
  if(short_year&&(is.null(century_policy)||century_policy$mode=="unspecified"))
    return(finish("matched","not_fully_assessable","not_fully_assessable","century_unspecified",
      "Two-digit years require an approved century policy; no century was inferred."))
  if(precision%in%c("year","month")) {
    components<-if(split)values[if(precision=="month")c("year","month") else "year"] else
      if(precision=="year")list(year=values$value) else
        stats::setNames(as.list(strsplit(values$value,pattern$separator,fixed=TRUE)[[1]]),c("year","month"))
    assessment<-calendar_partial_assessment(components,precision)
    return(finish("matched",assessment$calendar_status,
      if(assessment$calendar_status=="invalid")"impossible_date" else
        if(precision=="month")"valid_month_year" else "valid_year",
      assessment$reason,assessment$explanation,assessment[c("components","issues")]))
  }
  if(identical(pattern$kind,"interval")) {
    parts<-strsplit(values$value,pattern$separator,fixed=TRUE)[[1]]
    endpoint_patterns<-lapply(unlist(pattern$endpoint_patterns),function(id)patterns[[id]])
    if(length(parts)!=2L||length(endpoint_patterns)!=2L||
      any(vapply(endpoint_patterns,function(p)is.null(p)||!identical(p$kind,"single"),logical(1))))
      return(finish("matched",reason="unsupported_format",explanation="Interval endpoint definitions are unsupported."))
    endpoints<-stats::setNames(lapply(seq_len(2),function(i) {
      a<-calendar_full_date_assessment(calendar_single_components(parts[[i]],endpoint_patterns[[i]]))
      c(list(original_value=parts[[i]]),a)
    }),c("start","end"))
    invalid<-vapply(endpoints,function(a)a$calendar_status=="invalid",logical(1))
    issues<-unlist(lapply(names(endpoints),function(name)lapply(endpoints[[name]]$issues,
      function(issue)c(list(endpoint=name),issue))),recursive=FALSE)
    return(finish("matched",if(any(invalid))"invalid" else "valid",
      if(any(invalid))"impossible_date" else "valid_date_components",
      if(any(invalid))"invalid_interval_date_component" else "calendar_date_components_valid",
      if(any(invalid))paste(vapply(names(endpoints)[invalid],function(name)
        paste0(name,": ",endpoints[[name]]$explanation),character(1)),collapse=" ") else
          "Both calendar-date endpoints are valid; interval ordering was not assessed.",
      list(endpoints=endpoints,issues=issues)))
  }
  components<-if(split)values[c("year","month","day")] else
    if(identical(pattern$kind,"timestamp")) {
      date_pattern<-patterns[[pattern$date_pattern]]
      if(is.null(date_pattern)||!identical(date_pattern$kind,"single"))
        return(finish("matched",reason="unsupported_format",explanation="Timestamp date definition is unsupported."))
      calendar_single_components(substr(values$value,1L,10L),date_pattern)
    } else calendar_single_components(values$value,pattern)
  resolution<-NULL
  if(short_year) {
    resolution<-resolve_calendar_year(components$year,century_policy)
    components$year<-sprintf("%04d",resolution$interpreted_year)
  }
  assessment<-calendar_full_date_assessment(components)
  if(!is.null(resolution)) {
    assessment$components$year$original<-resolution$original_year
    base$year_resolution<-resolution
    assessment$explanation<-paste(assessment$explanation,
      sprintf("Year %s was assessed as %04d (%s). Original value preserved.",
        resolution$original_year,resolution$interpreted_year,century_policy_label(century_policy)))
  }
  valid<-assessment$calendar_status=="valid"
  finish("matched",assessment$calendar_status,
    if(!valid)"impossible_date" else if(identical(scope,"timestamp_date"))"valid_date_component" else "valid_date",
    assessment$reason,if(valid&&identical(scope,"timestamp_date"))
      "The timestamp's calendar date is valid; time and timezone validity were not assessed." else assessment$explanation,
    assessment[c("components","days_in_month","issues")])
}
