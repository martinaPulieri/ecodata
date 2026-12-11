# Compare a complete mapping inventory, retaining input occurrence indices.
compare_taxonomic_labels <- function(assessments, policy, cancelled = function() FALSE) {
  taxonomy_cancel_check(cancelled)
  groups <- list()
  labels <- vapply(assessments, function(a) if (is.na(a$original_value)) NA_character_ else a$original_value, character(1))
  add <- function(rule, indices, reason) {
    groups[[length(groups) + 1L]] <<- list(rule_id = rule, indices = as.integer(indices),
      severity = 'warning', reason = reason, suggested_value = NULL)
  }
  informal <- which(vapply(assessments, function(a) identical(a$parsed$structure, 'informal'), logical(1)))
  if (length(informal)) {
    keys <- vapply(assessments[informal], function(a) paste(a$parsed$genus, a$parsed$informal_marker,
      a$parsed$local_identifier, sep = '\r'), character(1))
    buckets <- split(informal, factor(keys, levels = sort(unique(keys), method = 'radix')))
    for (indices in buckets) {
      taxonomy_cancel_check(cancelled)
      if (length(unique(labels[indices])) > 1L)
        add('TAX-11', indices, 'Equivalent local identifiers use inconsistent spelling or spacing')
    }
  }
  if (!isTRUE(policy$compare_spellings)) return(list(groups = groups, coverage = 'not_selected', compared_pairs = 0L,
    reason = 'Optional spelling comparison not selected; local-label consistency assessed'))
  # The terminal epithet is compared; species/rank context must match for trinomials.
  terminal <- function(p) utils::tail(p$components, 1L)
  context <- function(p) paste(c(p$genus, p$structure,
    if (identical(p$structure, 'trinomial')) c(p$epithet, p$rank_marker)), collapse = '\r')
  eligible <- which(vapply(assessments, function(a) isTRUE(a$parsed$supported) &&
    a$parsed$structure %in% c('binomial', 'trinomial') && !isTRUE(a$parsed$abbreviated) &&
    !isTRUE(a$parsed$missing_component) &&
    length(terminal(a$parsed)) == 1L && nchar(terminal(a$parsed)) >= 5L, logical(1)))
  # Author suffixes do not create extra parsed labels or consume the pair budget.
  keys <- vapply(assessments[eligible], function(a) paste(context(a$parsed), terminal(a$parsed), sep = '\r'), character(1))
  unique_keys <- sort(unique(keys), method = 'radix')
  representatives <- eligible[match(unique_keys, keys)]
  budget <- policy$comparison_budget
  if (is.null(budget)) budget <- 100000L
  if (length(budget) != 1L || is.na(budget) || !is.finite(budget) || budget < 0)
    stop('Taxonomy comparison budget must be a non-negative finite number')
  budget <- floor(budget)
  compared <- 0L; partial <- FALSE
  contexts <- vapply(assessments[representatives], function(a) context(a$parsed), character(1))
  # Skip unrelated contexts in linear time rather than visiting every cross-genus pair.
  buckets <- split(seq_along(representatives), factor(contexts, levels = unique(contexts)))
  for (bucket in buckets) {
    n <- length(bucket)
    if (n < 2L) next
    for (offset in seq_len(n - 1L)) {
      taxonomy_cancel_check(cancelled)
      i <- bucket[[offset]]
      a <- assessments[[representatives[[i]]]]$parsed
      for (j in bucket[seq.int(offset + 1L, n)]) {
        taxonomy_cancel_check(cancelled)
        b <- assessments[[representatives[[j]]]]$parsed
        if (compared >= budget) { partial <- TRUE; break }
        compared <- compared + 1L
        if (utils::adist(terminal(a), terminal(b))[[1]] == 1L) {
          indices <- eligible[keys %in% unique_keys[c(i, j)]]
          add('TAX-12', indices, 'Same-genus labels have epithets differing by one edit; neither is selected as correct')
        }
      }
      if (partial) break
    }
    if (partial) break
  }
  list(groups = groups, coverage = if (partial) 'partial' else 'complete', compared_pairs = compared,
       reason = if (partial) 'Comparison budget exhausted; candidates cover only examined pairs' else 'All eligible unique-label pairs examined')
}
