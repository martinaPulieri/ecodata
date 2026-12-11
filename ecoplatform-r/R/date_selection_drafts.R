# Validate the exact current controls before any configuration or operation write.
date_mapping_ui_conflict <- function(config,table_id) {
  saved<-Filter(function(m)identical(m$table$table_id,table_id)&&!is.null(m$declared_pattern),config$validation_spec$date_mappings)
  length(saved)>1L&&any(vapply(saved,function(m)!setequal(names(m$columns),"value"),logical(1)))
}

collect_date_selections <- function(input,tables,format_id) {
  patterns<-date_patterns("date-patterns-1.3")$patterns
  single_ids<-names(Filter(function(p)p$kind!="split",patterns))
  declarations<-list()
  for(i in seq_along(tables)) {
    t<-tables[[i]];if(t$status!="complete")next
    structure<-input[[paste0("info_structure_",i)]]
    if(is.null(structure))structure<-"single"
    if(length(structure)!=1L||!structure%in%c("none","single","split","split-month-year","split-year"))stop("Select a valid date structure")
    if(structure=="none")next
    label<-if(is.null(t$member))paste("table",i) else t$member
    checked<-function(value,role){
      if(!is.character(value)||length(value)!=1L||!grepl("^(0|[1-9][0-9]*)$",value)||as.numeric(value)>=length(t$schema$headers))
        stop(paste("Select a valid",role,"column for",label))
      as.numeric(value)
    }
    roles<-date_structure_roles(structure)
    if(length(roles)) {
      cols<-stats::setNames(vapply(roles,function(role)checked(input[[paste0("info_",role,"_",i)]],role),numeric(1)),roles)
      if(anyDuplicated(cols))stop(paste("Select different columns for each date component in",label))
      expected<-switch(structure,split="split-numeric",`split-month-year`="split-month-year",`split-year`="split-year")
      pattern<-input[[format_id(i,"components")]]
      if(!is.character(pattern)||length(pattern)!=1L||!identical(pattern,expected))stop(paste("Choose a date format matching the selected components for",label))
      declarations[[length(declarations)+1L]]<-list(table_id=t$table_id,columns=cols,pattern_id=pattern)
    } else {
      fields<-input[[paste0("info_fields_",i)]]
      if(is.character(fields))fields<-fields[nzchar(fields)]
      if(!is.character(fields)||!length(fields))stop(paste("Select a date column for",label,"or choose No date fields"))
      if(anyDuplicated(fields))stop(paste("Select distinct date columns for",label))
      for(field in fields) {
        column<-checked(field,"date")
        pattern<-input[[format_id(i,column)]]
        if(!is.character(pattern)||length(pattern)!=1L||!pattern%in%single_ids)stop(paste("Choose a date format for every selected date column in",label))
        declaration<-list(table_id=t$table_id,columns=c(value=column),pattern_id=pattern)
        if(date_pattern_has_short_year(patterns[[pattern]]))
          declaration$century_policy<-collect_century_policy(input,format_id(i,column))
        declarations[[length(declarations)+1L]]<-declaration
      }
    }
  }
  declarations
}
