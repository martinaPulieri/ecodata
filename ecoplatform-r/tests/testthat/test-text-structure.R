test_that("text structure allows accents, scientific symbols and ordinary punctuation", {
  values <- c("Golfo di Taranto", "é è à ñ ø", "e\u0301", "12.5 °C ± 2 µg/L", "O'Brien; cf. sp. (A)",
    "name@example.org", "#station_1 @ 50%", "NA", "", "😀", "α β − × ≤ ≥")
  original <- values
  expect_length(scan_text_structure(values), 0L)
  expect_identical(values, original)
  expect_length(scan_text_structure(c("plain ASCII", "NA", "")), 0L)
})

test_that("whitespace diagnostics identify exact Unicode positions without normalising", {
  values <- c(" a ", "Golfo  di Taranto", "  ", "a\u00a0b", "a\u200bb", "a\ufffdb", "a\tline\r\nnext")
  found <- scan_text_structure(values)
  for (i in seq_along(values)) expect_true(any(vapply(found, function(f) f$index == i, logical(1))))
  ids <- function(i) vapply(Filter(function(f) f$index == i, found), `[[`, character(1), "rule_id")
  expect_equal(ids(1), "STR-01")
  expect_equal(ids(2), "STR-02")
  expect_equal(ids(3), "STR-03")
  expect_true("STR-04" %in% ids(4))
  expect_equal(ids(5), "STR-05")
  expect_equal(ids(6), "STR-06")
  expect_equal(ids(7), "STR-07")
  invisible <- Filter(function(f) f$index == 5, found)[[1]]
  expect_equal(unlist(invisible$positions), 2L)
  expect_equal(unlist(invisible$codepoints), "U+200B")
  expect_equal(invisible$original_value, values[[5]])
  expect_match(invisible$visible_value, "U+200B", fixed = TRUE)
  expect_equal(Filter(function(f) f$index == 7, found)[[1]]$severity, "information")
})

test_that("evidence is bounded and offsets count code points rather than UTF-8 bytes", {
  found <- scan_text_structure(c("😀\u200bx", paste0("x", strrep("\u200b", 100), "y")))
  expect_equal(unlist(found[[1]]$positions), 2L)
  expect_equal(found[[2]]$matched_character_count, 100)
  expect_length(found[[2]]$positions, 64L)
  expect_true(found[[2]]$positions_truncated)
  expect_equal(found[[2]]$original_value, paste0("x", strrep("\u200b", 100), "y"))
  expect_error(scan_text_structure(c("x", NA_character_)), "decoded")
})
