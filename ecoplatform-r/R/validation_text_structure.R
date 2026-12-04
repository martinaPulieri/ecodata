# RF08 text diagnostics: decoded values only; never trim, normalise or repair.
text_structure_rules <- function() read_validation_catalogue("text-structure-1.1", c("text-structure-1.0", "text-structure-1.1"))

freeze_structure_rules <- function() catalogue_snapshot(text_structure_rules())

structure_visible_text <- function(value, limit = 256L) {
  points <- utf8ToInt(enc2utf8(value))
  chars <- intToUtf8(utils::head(points, limit), multiple = TRUE)
  codes <- utils::head(points, limit)
  special <- grepl("[\\h\\v\\p{Cc}\\p{Cf}]", chars, perl = TRUE) | codes == 65533L
  chars[special] <- vapply(codes[special], function(code) switch(as.character(code),
    `32` = "[SPACE]", `9` = "[TAB]", `10` = "[LF]", `13` = "[CR]",
    sprintf("[U+%04X]", code)), character(1))
  paste0(paste0(chars, collapse = ""), if (length(points) > limit) " [display truncated; original retained]" else "")
}

# Pure vector scanner. One match per rule/value keeps finding counts separate from
# affected-value counts; position evidence is bounded even for long bad strings.
scan_text_structure <- function(values, rules = text_structure_rules(), cancelled = function() FALSE) {
  if (!is.character(values) || anyNA(values)) stop("Text structure requires decoded non-NA character values")
  text <- enc2utf8(values)
  if (any(!validUTF8(text))) stop("Text structure requires valid decoded UTF-8 text")
  if (cancelled()) read_stop("cancelled", "Text structure scan cancelled")
  blank <- grepl(rules$rules[["STR-03"]]$pattern, text, perl = TRUE)
  found <- list()
  for (id in names(rules$rules)) {
    if (cancelled()) read_stop("cancelled", "Text structure scan cancelled")
    rule <- rules$rules[[id]]
    if (identical(rule$target, "column")) next
    hit <- grepl(rule$pattern, text, perl = TRUE)
    if (isTRUE(rule$skip_whitespace_only)) hit[blank] <- FALSE
    for (i in which(hit)) {
      match <- gregexpr(rule$pattern, text[[i]], perl = TRUE)[[1]]
      widths <- attr(match, "match.length")
      positions <- numeric()
      for (j in seq_along(match)) {
        remaining <- rules$max_position_evidence - length(positions)
        if (remaining <= 0L) break
        positions <- c(positions, seq.int(match[[j]], length.out = min(widths[[j]], remaining)))
      }
      points <- utf8ToInt(text[[i]])
      found[[length(found) + 1L]] <- list(index = i, rule_id = id, rule_version = rule$version,
        severity = rule$severity, reason = rule$name, original_value = values[[i]],
        visible_value = structure_visible_text(values[[i]], rules$max_visible_characters),
        positions = as.list(unname(positions)), codepoints = as.list(sprintf("U+%04X", points[positions])),
        matched_character_count = sum(widths), match_count = length(match),
        positions_truncated = sum(widths) > length(positions))
    }
  }
  found
}
