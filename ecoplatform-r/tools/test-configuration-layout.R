pkgload::load_all(".", quiet = TRUE)
result <- testthat::test_dir("tests/testthat",
  filter = "configuration-layout|application-layout|workspace-controls|unified-validation|detection-preview-workflow|field-count-errors",
  reporter = "summary", stop_on_failure = FALSE)
counts <- colSums(as.data.frame(result)[, c("passed", "failed", "error", "warning", "skipped")])
print(counts)
if (sum(counts[c("failed", "error", "warning")]) > 0) quit(status = 1)
