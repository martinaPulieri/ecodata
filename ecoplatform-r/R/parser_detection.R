#' Detect a tabular file's encoding and separator from a bounded sample
#'
#' BOMs establish UTF-8/UTF-16 byte order; valid UTF-8 is accepted automatically.
#' Legacy encoding candidates require explicit confirmation, even when they agree.
#' A separator is selected only when exactly one comma/semicolon/tab/pipe
#' candidate has consistent multi-column records in the quote-aware sample.
#' Unresolved components retain defaults in this result; callers must check each
#' component's status before applying it over an existing manual configuration.
#' Decimal representation evidence never converts original values.
#' @param path Existing local file to sample; never modified.
#' @param original_name Original filename, independent of upload temporary path.
#' @param max_sample_bytes Maximum read budget, default 1 MiB, at most 2 MiB.
#' @param quote Existing quote convention, double quote or empty string.
#' @param settings Optional current reading settings for draft analysis.
#' @param manual_fields Names of explicitly chosen settings to preserve.
#' @return List containing parser settings, component status/evidence, detector
#'   version, sample hash/size and a human-readable limitation or summary.
#' @export
detect_parser <- function(path, original_name = basename(path), max_sample_bytes = 1024^2, quote = '"',
  settings = NULL, manual_fields = character()) {
  scalar_text(path, "path")
  scalar_text(original_name, "original_name")
  max_sample_bytes <- integer_bound(max_sample_bytes, "max_sample_bytes", 2 * 1024^2)
  parser <- default_parser(original_name)
  parser$quote <- quote
  if(!is.null(settings))parser<-validate_parser(settings)
  if(!is.character(manual_fields)||anyNA(manual_fields)||any(!manual_fields%in%names(parser)))stop("Invalid manual detection fields")
  quote<-parser$quote
  validate_parser(parser)
  result <- list(detector_version = "parser-detection-1.1", status = "needs_review", parser = parser,
    manual_fields=as.list(unique(manual_fields)),
    encoding = list(status = "unresolved", method = "none"),
    delimiter = list(status = "unresolved", candidates = list()),
    sample_bytes = 0L, sample_truncated = FALSE,
    message = "Insufficient evidence; verify encoding and separator manually.")
  extension <- tolower(tools::file_ext(original_name))
  if (extension == "zip") {
    result$status <- "archive_declared"
    result$message <- "Archive table settings come from its immutable descriptor."
    return(result)
  }
  if (!is_standalone_table(original_name)) {
    result$status <- "unsupported"
    result$message <- "Automatic detection is available for CSV/TSV/delimited TXT files."
    return(result)
  }
  info <- file.info(path)
  if (is.na(info$size) || info$isdir) stop("Detection requires an existing regular file")
  con <- file(path, "rb")
  bytes <- tryCatch(readBin(con, "raw", n = max_sample_bytes), finally = close(con))
  detect_parser_sample(bytes,result,info$size>length(bytes),quote)
}

# Shared byte-sample detector: archive members never need temporary extraction.
detect_parser_sample <- function(bytes,result,sample_truncated,quote) {
  result$detector_version<-"parser-detection-1.1"
  manual<-unlist(result$manual_fields,use.names=FALSE)
  result$origins<-stats::setNames(lapply(names(result$parser),function(k)if(k%in%manual)"manual" else "default"),names(result$parser))
  result$decimal_mark<-list(status="unresolved",value=NULL,counts=list(),examples=list(),scope="sample_only")
  result$sample_bytes <- length(bytes)
  result$sample_truncated <- sample_truncated
  result$sample_sha256 <- digest::digest(bytes, algo = "sha256", serialize = FALSE)
  if (!length(bytes)) return(result)
  decoded<-detect_sample_encoding(bytes,sample_truncated,if("encoding"%in%manual)result$parser$encoding else NULL)
  result$encoding<-decoded$evidence
  result$message<-decoded$message
  if(is.null(decoded$decoded))return(result)
  if(result$encoding$status%in%c("detected","manual")) {
    result$parser$encoding<-result$encoding$value
    result$origins$encoding<-result$encoding$status
  }
  text <- sub("^\ufeff", "", rawToChar(decoded$decoded$bytes))
  # A sample boundary is not EOF: a half-read record cannot disqualify another
  # separator and manufacture certainty. Keep only quote-aware terminated rows.
  if (result$sample_truncated) text <- complete_detection_prefix(text, quote)
  delimiters <- c(",", ";", "\t", "|")
  candidates <- lapply(delimiters, function(separator) {
    trial <- result$parser
    trial$delimiter <- separator
    tryCatch({
      records <- lexical_records(text, trial, 21L)
      widths <- lengths(records)
      consistent <- length(widths) >= 2L && widths[1] > 1L && all(widths == widths[1])
      list(value = separator, consistent = consistent, records = length(widths),
        columns = if (length(widths)) widths[1] else 0L)
    }, error = function(e) list(value = separator, consistent = FALSE, reason = conditionMessage(e)))
  })
  viable <- which(vapply(candidates, function(x) isTRUE(x$consistent), logical(1)))
  result$delimiter$candidates <- candidates
  if (length(viable) == 1L) {
    if(!"delimiter"%in%manual) {
      result$parser$delimiter <- delimiters[viable]
      result$origins$delimiter<-"detected"
    }
    result$delimiter$status <- "detected"
    result$delimiter$value <- delimiters[viable]
    result$delimiter$method <- "unique_consistent_quote_aware_candidate"
    result$status <- if(result$encoding$status%in%c("detected","manual"))"detected" else "needs_review"
  } else {
    result$status <- "partial"
    result$delimiter$status <- if (length(viable) > 1L) "ambiguous" else "unresolved"
    result$message <- paste(result$message,"Separator is ambiguous, single-column or insufficiently supported. Verify the separator.")
  }
  if("delimiter"%in%manual) {
    result$delimiter$suggested<-if(length(viable)==1L)delimiters[viable] else NULL
    result$delimiter$evidence_status<-result$delimiter$status
    selected<-candidates[[match(result$parser$delimiter,delimiters)]]
    incompatible<-!is.null(selected$reason)||(length(viable)==1L&&result$parser$delimiter!=delimiters[viable])
    result$delimiter$status<-if(incompatible)"incompatible" else "manual"
    result$delimiter$value<-result$parser$delimiter
    if(incompatible) {
      result$status<-"needs_review"
      result$message<-paste(result$message,"The manually selected delimiter conflicts with sample evidence; review it before saving.")
    }
  }
  # Decimal evidence must follow the selected delimiter, including a manual
  # override. Never analyse fields split under an unused separator proposal.
  trial<-result$parser
  parsed<-tryCatch(lexical_records(text,trial,21L),error=function(e)NULL)
  if(length(parsed)>1L&&length(parsed[[1]])>1L&&all(lengths(parsed)==length(parsed[[1]]))) {
    decimal<-detect_decimal_evidence(parsed[-1L])
    decimal$suggested<-decimal$value
    if("decimal_mark"%in%manual) {
      decimal$evidence_status<-decimal$status;decimal$status<-"manual";decimal$value<-result$parser$decimal_mark
    } else if(decimal$status=="detected") {
      result$parser$decimal_mark<-decimal$value;result$origins$decimal_mark<-"detected"
    }
    result$decimal_mark<-decimal
    if(decimal$status%in%c("mixed","ambiguous"))result$status<-"needs_review"
  }
  result
}

# Validate the suffix itself before allowing a truncated-codepoint retry. In
# particular FF, NUL and isolated UTF-16 low surrogates must never be discarded.
is_incomplete_unicode_tail <- function(bytes, trim, encoding) {
  if (trim > length(bytes)) return(FALSE)
  suffix <- as.integer(utils::tail(bytes, trim))
  if (encoding == "UTF-8") {
    first <- suffix[1]
    needed <- if (first >= 194L && first <= 223L) 2L else if (first >= 224L && first <= 239L) 3L else if (first >= 240L && first <= 244L) 4L else 0L
    if (!needed || trim >= needed) return(FALSE)
    if (trim > 1L) {
      if (any(suffix[-1] < 128L | suffix[-1] > 191L)) return(FALSE)
      second <- suffix[2]
      if ((first == 224L && second < 160L) || (first == 237L && second > 159L) ||
          (first == 240L && second < 144L) || (first == 244L && second > 143L)) return(FALSE)
    }
    return(TRUE)
  }
  if (!encoding %in% c("UTF-16LE", "UTF-16BE")) return(FALSE)
  odd <- length(bytes) %% 2L == 1L
  if (odd && trim == 1L) return(TRUE) # first byte of an unfinished code unit
  if ((!odd && trim != 2L) || (odd && trim != 3L)) return(FALSE)
  unit <- if (encoding == "UTF-16LE") suffix[1] + 256L * suffix[2] else 256L * suffix[1] + suffix[2]
  if (unit < 55296L || unit > 56319L) return(FALSE) # high surrogate only
  if (odd && encoding == "UTF-16BE" && !suffix[3] %in% 220:223) return(FALSE)
  TRUE
}

# Quotes are retained in the returned text; the strict candidate-specific lexer
# still validates their field placement. This pass only finds complete physical
# record boundaries, respecting doubled quotes and quoted multiline content.
complete_detection_prefix <- function(text, quote) {
  # Internal text has already been decoded to UTF-8. Mark it explicitly:
  # Windows native strings can count non-BMP code points as two units and
  # strsplit() then pads the token vector with phantom empty characters.
  Encoding(text) <- "UTF-8"
  chars <- strsplit(text, "", fixed = TRUE)[[1]]
  n<-length(chars)
  if(!n)return("")
  has_quote<-nzchar(quote)
  special<-c("\r","\n",if(has_quote)quote else character())
  quoted <- FALSE
  last <- 0L
  skip_until<-0L
  for(first in seq.int(1L,n,by=65536L)) {
    positions<-lexical_event_positions(chars,first,min(n,first+65535L),special)
    for(i in positions) {
      if(i<=skip_until)next
      ch <- chars[i]
      if (has_quote && ch == quote) {
        if (quoted && i < n && chars[i + 1L] == quote) {skip_until<-i+1L;next}
        quoted <- !quoted
      } else if (!quoted && ch %in% c("\r", "\n")) last <- i
    }
  }
  if (last) substr(text, 1L, last) else ""
}

# Apply only supported components; preserve existing settings when evidence is
# unresolved. Evidence is scoped to immutable resource bytes, never filenames.
detect_registered_configuration <- function(repo, version_id, parsers, evidence = list(), resource_ids = NULL, manual_fields=list()) {
  verified <- verify_input(repo, version_id)
  if (!verified$ok) stop("Input integrity verification failed before detection")
  resources <- verified$resources
  if (is.null(resource_ids)) resource_ids <- resources$resource_id
  if (!length(resource_ids) || any(!resource_ids %in% resources$resource_id)) stop("Unknown detection resource")
  for (rid in resource_ids) {
    resource <- resources[resources$resource_id == rid, , drop = FALSE]
    fields<-manual_fields[[rid]]
    detected <- detect_parser(resource$owned_path, resource$original_name, settings=parsers[[rid]],
      manual_fields=if(is.null(fields))character() else fields)
    if (detected$encoding$status == "detected") parsers[[rid]]$encoding <- detected$parser$encoding
    if (detected$delimiter$status == "detected") parsers[[rid]]$delimiter <- detected$parser$delimiter
    if (identical(detected$decimal_mark$status,"detected")) parsers[[rid]]$decimal_mark <- detected$parser$decimal_mark
    detected$resource_sha256 <- resource$sha256
    detected$detected_at <- utc_now()
    evidence[[rid]] <- detected
  }
  if (!verify_input(repo, version_id)$ok) stop("Input integrity changed during detection")
  list(parsers = parsers, evidence = evidence)
}

#' Detect the selected resource into a new configuration revision
#' @param repo Open repository handle.
#' @param config_id Exact latest configuration snapshot to extend.
#' @param resource_id Resource within that configuration's input version.
#' @param actor_id Explicit requesting operator label.
#' @param expected_workspace_revision Optional displayed lifecycle revision.
#' @return New configuration snapshot; existing snapshots remain unchanged.
#' @export
redetect_configuration <- function(repo, config_id, resource_id, actor_id, expected_workspace_revision = NULL) {
  current <- get_configuration(repo, config_id)
  membership <- assert_workspace_active(repo, current$version_id, expected_workspace_revision)
  rows <- list_configurations(repo, current$version_id)
  if (utils::tail(rows$config_id, 1) != config_id) stop("stale configuration; reload before detection")
  evidence <- if (is.null(current$parser_detection)) list() else current$parser_detection
  manual<-stats::setNames(list(parser_explicit_fields(current,resource_id,current$parsers[[resource_id]])),resource_id)
  detected <- detect_registered_configuration(repo, current$version_id, current$parsers, evidence, resource_id,manual)
  save_configuration(repo, current$version_id, parsers = detected$parsers,
    metadata = current$metadata, schema = current$schema, parser_detection = detected$evidence,
    expected_revision = current$revision, actor_id = actor_id, expected_workspace_revision = membership)
}
