# Each source summary reacts independently of the editor that supplies it.
unit_overview_source_summary <- function(table,source){
  if(is.null(source$kind)||!nzchar(source$kind))return(shiny::p("Choose a unit source"))
  label<-names(unit_source_kinds())[match(source$kind,unname(unit_source_kinds()))]
  if(source$kind=="column"){
    position<-source$position
    if(is.null(position)||length(position)!=1L||is.na(position)||position<0||position>=ncol(table$data))return(shiny::p("Select a unit column"))
    values<-table$data[[position+1L]];keys<-unique(values)
    return(shiny::tagList(lapply(keys,function(key){
      count<-if(is.na(key))sum(is.na(values)) else sum(values==key,na.rm=TRUE)
      shiny::div(paste(if(is.na(key)||!nzchar(key))"(missing unit)" else key,"·",format(count,big.mark=",",trim=TRUE),"rows"))
    }),shiny::div(class="field-help",paste("Column:",table$schema$headers[[position+1L]]))))
  }
  if(source$kind=="unknown")return(shiny::tagList(shiny::span("Not detected"),shiny::div(class="field-help","Unit unknown; remains unassessed")))
  if(source$kind=="dimensionless")return(shiny::span("Explicitly dimensionless"))
  if(source$kind%in%c("header","manual","metadata"))return(shiny::tagList(
    if(!is.null(source$expression)&&nzchar(source$expression))shiny::span(source$expression) else if(!is.null(source$table_id))shiny::span("Registered metadata source") else shiny::span("Enter the unit expression"),
    shiny::div(class="field-help",label)))
  shiny::span(label)
}
