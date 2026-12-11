date_century_input_id <- function(format_id,part)paste0(format_id,"_century_",part)

# Disable the actual input, so selectize also starts in the disabled state.
date_control_disabled <- function(tag,disabled=TRUE) {
  if(inherits(tag,"shiny.tag")) {
    if(tag$name%in%c("select","input","textarea","button"))
      tag$attribs$disabled<-if(disabled)"disabled" else NULL
    tag$children<-lapply(tag$children,date_control_disabled,disabled=disabled)
  } else if(is.list(tag))tag[]<-lapply(tag,date_control_disabled,disabled=disabled)
  tag
}

date_controls_script <- function()shiny::singleton(shiny::includeScript(
  system.file("www","date-controls.js",package="ecodata",mustWork=TRUE)))

date_placeholder_format_ui <- function(ns,id)shiny::tagList(
  date_control_disabled(shiny::selectInput(ns(id),"Date format",c("Choose a format"=""))),
  shiny::p(class="field-help","Select a date field first."))

# Keep the first response complete while Shiny binds dependent outputs.
date_controls_output <- function(id,placeholder)shiny::uiOutput(id,
  container=function(...)shiny::div(...,placeholder))

collect_century_policy <- function(input,format_id) {
  mode<-input[[date_century_input_id(format_id,"mode")]]
  if(is.null(mode))mode<-"unspecified"
  policy<-list(mode=mode)
  if(identical(mode,"fixed")) {
    value<-input[[date_century_input_id(format_id,"base")]]
    if(is.character(value)&&length(value)==1L&&grepl("^[0-9]{1,4}$",value))value<-as.numeric(value)
    policy$century<-value
  }
  if(identical(mode,"cutoff"))policy$cutoff<-input[[date_century_input_id(format_id,"cutoff")]]
  validate_century_policy(policy)
}

date_century_policy_ui <- function(ns,format_id,policy=NULL,draft=list(),pattern_id=NULL,available=TRUE) {
  policy<-validate_century_policy(policy)
  mode<-if(is.null(policy))"unspecified" else policy$mode
  base<-if(is.null(policy$century))2000 else policy$century
  cutoff<-if(is.null(policy$cutoff))49 else policy$cutoff
  # Rendering must not validate away an unfinished edit. Run checks validates
  # the selected policy; hidden controls also retain their separate draft values.
  if(!is.null(draft$mode))mode<-draft$mode
  if(!is.null(draft$base))base<-suppressWarnings(as.numeric(draft$base))
  if(!is.null(draft$cutoff))cutoff<-draft$cutoff
  id<-function(part)ns(date_century_input_id(format_id,part))
  centuries<-sort(unique(c(1800,1900,2000,base[is.finite(base)])))
  pattern<-if(is.null(pattern_id))NULL else date_patterns("date-patterns-1.3")$patterns[[pattern_id]]
  enabled<-isTRUE(available)&&date_pattern_has_short_year(pattern)
  short_ids<-names(Filter(date_pattern_has_short_year,date_patterns("date-patterns-1.3")$patterns))
  help<-if(!available)"Select a date field first." else if(!enabled)
    "Century settings apply to two-digit year formats (YY)." else if(mode=="unspecified")
      "No century will be inferred. Calendar assessment remains Not fully assessable." else
        "Original values remain unchanged."
  shiny::tagList(date_controls_script(),shiny::div(class="date-century-controls",
    `data-date-century`="",`data-available`=if(available)"true" else "false",
    `data-format-input`=ns(format_id),`data-short-patterns`=paste(short_ids,collapse="|"),
    `data-policy-input`=id("mode"),`data-base-input`=id("base"),`data-cutoff-input`=id("cutoff"),
    shiny::div(class="date-century-row",
      shiny::div(date_control_disabled(shiny::selectInput(id("mode"),"Century policy",
        c("Unspecified (default)"="unspecified","Fixed century"="fixed","Explicit cutoff"="cutoff"),selected=mode),!enabled)),
      shiny::div(date_control_disabled(shiny::selectInput(id("base"),"Century range",stats::setNames(as.character(centuries),
        sprintf("%04d–%04d",centuries,centuries+99)),selected=as.character(base)),!enabled||mode!="fixed"))),
    shiny::p(class="field-help",`data-date-century-help`="",help),
    date_control_disabled(shiny::numericInput(id("cutoff"),"Cutoff value",value=cutoff,min=0,max=98,step=1),
      !enabled||mode!="cutoff"),
    shiny::p(class="field-help","Explicit cutoff only: 00 through the cutoff use 2000–2099. Higher years use 1900–1999.")))
}
