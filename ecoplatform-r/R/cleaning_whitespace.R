# Versioned deterministic rule. Validation remains read-only; these functions
# describe transformations for a separately approved derived version.
whitespace_rule_version <- function() "surrounding-whitespace-1.0"

# Only U+0020, U+0009 and U+00A0 are removable. Blank and multiline values keep
# their exact representation; a separate policy is needed to interpret them.
trim_whitespace_values <- function(values) {
  if (!is.character(values)) stop("Whitespace cleaning requires character values")
  result <- values
  boundary <- "[ \t\u00a0]"
  usable <- !is.na(values)
  usable[usable] <- !grepl("[\r\n\u0085\u2028\u2029]",values[usable],perl=TRUE) &
    !grepl(paste0("^",boundary,"*$"),values[usable],perl=TRUE)
  result[usable] <- gsub(paste0("^",boundary,"+|",boundary,"+$"),"",values[usable],perl=TRUE)
  result
}

# Position-based eligibility protects duplicate/empty headers. Selecting a field
# confirms its use as single-line descriptive text; name/type clues only exclude.
whitespace_columns <- function(table, configuration=list()) {
  if (!identical(table$status,"complete") || is.null(table$data) || isTRUE(table$settings_pending))
    stop("Cleaning requires a complete table with confirmed reading settings")
  headers <- as.character(unlist(table$schema$headers,use.names=FALSE))
  positions <- seq_along(headers)-1L
  reasons <- rep("Single-line text",length(headers))
  mapped_keys <- numeric()
  for (m in configuration$validation_spec$linkage_mappings) for (side in c("core","extension"))
    if (identical(m[[side]]$table$table_id,table$table_id)) mapped_keys <- c(mapped_keys,m[[side]]$column$position)
  if (!is.null(table$declaration$key$position)) mapped_keys <- c(mapped_keys,table$declaration$key$position)
  mapped_dates <- unlist(lapply(configuration$validation_spec$date_mappings,function(m)
    if(identical(m$table$table_id,table$table_id))vapply(m$columns,function(c)c$position,numeric(1))),use.names=FALSE)
  for (i in seq_along(headers)) {
    values <- table$data[[i]]
    name <- tolower(gsub("[^a-zA-Z0-9]","",headers[i]))
    term <- if(length(table$declaration$fields))vapply(Filter(function(f)
      identical(as.integer(f$position),positions[i]),table$declaration$fields),function(f)f$term,character(1)) else character()
    if(positions[i]%in%mapped_keys || grepl("(^id$|id$|key$|reference$|ref$)",name) ||
       any(grepl("(ID|Id|/id|/coreid)$",term))) reasons[i] <- "Protected identifier or reference"
    else if (positions[i]%in%mapped_dates || grepl("date|timestamp|^year$|^month$|^day$",name) ||
      any(grepl("date|time",tolower(sub("^.*/","",term))))) reasons[i] <- "Date field excluded"
    else if(any(grepl("[\r\n\u0085\u2028\u2029]",values,perl=TRUE),na.rm=TRUE)) reasons[i] <- "Multiline text excluded"
    else {
      nonblank <- trim_whitespace_values(values)
      nonblank <- nonblank[!is.na(nonblank)&!grepl("^[\\h\\v]*$",nonblank,perl=TRUE)]
      if(length(nonblank)&&all(grepl("^[+-]?(?:[0-9]+(?:[.,][0-9]*)?|[.,][0-9]+)(?:[eE][+-]?[0-9]+)?$",nonblank,perl=TRUE)))
        reasons[i] <- "Numeric field excluded"
    }
  }
  data.frame(position=positions,header=headers,label=paste0(headers," [column ",positions+1L,"]"),
    eligible=reasons=="Single-line text",reason=reasons,stringsAsFactors=FALSE)
}

whitespace_preview <- function(table, columns, configuration=list()) {
  choices <- whitespace_columns(table,configuration)
  if(!is.numeric(columns)||anyNA(columns)||any(columns!=floor(columns))||anyDuplicated(columns))
    stop("Select distinct zero-based column positions")
  if(any(!columns%in%choices$position[choices$eligible]))stop("Selected column is protected or not eligible for whitespace cleaning")
  entries <- data.frame(row_number=integer(),row_locator=character(),column_position=integer(),
    original_header=character(),original_value=character(),cleaned_value=character(),status=character(),stringsAsFactors=FALSE)
  for(position in sort(columns)) {
    values <- table$data[[position+1L]]
    cleaned <- trim_whitespace_values(values)
    blank <- !is.na(values)&nzchar(values)&grepl("^[\\h\\v]+$",values,perl=TRUE)
    changed <- !is.na(values)&!is.na(cleaned)&values!=cleaned
    internal <- !is.na(values)&grepl("[ \t\u00a0]",values,perl=TRUE)&!changed&!blank
    rows <- which(changed|blank|internal)
    entries <- rbind(entries,data.frame(row_number=rows,row_locator=table$record_ids[rows],
      column_position=rep(as.integer(position),length(rows)),original_header=rep(names(table$data)[position+1L],length(rows)),
      original_value=values[rows],cleaned_value=cleaned[rows],
      status=ifelse(changed[rows],"Trimmed",ifelse(blank[rows],"Blank - unchanged","Internal spacing kept")),stringsAsFactors=FALSE))
  }
  entries <- entries[order(entries$row_number,entries$column_position),,drop=FALSE]
  rownames(entries) <- NULL
  list(rule_version=whitespace_rule_version(),columns=as.integer(sort(columns)),entries=entries,
    changes=entries[entries$status=="Trimmed",,drop=FALSE],choices=choices)
}

whitespace_visible <- function(value) {
  if(is.na(value))return("<missing>")
  value <- gsub("\t","⇥",value,fixed=TRUE)
  value <- gsub("\u00a0","⍽",value,fixed=TRUE)
  gsub(" ","·",value,fixed=TRUE)
}
