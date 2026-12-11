unit_pairing_choice <- function(table,position,saved,hints=NULL){
  matches<-Filter(function(m)unit_mapping_matches(table,m)&&position%in%vapply(m$value_columns,`[[`,numeric(1),"position"),saved)
  source<-unit_pairing_source(table,position,saved=matches,hints=hints)
  signatures<-unique(vapply(matches,function(m)hash_text(json_text(unit_vocabulary_source(m))),character(1)))
  list(kind=if(length(signatures)>1L)"keep" else source$kind,unit_position=source$position,
    choices=c(if(length(matches))c("Keep saved source(s)"="keep"),unit_source_kinds()))
}

unit_pairing_fields_ui <- function(ns,p,table,defaults,saved){
  choices<-unit_column_choices(table$schema)
  first<-if(length(defaults$values))defaults$values[[1]] else NULL
  choice<-if(is.null(first))list(kind=if(length(suggest_unit_sources(table)$unit_columns))"column" else "unknown",
    unit_position=if(length(suggest_unit_sources(table)$unit_columns)==1L)suggest_unit_sources(table)$unit_columns[[1]] else NULL,
    choices=unit_source_kinds()) else unit_pairing_choice(table,first,saved)
  shiny::tagList(shiny::h4("Pair measurement values with their units"),
    if(isTRUE(defaults$mixed))shiny::p("This table has several saved layouts or scopes. One compatible group is restored here; other associations are retained unless explicitly reassigned."),
    shiny::selectInput(ns(paste0(p,"layout")),"Dataset layout",c("Wide - several measurement columns"="wide","Long - one measurement value column"="long"),selected=defaults$layout),
    shiny::conditionalPanel(sprintf("input['%s'] === 'long'",ns(paste0(p,"layout"))),
      shiny::selectInput(ns(paste0(p,"long_value")),"Measurement value column",c("Select a value column"="",choices),selected=if(is.null(first))"" else as.character(first)),
      shiny::selectInput(ns(paste0(p,"type_column")),"Measurement-type column (optional)",c("No type column - review this value field as one measurement"="",choices),
        selected=if(is.null(defaults$type_position))"" else as.character(defaults$type_position)),
      shiny::uiOutput(ns("type_selection")),
      shiny::selectInput(ns(paste0(p,"long_kind")),"Where is the unit recorded?",choice$choices,selected=choice$kind),
      shiny::conditionalPanel(sprintf("input['%s'] === 'column'",ns(paste0(p,"long_kind"))),
        shiny::selectInput(ns(paste0(p,"long_unit")),"Unit column",c("Select a unit column"="",choices),selected=if(is.null(choice$unit_position))"" else as.character(choice$unit_position))),
      shiny::p(class="field-help","Value, type and unit are separate roles. Each selected type becomes one measurement in the review; unit columns never become measurements.")),
    shiny::conditionalPanel(sprintf("input['%s'] === 'wide'",ns(paste0(p,"layout"))),
      shiny::checkboxInput(ns(paste0(p,"show_all")),"Show all columns, including suggested unit/type/code fields",FALSE),
      shiny::uiOutput(ns("wide_values")),shiny::uiOutput(ns("pairing_rows")),
      shiny::p(class="field-help","Assign a unit source to each value field. Several fields may share one unit column. Additional saved declarations remain available in the review.")),
    shiny::h4("Original value / unit pairing preview"),
    shiny::div(class="unit-pairing-preview",shiny::tableOutput(ns("pairing_preview"))),
    shiny::p(class="field-help","Up to five applicable rows per measurement, first 100 preview rows. Original text and blank units are retained. QUDT runs later with Run checks."),
    shiny::uiOutput(ns("pairing_status")),
    shiny::p(class="field-help","Changing layout or the type-column role replaces incompatible saved scopes for the selected value fields on Save. Other fields and prior configuration revisions are retained."),
    shiny::actionButton(ns("start"),"Start / update measurement review",class="btn-primary"))
}

# Selectize sends NULL when emptied. An atomic state input distinguishes a
# deliberate empty selection from a control that has not mounted yet.
unit_pairing_selectize_options <- function(id){
  callback<-I(paste0("function(){Shiny.setInputValue(",json_text(paste0(id,"_selection")),
    ",{values:this.getValue()});}"))
  list(onInitialize=callback,onChange=callback)
}
