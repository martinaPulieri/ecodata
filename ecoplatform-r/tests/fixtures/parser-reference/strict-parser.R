# Frozen compatibility oracle from the pre-optimization parser. Test/benchmark use only.
parse_preview <- function(bytes, parser, preview_rows, resource_id, table_key, header = TRUE, record_separator = NULL, max_cells = Inf, cancelled = NULL) {
  parser <- validate_parser(parser)
  if (!length(bytes)) stop("Empty input has no table header")
  # Decode raw vectors directly: UTF-16 legitimately contains zero bytes, which
  # are not valid NUL characters until decoding has established their meaning.
  decoded <- suppressWarnings(iconv(list(bytes), from = parser$encoding, to = "UTF-8", sub = NA, toRaw = TRUE)[[1]])
  if (is.null(decoded)) stop("Input does not match configured encoding")
  if (any(decoded == as.raw(0))) stop("Embedded NUL is not supported")
  text <- rawToChar(decoded)
  if (!validUTF8(text)) stop("Input does not match configured encoding")
  text <- sub("^\ufeff", "", text)
  if (!nzchar(text)) stop("Empty input has no table header")
  # A small strict lexer avoids read.table's quote removal in malformed fields
  # and newline normalisation inside quoted values. All values stay character.
  width <- NULL
  check_record <- function(fields, index, start, end) {
    if (is.null(width)) width <<- length(fields)
    if (length(fields) != width) stop_field_count_error(fields, index, width, header, text, start, end)
  }
  records <- lexical_records(text, parser, preview_rows + as.integer(header) + 1L, record_separator, max_cells, cancelled,
    record_complete = check_record)
  if (!length(records)) stop("No readable table records")
  width <- length(records[[1]])
  columns <- if (header) records[[1]] else paste0("column_", seq_len(width))
  rows <- if (header) records[-1] else records
  matrix <- if (length(rows)) matrix(unlist(rows, use.names = FALSE), ncol = width, byrow = TRUE) else matrix(character(), nrow = 0L, ncol = width)
  data <- as.data.frame(matrix, stringsAsFactors = FALSE, optional = TRUE)
  truncated <- nrow(data) > preview_rows
  data <- utils::head(data, preview_rows)
  names(data) <- columns
  rownames(data) <- NULL
  table_id <- paste0(resource_id, ":", table_key)
  list(table_id = table_id, columns = columns, preview = data,
    column_ids = paste0(table_id, ":column:", seq_along(columns)),
    record_ids = if (nrow(data)) paste0(table_id, ":row:", seq_len(nrow(data))) else character(),
    truncated = truncated, parser = parser)
}

# RFC-style field grammar: a quote may open only at a field boundary, a closing
# quote may be followed only by an escaped quote, delimiter, terminator or EOF.
# Field content is sliced from the original decoded text, retaining embedded
# CR, LF and CRLF. Only enclosure and doubled-quote escaping are interpreted.
lexical_records <- function(text, parser, limit, record_separator = NULL, max_cells = Inf, cancelled = NULL,
  record_complete = NULL) {
  # Internal text has already been decoded to UTF-8. Mark it explicitly:
  # Windows native strings can count non-BMP code points as two units and
  # strsplit() then pads the token vector with phantom empty characters.
  Encoding(text) <- "UTF-8"
  chars <- strsplit(text, "", fixed = TRUE)[[1]]
  n <- length(chars)
  i <- 1L
  start <- 1L
  state <- "start"
  quoted <- FALSE
  fields <- character()
  rows <- list()
  record_start <- 1L
  seen_cells <- 0
  field_value <- function(end) {
    # Slice the already-tokenised characters: substr(text, start, end) rescans
    # a UTF-8 prefix for every field and becomes quadratic on wide tables.
    value <- if (end >= start) paste0(chars[seq.int(start, end)], collapse = "") else ""
    if (quoted) {
      value <- if (nchar(value) > 2L) substr(value, 2L, nchar(value) - 1L) else ""
      value <- gsub(paste0(parser$quote, parser$quote), parser$quote, value, fixed = TRUE)
    }
    value
  }
  while (i <= n) {
    if (!is.null(cancelled) && i %% 4096L == 0L && cancelled()) read_stop('cancelled', 'Reading cancelled during lexical scan')
    ch <- chars[i]
    if (state == "quoted") {
      if (nzchar(parser$quote) && ch == parser$quote) state <- "after_quote"
      i <- i + 1L
      next
    }
    if (state == "after_quote" && nzchar(parser$quote) && ch == parser$quote) {
      state <- "quoted"
      i <- i + 1L
      next
    }
    delimiter <- ch == parser$delimiter
    newline <- ch %in% c("\r", "\n")
    if (state == "after_quote" && !delimiter && !newline) stop("Invalid character after closing quote")
    if (delimiter || newline) {
      seen_cells <- seen_cells + 1
      if (seen_cells > max_cells) read_stop('limited', 'Decoded field quota exceeded')
      fields <- c(fields, field_value(i - 1L))
      if (newline) {
        actual_separator <- if (ch == "\r" && i < n && chars[i + 1L] == "\n") "\r\n" else ch
        if (!is.null(record_separator) && actual_separator != record_separator) stop("Row terminator does not match declared linesTerminatedBy")
        if (!is.null(record_complete)) record_complete(fields, length(rows)+1L, record_start, i)
        rows[[length(rows) + 1L]] <- fields
        if (actual_separator == "\r\n") i <- i + 1L
        record_start <- i + 1L
        fields <- character()
        if (length(rows) >= limit) return(rows)
      }
      i <- i + 1L
      start <- i
      state <- "start"
      quoted <- FALSE
      next
    }
    if (nzchar(parser$quote) && ch == parser$quote) {
      if (state != "start") stop("Invalid quote inside unquoted field")
      state <- "quoted"
      quoted <- TRUE
    } else state <- "unquoted"
    i <- i + 1L
  }
  if (state == "quoted") stop("Unclosed quoted field")
  if (start <= n || length(fields)) {
    if (seen_cells + 1 > max_cells) read_stop('limited', 'Decoded field quota exceeded')
    fields <- c(fields, field_value(n))
    if (!is.null(record_complete)) record_complete(fields, length(rows)+1L, record_start, n+1L)
    rows[[length(rows) + 1L]] <- fields
  }
  rows
}

# Physical lines are derived only on failure, using the lexer's code-point
# offsets. CRLF counts once; newlines inside quoted fields still count as lines.
stop_field_count_error <- function(fields, index, expected, header, text, start, end) {
  Encoding(text) <- "UTF-8"
  chars <- strsplit(text, "", fixed=TRUE)[[1]]
  breaks <- which(chars %in% c("\r", "\n"))
  breaks <- breaks[chars[breaks] != "\n" | breaks == 1L | chars[pmax(1L, breaks-1L)] != "\r"]
  first_line <- findInterval(start-1L, breaks) + 1L
  last_line <- findInterval(end-1L, breaks) + 1L
  points <- utf8ToInt(enc2utf8(fields[[1]]))
  first_field <- paste0(json_text(intToUtf8(utils::head(points,128L))),
    if(length(points)>128L)" [first field truncated]" else "")
  line_label <- if(first_line==last_line)paste("File line:",first_line) else
    paste0("File lines: ",first_line,"-",last_line)
  data_record <- index-as.integer(header)
  found <- length(fields)
  message <- paste0("Cannot read table: inconsistent field count. ",line_label,
    "; data record: ",data_record,"; first field: ",first_field,
    ". Expected fields: ",expected,if(header)" (from header)" else " (from first data record)",
    "; found: ",found,". Check delimiters and quotation marks in this record.")
  stop(structure(list(message=message,call=NULL,line_start=first_line,line_end=last_line,
    data_record=data_record,expected_fields=expected,found_fields=found),
    class=c("ecodata_field_count_error","error","condition")))
}

complete_detection_prefix <- function(text, quote) {
  # Internal text has already been decoded to UTF-8. Mark it explicitly:
  # Windows native strings can count non-BMP code points as two units and
  # strsplit() then pads the token vector with phantom empty characters.
  Encoding(text) <- "UTF-8"
  chars <- strsplit(text, "", fixed = TRUE)[[1]]
  quoted <- FALSE
  last <- 0L
  i <- 1L
  while (i <= length(chars)) {
    ch <- chars[i]
    if (nzchar(quote) && ch == quote) {
      if (quoted && i < length(chars) && chars[i + 1L] == quote) { i <- i + 2L; next }
      quoted <- !quoted
    } else if (!quoted && ch %in% c("\r", "\n")) last <- i
    i <- i + 1L
  }
  if (last) substr(text, 1L, last) else ""
}
