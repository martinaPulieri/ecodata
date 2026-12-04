parser_form_settings <- function(input,fallback) {
  values<-lapply(names(fallback),function(k)if(is.null(input[[k]]))fallback[[k]] else input[[k]])
  validate_parser(stats::setNames(values,names(fallback)))
}

parser_settings_label <- function(parser)paste("Encoding:",parser$encoding,"— delimiter:",
  switch(parser$delimiter,","="comma",";"="semicolon","\t"="tab","|"="pipe"),
  "— decimal mark:",parser$decimal_mark,"— quoting:",if(nzchar(parser$quote))"double quotes" else "none")

# Same grouped-option pattern as date column/format suggestions. Ranking changes
# presentation only; values and the selected manual setting remain unchanged.
parser_dropdown_choices <- function(key,detection=NULL) {
  choices<-switch(key,delimiter=c("Comma (,)"=",","Semicolon (;)"=";",Tab="\t","Pipe (|)"="|"),
    encoding=c("UTF-8"="UTF-8","windows-1252"="windows-1252",latin1="latin1","UTF-16LE"="UTF-16LE","UTF-16BE"="UTF-16BE"),
    decimal_mark=c("Dot (.)"=".","Comma (,)"=","),quote=c("Double quotes"='"',None=""))
  evidence<-detection[[key]]
  suggested<-switch(key,
    encoding=c(if(isTRUE(evidence$status%in%c("detected","manual")))evidence$value,unlist(evidence$candidates,use.names=FALSE)),
    delimiter=c(evidence$suggested,if(identical(evidence$status,"detected"))evidence$value,
      vapply(Filter(function(x)is.list(x)&&isTRUE(x$consistent),evidence$candidates),`[[`,character(1),"value")),
    decimal_mark={
      counts<-c(","=if(is.null(evidence$counts$comma))0L else evidence$counts$comma,
        "."=if(is.null(evidence$counts$dot))0L else evidence$counts$dot)
      c(evidence$suggested,if(identical(evidence$status,"detected"))evidence$value,names(sort(counts[counts>0L],decreasing=TRUE)))
    },character())
  suggested<-unique(as.character(suggested));suggested<-suggested[suggested%in%choices]
  if(!length(suggested))return(choices)
  noun<-switch(key,encoding="encodings",delimiter="delimiters",decimal_mark="decimal marks")
  groups<-stats::setNames(list(choices[match(suggested,choices)]),paste("Suggested",noun))
  other<-choices[!choices%in%suggested]
  if(length(other))groups[[paste("Other",noun)]]<-other
  groups
}

parser_dropdown_help <- function(key,detection,parser) {
  if(is.null(detection))return(NULL)
  evidence<-detection[[key]]
  status<-evidence$status
  text<-if(key=="encoding"&&isTRUE(status%in%c("compatible","ambiguous")))
    if(status=="compatible")"Compatible candidates are suggested above; select the intended encoding to confirm." else
      "Suggested candidates decode differently; choose the intended encoding." else
    if(!is.null(status)&&status=="incompatible")"The current selection conflicts with the sample. Review the suggested alternatives." else {
      origin<-detection$origins[[key]]
      if(!identical(parser[[key]],detection$parser[[key]]))origin<-"manual"
      if(is.null(origin))origin<-if(isTRUE(status%in%c("detected","manual")))status else "default"
      switch(origin,manual="Manually selected.",detected="Suggested from the sample.","Current default; no confirmed suggestion.")
    }
  decimal_status<-if(is.null(evidence$evidence_status))status else evidence$evidence_status
  if(key=="encoding"&&isTRUE(status%in%c("unsupported","identified_but_invalid","incompatible","unresolved"))&&
    !is.null(detection$message))text<-detection$message
  if(key=="quote")text<-"Configured text quoting; original field values are preserved."
  if(key=="decimal_mark"&&isTRUE(decimal_status%in%c("mixed","ambiguous")))text<-paste(text,
    if(decimal_status=="mixed")"Mixed decimal marks in the sample; choose the expected mark. Values stay unchanged." else
      "Decimal/thousands grouping is ambiguous; choose the expected mark. Values stay unchanged.")
  shiny::p(class="field-help",text)
}

preview_feedback <- function(inspection,rid,prefix) {
  selected<-Filter(function(r)identical(r$resource_id,rid),inspection$resources)
  ready<-length(selected)==1L&&identical(selected[[1]]$status,"ready")
  limited<-any(vapply(inspection$resources,function(r)!identical(r$status,"ready"),logical(1)))
  usable<-length(selected)==1L&&length(selected[[1]]$tables)>0L
  if(!ready&&usable)return(list(kind="warning",message=paste(prefix,"Partial preview available. Review the readable/unreadable table list and any settings requiring confirmation before continuing.")))
  if(!ready)return(list(kind="warning",message=paste(prefix,"The preview could not be generated for the selected file. Review the diagnostic and reading settings below.")))
  if(limited)return(list(kind="warning",message=paste(prefix,"Preview available for the selected file; other resources have reading limitations. Review each resource before continuing.")))
  list(kind="success",message=paste(prefix,"Preview generated from the bounded sample; no scientific checks were run. Review the preview, then select Next."))
}
