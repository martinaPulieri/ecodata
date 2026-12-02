test_that("confirmed month/year fields assess only the supplied year and month", {
  for(month in seq_len(12)) {
    raw<-sprintf("2020-%02d",month)
    out<-check_date_calendar(list(value=raw),"year-month",TRUE)
    expect_equal(out$format_status,"matched")
    expect_equal(out$calendar_status,"valid")
    expect_equal(out$classification,"valid_month_year")
    expect_equal(out$precision,"month")
    expect_equal(out$scope,"partial_date")
    expect_equal(out$components$month$value,month)
    expect_equal(out$original_values,list(value=raw))
    expect_setequal(names(out$components),c("year","month"))
    expect_null(out$components$day)
    expect_null(out$days_in_month)
  }
  for(year in c("0001","1900","2000","9999")) {
    out<-check_date_calendar(list(month="02",year=year),"split-month-year",TRUE)
    expect_equal(out$calendar_status,"valid")
    expect_equal(out$components$year$original,year)
    expect_null(out$components$day)
    expect_false(out$value_conversion)
  }
})

test_that("impossible partial components retain successful format matching", {
  for(case in list(list(values=list(value="2020-00"),pattern="year-month",reason="month_out_of_range"),
      list(values=list(value="2020-13"),pattern="year-month",reason="month_out_of_range"),
      list(values=list(value="0000-02"),pattern="year-month",reason="year_out_of_range"),
      list(values=list(month="99",year="2020"),pattern="split-month-year",reason="month_out_of_range"))) {
    out<-check_date_calendar(case$values,case$pattern,TRUE)
    expect_equal(out$format_status,"matched")
    expect_equal(out$calendar_status,"invalid")
    expect_equal(out$classification,"impossible_date")
    expect_equal(out$reason,case$reason)
    expect_equal(out$precision,"month")
    expect_null(out$components$day)
  }
  raw<-list(month="00",year="0000")
  out<-check_date_calendar(raw,"split-month-year",TRUE)
  expect_equal(vapply(out$issues,`[[`,character(1),"code"),c("year_out_of_range","month_out_of_range"))
  expect_equal(out$original_values,raw)
})

test_that("year-only dates have year precision and never acquire month/day", {
  for(year in c("0001","0020","1900","2000","2020","9999")) {
    for(pattern in c("year","split-year")) {
      raw<-if(pattern=="year")list(value=year) else list(year=year)
      out<-check_date_calendar(raw,pattern,TRUE)
      expect_equal(out$calendar_status,"valid")
      expect_equal(out$classification,"valid_year")
      expect_equal(out$precision,"year")
      expect_equal(out$scope,"partial_date")
      expect_equal(out$original_values,raw)
      expect_equal(names(out$components),"year")
      expect_equal(out$components$year$original,year)
      expect_null(out$components$month)
      expect_null(out$components$day)
      expect_null(out$days_in_month)
    }
  }
  for(pattern in c("year","split-year")) {
    out<-check_date_calendar(if(pattern=="year")list(value="0000") else list(year="0000"),pattern,TRUE)
    expect_equal(out$format_status,"matched")
    expect_equal(out$calendar_status,"invalid")
    expect_equal(out$reason,"year_out_of_range")
  }
})

test_that("partial-date matching, missingness and confirmation gate calendar checks", {
  testthat::with_mocked_bindings({
  for(case in list(list(values=list(value="2020-2"),pattern="year-month",format="mismatch"),
      list(values=list(value="02/2020"),pattern="year-month",format="mismatch"),
      list(values=list(value="2020-02-01"),pattern="year-month",format="mismatch"),
      list(values=list(value="2020-"),pattern="year-month",format="mismatch"),
      list(values=list(value="-02"),pattern="year-month",format="mismatch"),
      list(values=list(value="10000"),pattern="year",format="mismatch"),
      list(values=list(value="20"),pattern="year",format="mismatch"),
      list(values=list(value="NA"),pattern="year",format="mismatch"),
      list(values=list(value=" 2020 "),pattern="year",format="mismatch"),
      list(values=list(value=""),pattern="year-month",format="missing"),
      list(values=list(year=" \t"),pattern="split-year",format="missing"),
      list(values=list(month="",year=""),pattern="split-month-year",format="missing"),
      list(values=list(month="",year="bad"),pattern="split-month-year",format="incomplete"),
      list(values=list(month="13",year=""),pattern="split-month-year",format="incomplete"))) {
    out<-check_date_calendar(case$values,case$pattern,TRUE)
    expect_equal(out$format_status,case$format)
    expect_equal(out$calendar_status,"not_assessed")
    expect_null(out$components)
  }
  out<-check_date_calendar(list(value="2020-13"),"year-month",FALSE)
  expect_equal(out$reason,"format_not_confirmed")
  expect_equal(out$calendar_status,"not_assessed")
  out<-check_date_calendar(list(month="02",year="2020"),"split-numeric",TRUE)
  expect_equal(out$reason,"column_structure_mismatch")
  expect_equal(out$calendar_status,"not_assessed")
  out<-check_date_calendar(list(day="",month="02",year="2020"),"split-numeric",TRUE)
  expect_equal(out$format_status,"incomplete")
  expect_equal(out$calendar_status,"not_assessed")
  },calendar_partial_assessment=function(...)stop("Partial calendar arithmetic must not run"),.package="ecodata")
})

test_that("partial assessment is consistent across existing lexical catalogue versions", {
  for(version in c("date-patterns-0.1","date-patterns-1.0","date-patterns-1.1","date-patterns-1.2","date-patterns-1.3")) {
    out<-check_date_calendar(list(value="2020-02"),"year-month",TRUE,version)
    expect_equal(out$calendar_status,"valid")
    expect_equal(out$pattern_catalogue_version,version)
    expect_equal(out$engine_version,"calendar-dates-core-0.2")
  }
  expect_equal(check_date_calendar(list(month="2",year="2020"),"split-month-year",TRUE)$calendar_status,"valid")
  expect_equal(check_date_calendar(list(year="2020",month="02"),"split-month-year",TRUE)$components$month$original,"02")
})
