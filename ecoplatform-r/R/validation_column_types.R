# Observed representations only: no conversion to R numbers, no schema inference,
# and no replacement of source strings. Examples retain exact values and rows.
profile_structure_column <- function(values, decimal_mark = ".", cancelled = function() FALSE) {
  if (!is.character(values) || anyNA(values)) stop("Column profiling requires decoded non-NA character values")
  contract_enum(decimal_mark, c(".", ","), "decimal mark")
  decimal <- if (decimal_mark == ".") "\\." else ","
  pattern <- paste0("^[+-]?(?:[0-9]+(?:", decimal, "[0-9]*)?|", decimal,
    "[0-9]+)(?:[eE][+-]?[0-9]+)?$")
  counts <- list(numeric=0L, text=0L, blank=0L, unresolved=0L)
  examples <- list(numeric=list(), text=list())
  for (batch in validation_row_batches(length(values))) {
    if (cancelled()) read_stop("cancelled", "Column type profiling cancelled")
    text <- enc2utf8(values[batch])
    if (any(!validUTF8(text))) stop("Column profiling requires valid UTF-8")
    text <- gsub("^[\\h\\v]+|[\\h\\v]+$", "", text, perl=TRUE)
    blank <- !nzchar(text)
    numeric <- !blank & grepl(pattern, text, perl=TRUE)
    groups <- list(numeric=which(numeric), text=which(!blank & !numeric), blank=which(blank))
    for (group in names(groups)) {
      counts[[group]] <- counts[[group]] + length(groups[[group]])
      if (group != "blank" && length(examples[[group]]) < 3L) {
        rows <- batch[utils::head(groups[[group]], 3L-length(examples[[group]]))]
        examples[[group]] <- c(examples[[group]], lapply(rows, function(row)
          list(row_number=row, original_value=values[[row]])))
      }
    }
  }
  nonblank <- counts$numeric + counts$text
  classification <- if (!nonblank) "undetermined" else if (counts$numeric && counts$text) "mixed" else
    if (counts$numeric) "numeric" else "text"
  list(classification=classification, decimal_mark=decimal_mark, assessed_rows=length(values), counts=counts,
    proportions=list(numeric=if(nonblank)counts$numeric/nonblank else NULL,
      text=if(nonblank)counts$text/nonblank else NULL), examples=examples)
}

bind_column_type_finding <- function(profile, table, column_position, snapshot) {
  validate_table_contract(table)
  contract_count(column_position, "column position")
  if (column_position >= length(table$headers) || profile$classification != "mixed") stop("Invalid mixed-column finding")
  rule <- snapshot$snapshot$rules[["STR-08"]]
  locator <- paste0(table$table_id, ":column:", column_position)
  # One column locator has one representative original; both groups and their
  # exact source rows are retained separately in the profile evidence.
  originals <- list(profile$examples$numeric[[1]]$original_value)
  seal_result(list(contract_version="text-structure-finding-1.1",kind="finding",family="structure",
    version_id=table$version_id,resource_id=table$resource_id,table_id=table$table_id,
    mapping_id=paste0(table$table_id,":structure"),catalogue_sha256=snapshot$sha256,
    column=list(position=column_position,original_header=table$headers[[column_position+1L]]),
    target=list(kind="column",row_number=NULL,column_position=column_position,locator=locator),
    row_locators=list(locator),original_values=originals,profile=profile,
    rule_id="STR-08",rule_version=rule$version,severity=rule$severity,
    reason=paste("Mixed numeric and text representations:", profile$counts$numeric, "numeric and",
      profile$counts$text, "text;", profile$counts$blank,
      "blank excluded. Neither group is assumed invalid. Original values are unchanged.")))
}

structure_examples_display <- function(profile) {
  paste(vapply(c("numeric", "text"), function(group) paste0(group, ": ",
    paste(vapply(profile$examples[[group]], function(e)
      paste0("row ", e$row_number, " = ", structure_original_display(e$original_value)), character(1)), collapse="; ")),
    character(1)), collapse=" | ")
}
