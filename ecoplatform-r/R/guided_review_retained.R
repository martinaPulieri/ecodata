# Display only settings captured from the exact validated submission draft.
guided_review_display_rows <- function(item,request) {
  rows<-list();ts<-request$preparation$tables
  add<-function(label,value){
    if(is.null(value)||!length(value))return()
    if(is.list(value))value<-paste(unlist(value,use.names=FALSE),collapse="; ")
    rows[[length(rows)+1L]]<<-data.frame(Setting=label,Value=paste(value,collapse="; "),stringsAsFactors=FALSE)
  }
  table_for<-function(id){found<-Filter(function(t)identical(t$table_id,id),ts);if(length(found))found[[1]] else NULL}
  fields<-function(t,positions){
    ps<-as.integer(unlist(positions,use.names=FALSE));ps<-ps[!is.na(ps)]
    if(is.null(t))return(paste(ps+1L,collapse="; "))
    ps<-ps[ps>=0L&ps<length(t$schema$headers)]
    paste(unlist(t$schema$headers)[ps+1L],collapse="; ")
  }
  extras<-function(value,prefix=""){
    if(!is.list(value)){add(prefix,value);return()}
    for(name in names(value)){
      label<-paste(prefix,gsub("_"," ",name),sep=if(nzchar(prefix))" · " else "")
      if(is.list(value[[name]])&&!is.null(names(value[[name]])))extras(value[[name]],label) else add(label,value[[name]])
    }
  }
  values<-item$values
  if(item$family=="dates"){
    if(identical(values$structure,"none"))add("Date fields","No date fields (explicit selection)") else for(d in values){
      t<-table_for(d$table_id)
      for(role in names(d$columns))add(if(role=="value")"Date field" else paste(tools::toTitleCase(role),"field"),fields(t,d$columns[[role]]))
      pattern<-date_patterns("date-patterns-1.3")$patterns[[d$pattern_id]]
      add("Date format",if(is.null(pattern))d$pattern_id else pattern$format)
      if(!is.null(d$century_policy))add("Century policy",century_policy_label(d$century_policy))
      if(!is.null(t))for(p in as.integer(unlist(d$columns)))add(paste("Original values ·",fields(t,p)),utils::head(t$data[[p+1L]],3L))
    }
  } else if(item$family=="geography"){
    if(!length(values$declarations))add("Coordinate groups","0 (explicit selection)")
    for(d in values$declarations){
      t<-table_for(d$table_id);add("Coordinate group",d$group_id)
      for(role in names(d$columns))add(paste("Field ·",gsub("_"," ",role)),fields(t,d$columns[[role]]))
      add("Geodetic datum",if(identical(d$crs$mode,"unknown"))"Not supplied" else if(d$crs$mode=="column")"Declared in each record" else d$crs$value)
      extras(d[intersect(c("locality","environment_values","missing_markers","country_context","territorial_expectation","spatial_margins"),names(d))])
    }
    add("Geographic reference folder",if(is.null(values$reference_root)||!nzchar(values$reference_root))"Not supplied" else values$reference_root)
  } else if(item$family=="duplicate_check"){
    for(entry in values$tables)for(d in entry$comparisons){
      t<-table_for(entry$table_id);add("Comparison",d$name)
      add("Compared columns",if(d$mode=="entire")paste("Entire row:",fields(t,seq_along(t$schema$headers)-1L)) else fields(t,d$columns))
      add("Blank values",if(d$blank_policy=="literal")"Compare literally and flag" else "Skip rows with a selected blank")
      add("Display record IDs",fields(t,d$display_id_columns))
    }
  } else if(item$family=="units"){
    for(m in values$mappings){
      t<-table_for(m$table$table_id);s<-m$source
      add("Measurement fields",vapply(m$value_columns,`[[`,character(1),"original_header"))
      kinds<-unit_source_kinds();label<-names(kinds)[match(s$kind,unname(kinds))];add("Unit source",label)
      if(!is.null(s$position))add(if(s$kind=="lookup")"Measurement code column" else "Unit field",fields(t,s$position))
      add("Unit expression",s$expression);add("Source reference",s$reference)
      linked<-if(is.null(s$table_id))NULL else table_for(s$table_id)
      if(!is.null(linked))add("Linked source table",if(is.null(linked$member))linked$resource_id else linked$member)
      if(!is.null(s$unit_position))add("Unit-expression column",fields(linked,s$unit_position))
      if(!is.null(s$key_position))add("Dictionary key column",fields(linked,s$key_position))
      add("Metadata source row",s$row);extras(m$scope,"Scope")
      add("Reference catalogue","QUDT")
    }
    if(!length(values$mappings))add("Measurement fields","No measurement associations selected")
  } else if(item$family=="categories"){
    for(d in values$declarations){
      add("Category field",fields(table_for(d$table_id),d$position));add("Membership mode",d$mode)
      add("Vocabulary",d$acronym);add("Allowed-term scope",d$scope);add("Consistency checks",d$consistency)
    }
  } else if(item$family=="taxonomy"){
    for(m in values$mappings){
      t<-table_for(m$table$table_id);add("Scientific name fields",fields(t,m$name_positions))
      add("Name source",if(m$source_mode=="headers")"Column headers" else "Column values")
      add("Genus field",fields(t,m$genus_position));add("Rank field",fields(t,m$rank_position))
      extras(m[intersect(c("precision","compare_spellings"),names(m))])
    }
  } else if(item$family=="reading"){
    for(q in values$questions){add("Information type",gsub("_"," ",q$type));add("Explanation",q$reason);add("Status",q$status)}
    for(t in values$unreadable)add("Reading limitation",t$reason)
  } else add("Reviewed information","No additional semantic information required for this check")
  if(!length(rows))add("Reviewed settings","No additional fields were selected. See the run's assessment coverage.")
  do.call(rbind,rows)
}

guided_review_readonly_ui <- function(rows) {
  if(is.null(rows))return(NULL)
  shiny::div(class="guided-readonly-settings",lapply(seq_len(nrow(rows)),function(i)
    shiny::tags$label(class="guided-readonly-field",shiny::span(rows$Setting[[i]]),
      if(nchar(rows$Value[[i]])>120L)shiny::tags$textarea(class="form-control",readonly=NA,rows=3,rows$Value[[i]]) else
        shiny::tags$input(type="text",class="form-control",readonly=NA,value=rows$Value[[i]]))))
}
