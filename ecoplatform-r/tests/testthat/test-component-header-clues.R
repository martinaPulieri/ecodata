test_that("component tokens survive separators camel case and unfamiliar context", {
  examples<-list(
    day=c("day","GIORNO","dd","gg","sampling_day","SamplingDay","CollectionDD","DATA PRELIEVO GIORNO","unfamiliar_project_day"),
    month=c("month","MESE","mm","sampling_month","samplingMonth","EventMM","mese_del_prelievo","unfamiliar_project_month"),
    year=c("year","ANNO","yyyy","yy","eventYear","SampleYYYY","anno_campionamento","unfamiliar_project_year"))
  for(role in names(examples))for(header in examples[[role]]) {
    clue<-date_component_header_clues(header)
    expect_equal(unlist(clue$roles,use.names=FALSE),role,info=header)
    expect_false(clue$ambiguous,info=header)
    expect_false(clue$excluded,info=header)
  }
  expect_equal(date_component_header_clues("day_of_sampling")$context_tokens,list("sampling"))
  expect_equal(date_component_header_clues("samplingDay")$context_tokens,list("sampling"))
  expect_equal(date_component_header_clues("analysisMonth_2")$context_tokens,list("analysis","2"))
})

test_that("component phrases and accented labels preserve their intended role", {
  for(header in c("day_of_month","DayOfMonth","sampling_day_of_month","giorno_del_mese","day_of_the_month","DayOfTheMonth"))
    expect_equal(date_component_header_clues(header)$roles,list("day"),info=header)
  for(header in c("month_of_year","MonthOfYear","sampling_month_of_year","month_of_the_year","MonthOfTheYear"))
    expect_equal(date_component_header_clues(header)$roles,list("month"),info=header)
  expect_equal(date_component_header_clues("ann\u00e9e_prelevement")$roles,list("year"))
  expect_equal(date_component_header_clues("a\u00f1o_muestreo")$roles,list("year"))
  expect_equal(date_component_header_clues("d\u00eda_muestreo")$roles,list("day"))
  expect_equal(date_component_header_clues("mes_muestreo")$roles,list("month"))
})

test_that("ambiguous component labels retain all role clues without choosing a group", {
  clue<-date_component_header_clues("sampling_day_month")
  expect_equal(clue$roles,list("day","month"))
  expect_true(clue$ambiguous)
  expect_equal(clue$context_tokens,list("sampling"))
  expect_equal(date_component_header_clues("DD/MM/YYYY")$roles,list("day","month","year"))
  expect_true(date_component_header_clues("DD/MM/YYYY")$ambiguous)
  expect_null(clue$selected_role)
})

test_that("incidental words and explicit non-calendar units do not imply components", {
  for(header in c("metadata","geodeticDatum","holiday","yesterday","monthly_total","yearbook","yearly_count","candidate_id","","Y","m","d"))
    expect_equal(length(date_component_header_clues(header)$roles),0,info=header)
  for(header in c("dayOfWeek","day_of_year","julian_day","week_of_year","days_since_sampling",
    "duration_days","age_years","year_count","month_count","elapsedDays","day_of_the_week","DayOfTheYear","week_of_the_year")) {
    clue<-date_component_header_clues(header)
    expect_equal(length(clue$roles),0,info=header)
    expect_true(clue$excluded,info=header)
  }
})

test_that("prepared component clues preserve duplicate positions and original source text without approving anything", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("sampling_day,sampling_day,sampling_month,eventYear,eventDate\n03,04,05,2011,03/05/2011\n"))
  before<-list_configurations(repo,f$v$version_id)
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  fields<-request$date_fields[[1]]$fields
  expect_equal(vapply(fields,`[[`,numeric(1),"position"),0:4)
  expect_equal(vapply(fields,`[[`,character(1),"header"),c("sampling_day","sampling_day","sampling_month","eventYear","eventDate"))
  expect_equal(lapply(fields,function(f)f$component_header$roles),list(list("day"),list("day"),list("month"),list("year"),list()))
  expect_equal(fields[[1]]$sample$values,list("03"))
  expect_equal(fields[[2]]$sample$values,list("04"))
  expect_null(fields[[1]]$selected)
  expect_null(fields[[1]]$component_header$confirmed)
  expect_equal(fields[[1]]$component_header$contract_version,"date-component-header-1.0")
  expect_equal(list_configurations(repo,f$v$version_id),before)
  expect_equal(nrow(list_operations(repo)),0)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})
