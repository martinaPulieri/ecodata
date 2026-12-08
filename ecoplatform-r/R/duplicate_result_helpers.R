duplicate_precision_label <- function(record) {
  if(identical(record$contract_version,"user-duplicate-group-1.0"))return("Exact selected values")
  if(identical(record$family,"duplicates"))return(if(identical(record$rule_id,"DUP-01"))"All source columns" else "All non-ID source columns")
  if(identical(record$classification,"insufficient"))return("Insufficient essential information")
  if(is.null(record$spatial_precision))return("Not recorded (historical run)")
  if(identical(record$spatial_precision,"coordinates_datum_unknown"))return("Less precise reference: coordinates with missing datum")
  if(identical(record$spatial_precision,"coordinates"))"Locality and coordinates" else
    if(identical(record$comparison$location_precision,"country"))"Less precise: country only" else "Less precise: locality only"
}

duplicate_column_display <- function(record,positions) {
  positions<-unlist(positions,use.names=FALSE)
  paste0(paste(vapply(utils::head(positions,20L),function(p)
    paste0("[",p+1L,"] ",structure_visible_text(record$headers[[p+1L]],64L)),character(1)),collapse="; "),
    if(length(positions)>20L)paste0(" [first 20 of ",length(positions)," columns displayed; full saved evidence retained]") else "")
}

duplicate_member_values_display <- function(record) {
  selected<-unlist(record$comparison$columns,use.names=FALSE)
  if(identical(record$comparison$layout,"wide")){
    identity<-unlist(record$comparison$columns[setdiff(names(record$comparison$columns),"values")],use.names=FALSE)
    differences<-intersect(unlist(record$differing_columns,use.names=FALSE),unlist(record$comparison$columns$values,use.names=FALSE))
    selected<-unique(c(unlist(record$comparison$record_id_columns,use.names=FALSE),identity,differences,selected))
  }
  positions<-utils::head(selected+1L,20L)
  shown<-seq_len(min(length(record$original_rows),10L))
  text<-vapply(shown,function(i)paste0("Row ",record$row_numbers[[i]],": ",
    paste(vapply(positions,function(p)paste0("[",p,"] ",structure_visible_text(record$headers[[p]],64L),"=",
      structure_original_display(record$original_rows[[i]][[p]])),character(1)),collapse="; ")),character(1))
  paste0(paste(text,collapse=" | "),
    if(length(record$original_rows)>10L)" [first 10 members displayed; full saved evidence retained]" else "",
    if(length(selected)>20L){if(identical(record$comparison$content_mode,"all_remaining"))" [up to 20 fields displayed; identity and differing content prioritized; all context and remaining content compared and saved]" else if(identical(record$comparison$layout,"wide"))" [up to 20 fields displayed; identity and differing taxa prioritized; all selected fields compared and saved]" else " [first 20 selected columns displayed; all selected fields compared]"} else "")
}
