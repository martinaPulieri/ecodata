pkgload::load_all(".",quiet=TRUE)
result<-testthat::test_dir("tests/testthat",
  filter=Sys.getenv("ECODATA_TEST_FILTER",unset="configuration-check-flow|information-section-context|check-driven-information|configuration-layout|application-layout|automatic-qudt-shiny|unit-information-shiny|unit-pairing-shiny|unit-overview|unified-validation|category-flow|category-shiny|geographic-information|user-duplicate-shiny"),
  reporter="summary",stop_on_failure=FALSE)
counts<-colSums(as.data.frame(result)[,c("passed","failed","error","warning","skipped")]);print(counts)
if(sum(counts[c("failed","error","warning")])>0)quit(status=1)
