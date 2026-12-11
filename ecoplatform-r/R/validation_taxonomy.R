# Offline lexical assessment only. Originals are never normalised or repaired.
taxonomy_cancel_check <- function(cancelled) {
  if (isTRUE(cancelled())) stop('Taxonomy assessment cancelled', call. = FALSE)
}

taxonomy_parse_name <- function(value, expanded_markers = TRUE) {
  out <- list(genus = NULL, epithet = NULL, structure = 'unsupported', supported = FALSE)
  word <- '[\\p{L}]+(?:-[\\p{L}]+)*'
  if (!nzchar(value)) { out$structure <- 'missing'; return(out) }
  if (grepl('^Candidatus ', value)) return(out)
  # Special nomenclatural forms are recognised but their components are not assessed.
  if (grepl('(?:^| )[\u00D7](?: |$)|^[\u00D7]|^[A-Z][\\p{L}-]+ \\([A-Z][\\p{L}-]+\\) ', value, perl = TRUE)) {
    out$structure <- 'special'; return(out)
  }
  informal <- regexec(paste0('^(', word, ') +(spp?)[.]? *(\\d+[A-Za-z]?)?$'), value, perl = TRUE, ignore.case = expanded_markers)
  hit <- regmatches(value, informal)[[1]]
  if (length(hit)) {
    return(list(genus = hit[[2]], epithet = NULL, structure = 'informal', supported = TRUE,
                local_identifier = hit[[4]], informal_marker = tolower(hit[[3]])))
  }
  qualified <- grepl('(^| )(cf[.]|aff[.]|\\?)( |$)|\\?$', value, perl = TRUE)
  clean <- gsub('(^| )(cf[.]|aff[.]|\\?)( |$)', ' ', value, perl = TRUE)
  clean <- trimws(sub('\\?$', '', clean, perl = TRUE))
  clean <- gsub(' +', ' ', clean)
  match <- regexec(paste0('^([\\p{L}][.]|', word, ')(?: +(', word, '))?(.*)$'), clean, perl = TRUE)
  hit <- regmatches(clean, match)[[1]]
  if (!length(hit)) return(out)
  genus <- hit[[2]]; epithet <- hit[[3]]; tail <- trimws(hit[[4]])
  out$genus <- genus
  out$epithet <- if (nzchar(epithet)) epithet else NULL
  structure <- if (nzchar(epithet)) 'binomial' else 'genus'
  out$abbreviated <- grepl('[.]$', genus)
  out$components <- c(genus, if (nzchar(epithet)) epithet)
  if (nzchar(tail)) {
    rank <- regexec(paste0('^(subsp[.]|ssp[.]|var[.]|f[.])(?: +(', word, '))?(.*)$'), tail, perl = TRUE)
    rh <- regmatches(tail, rank)[[1]]
    if (length(rh)) {
      out$rank_marker <- rh[[2]]
      if (!nzchar(rh[[3]])) {
        out$missing_component <- TRUE
        tail <- trimws(rh[[4]])
      } else {
        out$components <- c(out$components, rh[[3]])
        structure <- 'trinomial'
        tail <- trimws(rh[[4]])
      }
    } else {
      tri <- regexec(paste0('^([\\p{Ll}][\\p{L}-]*)(.*)$'), tail, perl = TRUE)
      th <- regmatches(tail, tri)[[1]]
      if (length(th)) {
        out$components <- c(out$components, th[[2]])
        structure <- 'trinomial'
        tail <- trimws(th[[3]])
      }
    }
    # A bounded authorship suffix: uppercase names/initials, punctuation, years
    # and common connecting words. This does not validate author identity.
    if (nzchar(tail)) {
      author <- '(*UTF)^(?:\\(?[\\p{Lu}][\\p{L}.\\x{2019}\\x{0027}-]*[.,]?\\)?|\\d{4}[a-z]?|[,&()]|ex|in|et|al[.]|and)(?: *(?:\\(?[\\p{Lu}][\\p{L}.\\x{2019}\\x{0027}-]*[.,]?\\)?|\\d{4}[a-z]?|[,&()]|ex|in|et|al[.]|and))*$'
      if (!grepl(author, tail, perl = TRUE)) return(out)
      out$authorship <- tail
    }
  }
  out$base_structure <- structure
  out$structure <- if (qualified) 'qualified' else structure
  out$supported <- TRUE
  out
}

# Match complete tokens in source order before editing any text. Component
# values can repeat or occur inside other tokens or the preserved author suffix.
taxonomy_component_spans <- function(value, components) {
  tokens <- gregexpr('[\\p{L}]+(?:-[\\p{L}]+)*[.]?', value, perl = TRUE)[[1]]
  words <- regmatches(value, list(tokens))[[1]]
  widths <- attr(tokens, 'match.length')
  selected <- integer()
  cursor <- 0L
  for (component in components) {
    candidates <- which(seq_along(words) > cursor & words == component)
    if (!length(candidates)) return(NULL)
    cursor <- candidates[[1]]
    selected <- c(selected, cursor)
  }
  list(positions = as.integer(tokens[selected]), widths = widths[selected])
}

scan_taxonomic_names <- function(values,
    policy = list(precision = 'mixed', compare_spellings = FALSE, comparison_budget = 100000L),
    rules = taxonomy_rules(), cancelled = function() FALSE) {
  if (!is.character(values)) stop('Taxonomy requires decoded character values')
  taxonomy_cancel_check(cancelled)
  lapply(seq_along(values), function(i) {
    taxonomy_cancel_check(cancelled)
    original <- values[[i]]
    text <- if (is.na(original)) '' else enc2utf8(original)
    if (!validUTF8(text)) stop('Taxonomy requires valid decoded UTF-8 text')
    normal <- trimws(gsub('[\\h\\v]+', ' ', text, perl = TRUE))
    expanded <- isTRUE(rules$independent_marker_checks)
    parsed <- taxonomy_parse_name(normal, expanded_markers = expanded)
    diagnostics <- list()
    add <- function(id, reason, severity = NULL, suggestion = NULL, evidence = NULL) {
      rule <- rules$rules[[id]]
      if (is.null(severity)) severity <- rule$severity
      diagnostics[[length(diagnostics) + 1L]] <<- list(rule_id = id, severity = severity,
        rule_version = rule$version, catalogue_version = rules$catalogue_version,
        reason = reason, suggested_value = suggestion,
        suggestion_type = if (is.null(suggestion)) NULL else 'formatting_candidate',
        evidence = evidence)
    }
    missing <- is.na(original) || !nzchar(normal) || tolower(normal) %in% tolower(unlist(rules$placeholders))
    if (missing) {
      parsed <- list(genus = NULL, epithet = NULL, structure = 'missing', supported = FALSE)
      add('TAX-01', if (is.na(original)) 'Missing name value' else if (!nzchar(normal)) 'Blank name' else 'Explicit placeholder',
          evidence = list(original_value = original, kind = if (!nzchar(normal)) 'blank' else 'placeholder'))
    } else {
      if (text != normal || grepl('<[^>]+>', text, perl = TRUE))
        add('TAX-02', 'Whitespace or literal markup requires review',
            suggestion = if (grepl('<[^>]+>', text, perl = TRUE)) NULL else normal)
      if (isTRUE(parsed$supported)) {
        components <- parsed$components
        if (is.null(components)) components <- parsed$genus
        corrected <- components
        corrected[[1]] <- paste0(toupper(substr(components[[1]], 1, 1)), tolower(substring(components[[1]], 2)))
        if (length(components) > 1L) corrected[-1] <- tolower(components[-1])
        if (!identical(components, corrected)) {
          spans <- taxonomy_component_spans(normal, components)
          candidate <- NULL
          if (!is.null(spans)) {
            candidate <- normal
            for (j in rev(seq_along(components))) {
              pos <- spans$positions[[j]]
              candidate <- paste0(substr(candidate, 1, pos - 1L), corrected[[j]],
                substring(candidate, pos + spans$widths[[j]]))
            }
          }
          add('TAX-03', 'Capitalization of recognised name components requires review', suggestion = candidate)
        }
        if (isTRUE(parsed$abbreviated)) add('TAX-04', 'Abbreviated genus; expansion requires context')
        if (identical(parsed$structure, 'informal'))
          add('TAX-05', 'Informal or higher-rank identification; retain the full local identifier',
              severity = if (identical(policy$precision, 'species')) 'warning' else 'information')
        if (identical(parsed$structure, 'qualified')) add('TAX-06', 'Identification uncertainty qualifier', 'information')
        if (isTRUE(parsed$missing_component) ||
            ((identical(parsed$structure, 'genus') || identical(parsed$base_structure, 'genus')) && identical(policy$precision, 'species')))
          add('TAX-08', 'Missing identification component at the selected precision')
      } else if (grepl('(^| )(cf[.]|aff[.])( |$)|\\?$', normal, perl = TRUE)) {
        add('TAX-06', 'Identification uncertainty qualifier', 'information')
      }
      if (expanded) {
        # Whole-token markers are checked even when the complete name cannot be parsed.
        marker <- regexpr('(?i)(?<= )(?:spp?)[.]?(?: *[0-9]+[A-Za-z]?)?$', normal, perl = TRUE)
        if (marker[[1]] > 0L) {
          token <- regmatches(normal, marker)
          if (!identical(parsed$structure, 'informal'))
            add('TAX-05', 'Informal identification marker follows a species epithet or an unsupported structure', 'warning')
          letters <- sub('^([A-Za-z]+).*$', '\\1', token)
          if (letters != tolower(letters)) {
            candidate <- paste0(substr(normal, 1, marker[[1]] - 1L),
              sub('^[A-Za-z]+', tolower(letters), token))
            add('TAX-03', 'Identification marker capitalization requires review', suggestion = candidate)
          }
        }
        if (grepl('^[\\p{L}]+(?:-[\\p{L}]+)* +(?:(?i:subsp[.]|ssp[.]|var[.])|f[.])(?: |$)', normal, perl = TRUE))
          add('TAX-08', 'Rank marker follows the genus without a species epithet')
      }
      chars <- intToUtf8(utf8ToInt(text), multiple = TRUE)
      points <- utf8ToInt(text)
      bad <- grepl('[\\p{Cf}\\p{Cc}]', chars, perl = TRUE) & !chars %in% c('\t', '\n', '\r')
      bad <- bad | points == 65533L
      # Digits embedded in words are suspicious outside recognised local labels.
      if (!identical(parsed$structure, 'informal')) {
        digit_hits <- gregexpr('(?<=[\\p{L}])[0-9]+|[0-9]+(?=[\\p{L}])', text, perl = TRUE)[[1]]
        if (digit_hits[[1]] > 0L && is.null(parsed$authorship)) {
          widths <- attr(digit_hits, 'match.length')
          for (j in seq_along(digit_hits)) bad[seq.int(digit_hits[[j]], length.out = widths[[j]])] <- TRUE
        }
      }
      punct <- gregexpr('[_!@#$%=:]|[.]{2,}', text, perl = TRUE)[[1]]
      if (punct[[1]] > 0L) bad[punct] <- TRUE
      if (any(bad)) {
        positions <- which(bad)
        add('TAX-07', 'Suspicious characters or misplaced digits/punctuation', evidence = list(
          positions = as.list(utils::head(positions, 64L)),
          codepoints = as.list(sprintf('U+%04X', points[utils::head(positions, 64L)])),
          positions_truncated = length(positions) > 64L))
      }
      if (grepl(';| / |\\bor\\b|\\((dead|juvenile|note|specimen|damaged|sterile)[^)]*\\)|\\[[^]]+\\]', normal, perl = TRUE, ignore.case = TRUE))
        add('TAX-09', 'Explicit multiple identifications or appended notes require review')
      if (expanded && identical(parsed$structure, 'unsupported') && !length(diagnostics) &&
          !grepl('^Candidatus ', normal))
        add('TAX-13', 'Name structure could not be assessed; manual review is required', 'information')
    }
    list(original_value = original, parsed = parsed,
         structure_assessed = isTRUE(parsed$supported), diagnostics = diagnostics)
  })
}
