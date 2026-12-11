tax_ids <- function(x) vapply(x$diagnostics, `[[`, character(1), 'rule_id')
tax_scan <- function(x, ...) scan_taxonomic_names(x, ...)

test_that('scanner interfaces are available', {
  expect_true(exists('scan_taxonomic_names', mode = 'function'))
  expect_true(exists('compare_taxonomic_labels', mode = 'function'))
})

test_that('component rules retain originals and classify conventional structures', {
  x <- c('Quercus robur', 'quercus Robur', 'Q. robur', 'Quercus', 'Quercus robur subsp.')
  a <- tax_scan(x)
  expect_identical(vapply(a, `[[`, character(1), 'original_value'), x)
  expect_length(a[[1]]$diagnostics, 0)
  expect_equal(a[[1]]$parsed$genus, 'Quercus')
  expect_equal(a[[1]]$parsed$epithet, 'robur')
  expect_equal(a[[1]]$parsed$structure, 'binomial')
  expect_true('TAX-03' %in% tax_ids(a[[2]]))
  expect_equal(a[[2]]$diagnostics[[1]]$suggested_value, 'Quercus robur')
  expect_true('TAX-04' %in% tax_ids(a[[3]]))
  expect_length(a[[4]]$diagnostics, 0)
  expect_true('TAX-08' %in% tax_ids(a[[5]]))
  expect_true('TAX-08' %in% tax_ids(tax_scan('Quercus', policy = list(precision = 'species'))[[1]]))
})

test_that('missing, text and Unicode diagnostics retain raw evidence', {
  x <- c('', '  ', 'NA', 'N/A', 'unknown', 'unidentified', '?', ' Quercus  Robur\t',
         paste0('Quercus ro', '\u200b', 'bur'), '<i>Quercus robur</i>', 'Quercus robur2')
  a <- tax_scan(x)
  for (i in 1:7) expect_identical(tax_ids(a[[i]]), 'TAX-01')
  expect_true(all(c('TAX-02', 'TAX-03') %in% tax_ids(a[[8]])))
  expect_true('TAX-07' %in% tax_ids(a[[9]]))
  ev <- a[[9]]$diagnostics[[which(tax_ids(a[[9]]) == 'TAX-07')]]$evidence
  expect_true('U+200B' %in% unlist(ev$codepoints))
  expect_true('TAX-02' %in% tax_ids(a[[10]]))
  expect_true('TAX-07' %in% tax_ids(a[[11]]))
  expect_identical(vapply(a, `[[`, character(1), 'original_value'), x)
})

test_that('informal labels and uncertainty retain identifiers and policy severity', {
  x <- c('Quercus sp.1', 'Quercus sp.2', 'Quercus spp.', 'Quercus cf. robur', 'Quercus aff. robur', 'Quercus robur?')
  a <- tax_scan(x)
  for (i in 1:3) {
    expect_true('TAX-05' %in% tax_ids(a[[i]]))
    expect_identical(a[[i]]$diagnostics[[1]]$severity, 'information')
  }
  for (i in 4:6) expect_true('TAX-06' %in% tax_ids(a[[i]]))
  expect_equal(a[[1]]$parsed$local_identifier, '1')
  expect_equal(a[[2]]$parsed$local_identifier, '2')
  b <- tax_scan(x[1:3], policy = list(precision = 'species'))
  expect_true(all(vapply(b, function(z) z$diagnostics[[1]]$severity == 'warning', logical(1))))
  expect_length(tax_scan('Coffea affinis')[[1]]$diagnostics, 0)
})

test_that('scientific exceptions bypass naive count and punctuation checks', {
  x <- c('Quercus robur L.', 'Quercus robur (L.) Smith, 1900',
         'Quercus robur subsp. broteroana', 'Quercus agrifolia var. oxyadenia',
         'Quercus robur ssp. broteroana', 'Quercus robur f. alba',
         'Gorilla gorilla gorilla', 'Quercus (Lepidobalanus) robur',
         'Quercus × rosacea', 'Quercus robur × Quercus petraea',
         'Quercus castaneifolia-iberica', 'Candidatus Liberibacter asiaticus')
  a <- tax_scan(x)
  for (i in seq_along(a)) expect_length(a[[i]]$diagnostics, 0)
  expect_true(all(vapply(a[1:7], function(z) z$parsed$supported, logical(1))))
  expect_false(a[[12]]$structure_assessed)
  expect_equal(a[[12]]$parsed$structure, 'unsupported')
  expect_true(all(vapply(a[8:10], function(z) z$parsed$structure == 'special', logical(1))))
})

test_that('multiple identifications require explicit evidence', {
  a <- tax_scan(c('Quercus robur; Fagus sylvatica', 'Quercus robur / Fagus sylvatica',
                  'Quercus robur (dead specimen)', 'Quercus robur × Quercus petraea'))
  for (i in 1:3) expect_true('TAX-09' %in% tax_ids(a[[i]]))
  expect_false('TAX-09' %in% tax_ids(a[[4]]))
})

test_that('local informal comparison groups only equivalent local identifiers', {
  a <- tax_scan(c('Quercus sp1', 'Quercus sp. 1', 'Quercus sp.2', 'Quercus sp1'))
  z <- compare_taxonomic_labels(a, list(compare_spellings = FALSE))
  expect_equal(z$coverage, 'not_selected')
  expect_length(z$groups, 1)
  expect_equal(z$groups[[1]]$rule_id, 'TAX-11')
  expect_equal(sort(z$groups[[1]]$indices), c(1L, 2L, 4L))
})

test_that('optional spelling comparisons are unique, bounded and order invariant', {
  x <- c('Quercus robur', 'Quercus roburr', 'Quercus robur', 'Fagus roburr',
         'Quercus cf. roburr', 'Candidatus roburr alba', 'Quercus robura')
  a <- tax_scan(x)
  expect_length(compare_taxonomic_labels(a, list())$groups, 0)
  z <- compare_taxonomic_labels(a, list(compare_spellings = TRUE, comparison_budget = 100L))
  expect_equal(z$coverage, 'complete')
  expect_equal(z$compared_pairs, 3L)
  expect_length(z$groups, 3)
  expect_true(all(vapply(z$groups, function(g) is.null(g$suggested_value), logical(1))))
  pairs <- function(z, x) sort(vapply(z$groups, function(g) paste(sort(unique(x[g$indices])), collapse = '|'), character(1)))
  y <- rev(x)
  expect_identical(pairs(z, x), pairs(compare_taxonomic_labels(tax_scan(y), list(compare_spellings = TRUE)), y))
  p <- compare_taxonomic_labels(a, list(compare_spellings = TRUE, comparison_budget = 1L))
  expect_equal(p$coverage, 'partial')
  expect_equal(p$compared_pairs, 1L)
  expect_length(p$groups, 1)
  expect_identical(pairs(p, x), pairs(compare_taxonomic_labels(tax_scan(y), list(compare_spellings = TRUE, comparison_budget = 1L)), y))
})

test_that('cancellation interrupts scanners and comparisons', {
  expect_error(tax_scan('Quercus robur', cancelled = function() TRUE), 'cancel')
  expect_error(compare_taxonomic_labels(list(), list(), cancelled = function() TRUE), 'cancel')
})


test_that('frozen catalogue placeholders and severities govern diagnostics', {
  rules <- taxonomy_rules()
  rules$placeholders <- c(rules$placeholders, 'not recorded')
  rules$rules[['TAX-02']]$severity <- 'information'
  a <- scan_taxonomic_names(c('not recorded', ' Quercus robur'), rules = rules)
  expect_identical(tax_ids(a[[1]]), 'TAX-01')
  expect_identical(a[[2]]$diagnostics[[1]]$severity, 'information')
  expect_identical(a[[2]]$diagnostics[[1]]$rule_version, '1.0')
})

test_that('digit evidence points to the misplaced digit itself', {
  a <- tax_scan('Quercus robur2')[[1]]
  d <- a$diagnostics[[which(tax_ids(a) == 'TAX-07')]]
  expect_equal(unlist(d$evidence$positions), 14L)
  expect_equal(unlist(d$evidence$codepoints), 'U+0032')
})

test_that('authorship variants do not consume parsed-label comparison budget', {
  a <- tax_scan(c('Quercus robur L.', 'Quercus robur Smith', 'Quercus roburr L.'))
  z <- compare_taxonomic_labels(a, list(compare_spellings = TRUE, comparison_budget = 1L))
  expect_equal(z$coverage, 'complete')
  expect_equal(z$compared_pairs, 1L)
  expect_length(z$groups, 1)
  expect_equal(z$groups[[1]]$indices, c(1L, 2L, 3L))
})

test_that('trinomial spelling comparison respects species and rank context', {
  a <- tax_scan(c('Quercus robur subsp. broteroana', 'Quercus robur subsp. broteroanna',
                 'Quercus rubur subsp. broteroanna', 'Quercus robur var. broteroanna'))
  z <- compare_taxonomic_labels(a, list(compare_spellings = TRUE))
  expect_length(z$groups, 1)
  expect_equal(z$groups[[1]]$indices, c(1L, 2L))
})

test_that('small offline fixture exercises expected coverage without changing originals', {
  fixture <- read.csv(test_path('..', 'fixtures', 'tabular', 'taxonomy-formatting.csv'),
    colClasses = 'character', na.strings = character(), check.names = FALSE, fileEncoding = 'UTF-8-BOM')
  a <- tax_scan(fixture$name)
  expect_identical(vapply(a, `[[`, character(1), 'original_value'), fixture$name)
  expect_identical(vapply(a, function(z) z$parsed$structure, character(1)), fixture$structure)
  for (i in seq_len(nrow(fixture))) {
    if (nzchar(fixture$rule[[i]])) expect_true(fixture$rule[[i]] %in% tax_ids(a[[i]]))
  }
})

test_that('incomplete rank components are excluded from spelling comparison', {
  a <- tax_scan(c('Quercus robur subsp.', 'Quercus roburr'))
  z <- compare_taxonomic_labels(a, list(compare_spellings = TRUE))
  expect_length(z$groups, 0)
  expect_equal(z$compared_pairs, 0L)
})

test_that('capitalization suggestions replace component spans and preserve authorship', {
  input <- c('Salix Salix', 'ROSA ROSA', 'Roburrobur Robur',
             'ROSA ROSA (Rosa) Smith, 1900', 'ROSA cf. ROSA (Rosa) Smith, 1900',
             'ROSA ROSA subsp. ROSA (Rosa) Smith, 1900')
  expected <- c('Salix salix', 'Rosa rosa', 'Roburrobur robur',
                'Rosa rosa (Rosa) Smith, 1900', 'Rosa cf. rosa (Rosa) Smith, 1900',
                'Rosa rosa subsp. rosa (Rosa) Smith, 1900')
  assessments <- tax_scan(input)
  for (i in seq_along(input)) {
    diagnosis <- assessments[[i]]$diagnostics[[which(tax_ids(assessments[[i]]) == 'TAX-03')]]
    expect_identical(diagnosis$suggested_value, expected[[i]])
    expect_identical(assessments[[i]]$original_value, input[[i]])
  }
})

test_that('qualified genus labels retain species-precision completeness warnings', {
  input <- c('Quercus cf.', 'Quercus ?', 'Quercus aff.')
  mixed <- tax_scan(input)
  species <- tax_scan(input, policy = list(precision = 'species'))
  for (i in seq_along(input)) {
    expect_identical(tax_ids(mixed[[i]]), 'TAX-06')
    expect_true(all(c('TAX-06', 'TAX-08') %in% tax_ids(species[[i]])))
    d <- species[[i]]$diagnostics
    expect_identical(d[[which(tax_ids(species[[i]]) == 'TAX-06')]]$severity, 'information')
  }
  expect_false('TAX-08' %in% tax_ids(tax_scan('Quercus cf. robur', policy = list(precision = 'species'))[[1]]))
})

test_that('large informal inventories preserve distinct identifiers and repeated-source groups', {
  count <- 20000L
  a <- tax_scan(c(paste0('Quercus sp.', seq_len(count)), 'Quercus sp. 20000'))
  z <- compare_taxonomic_labels(a, list(compare_spellings = FALSE))
  expect_identical(z$coverage, 'not_selected')
  expect_length(z$groups, 1L)
  expect_identical(z$groups[[1]]$rule_id, 'TAX-11')
  expect_identical(z$groups[[1]]$indices, c(20000L, 20001L))
})
