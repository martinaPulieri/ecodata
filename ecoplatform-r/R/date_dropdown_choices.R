# Ranked hints affect option order only; every original column remains selectable.
ranked_component_column_choices <- function(schema,hints,structure,role) {
  groups<-Filter(function(g)identical(g$structure,structure),hints$component_groups$groups)
  positions<-unique(vapply(groups,function(g)as.character(g$columns[[role]]$position),character(1)))
  if(structure=="split-year") {
    fields<-Filter(function(f)!isTRUE(f$component_header$excluded)&&
      (role%in%unlist(f$component_header$roles)||role%in%unlist(f$component_values$candidate_roles)),hints$fields)
    positions<-vapply(fields,function(f)as.character(f$position),character(1))
  }
  choices<-column_choices(schema)
  if(!length(positions))return(choices)
  out<-list("Suggested columns"=choices[match(positions,choices)])
  other<-choices[!choices%in%positions]
  if(length(other))out[["Other columns"]]<-other
  out
}

ranked_date_format_choices <- function(hint,patterns,allowed) {
  suggested<-unique(as.character(unlist(c(hint$candidates,hint$observed_candidates),use.names=FALSE)))
  suggested<-suggested[suggested%in%allowed]
  labels<-stats::setNames(allowed,vapply(patterns[allowed],`[[`,character(1),"format"))
  if(!length(suggested))return(labels)
  out<-list("Suggested formats"=labels[match(suggested,labels)])
  other<-labels[!labels%in%suggested]
  if(length(other))out[["Other formats"]]<-other
  out
}
