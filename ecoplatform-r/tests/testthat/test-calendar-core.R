calendar_case <- function(value,pattern="dmy-slash",...) {
  check_date_calendar(list(value=value),declared_pattern=pattern,confirmed=TRUE,...)
}

test_that("confirmed format matching precedes Gregorian full-date assessment", {
  values<-c("30/02/2020","29/02/2019","29/02/2020","31/04/2020","00/01/2020",
    "01/13/2020","01/01/0000","01/01/0001","31/12/9999")
  status<-c("invalid","invalid","valid","invalid","invalid","invalid","invalid","valid","valid")
  for(i in seq_along(values)) {
    out<-calendar_case(values[[i]])
    expect_equal(out$format_status,"matched",info=values[[i]])
    expect_equal(out$calendar_status,status[[i]],info=values[[i]])
    expect_equal(out$original_values,list(value=values[[i]]))
    expect_equal(out$precision,"day")
    expect_false(out$value_conversion)
  }
  expect_match(calendar_case("30/02/2020")$explanation,"February 2020 has 29 days",fixed=TRUE)
  expect_equal(calendar_case("01/01/0001")$components$year$original,"0001")
  expect_equal(calendar_case("01/01/0001")$components$year$value,1)
})

test_that("month lengths and leap-century boundaries are deterministic", {
  for(year in c(4,100,400,1600,1700,1800,1900,2000,2020,2100,2400)) {
    leap<-year%in%c(4,400,1600,2000,2020,2400)
    out<-calendar_case(sprintf("29/02/%04d",year))
    expect_equal(out$calendar_status,if(leap)"valid" else "invalid",info=as.character(year))
  }
  lengths<-c(31,29,31,30,31,30,31,31,30,31,30,31)
  for(month in seq_len(12)) {
    expect_equal(calendar_case(sprintf("%02d/%02d/2020",lengths[[month]],month))$calendar_status,"valid")
    expect_equal(calendar_case(sprintf("%02d/%02d/2020",lengths[[month]]+1,month))$calendar_status,"invalid")
  }
  out<-calendar_case("32/13/0000")
  expect_equal(vapply(out$issues,`[[`,character(1),"code"),
    c("year_out_of_range","month_out_of_range","day_out_of_range"))
})

test_that("missing, incomplete and mismatched values never reach calendar arithmetic", {
  testthat::with_mocked_bindings({
    for(value in c(""," \t\n","\u2003")) {
      out<-calendar_case(value)
      expect_equal(out$format_status,"missing")
      expect_equal(out$calendar_status,"not_assessed")
      expect_equal(out$original_values,list(value=value))
    }
    for(value in c("2020-02-29","NA","NULL","-999"," 29/02/2020 ","29/2/2020","01/01/10000")) {
      out<-calendar_case(value)
      expect_equal(out$format_status,"mismatch")
      expect_equal(out$calendar_status,"not_assessed")
    }
    out<-check_date_calendar(list(day="",month="02",year="bad"),"split-numeric",TRUE)
    expect_equal(out$format_status,"incomplete")
    expect_equal(out$calendar_status,"not_assessed")
    out<-check_date_calendar(list(value="30/02/2020"),"dmy-slash",FALSE)
    expect_equal(out$format_status,"not_assessed")
    expect_equal(out$reason,"format_not_confirmed")
  },calendar_full_date_assessment=function(...)stop("Calendar arithmetic must not run"),.package="ecodata")
})

test_that("exact confirmed order and named split roles determine components", {
  expect_equal(calendar_case("02/29/2020","mdy-slash")$calendar_status,"valid")
  expect_equal(calendar_case("02/29/2020","dmy-slash")$calendar_status,"invalid")
  expect_equal(calendar_case("2020-02-30","ymd-dash")$calendar_status,"invalid")
  expect_equal(calendar_case("29-02-2020","dmy-dash")$calendar_status,"valid")
  raw<-list(year="2020",day="30",month="02")
  out<-check_date_calendar(raw,"split-numeric",TRUE)
  expect_equal(out$format_status,"matched")
  expect_equal(out$calendar_status,"invalid")
  expect_equal(out$original_values$month,"02")
  expect_equal(raw,list(year="2020",day="30",month="02"))
  out<-check_date_calendar(list(month="02",year="2020"),"split-numeric",TRUE)
  expect_equal(out$format_status,"not_assessed")
  expect_equal(out$reason,"column_structure_mismatch")
})

test_that("two-digit years remain unresolved without an approved century policy", {
  for(value in c("29/02/00","31/04/20")) {
    out<-calendar_case(value,"dmy-slash-yy")
    expect_equal(out$format_status,"matched")
    expect_equal(out$calendar_status,"not_fully_assessable")
    expect_equal(out$reason,"century_unspecified")
  }
})

test_that("timestamp and interval results assess only calendar-date components", {
  out<-calendar_case("2020-02-30T12:00:00","timestamp-no-zone")
  expect_equal(out$calendar_status,"invalid")
  out<-calendar_case("2020-02-29T99:88:77","timestamp-no-zone")
  expect_equal(out$calendar_status,"valid")
  expect_equal(out$classification,"valid_date_component")
  expect_equal(out$scope,"timestamp_date")
  expect_false(out$time_validation)
  expect_equal(calendar_case("2020-02-29T12:00:00Z","timestamp-z")$calendar_status,"valid")
  out<-calendar_case("2020-02-29/2020-02-30","ymd-interval")
  expect_equal(out$calendar_status,"invalid")
  expect_equal(out$endpoints$start$calendar_status,"valid")
  expect_equal(out$endpoints$end$calendar_status,"invalid")
  expect_equal(out$endpoints$end$original_value,"2020-02-30")
  expect_equal(out$issues[[1]]$endpoint,"end")
  out<-calendar_case("2020-02-30/2019-02-29","ymd-interval")
  expect_equal(out$endpoints$start$calendar_status,"invalid")
  expect_equal(out$endpoints$end$calendar_status,"invalid")
  expect_equal(vapply(out$issues,`[[`,character(1),"endpoint"),c("start","end"))
  out<-calendar_case("2020-03-02/2020-03-01","ymd-interval")
  expect_equal(out$calendar_status,"valid")
  expect_equal(out$classification,"valid_date_components")
  expect_false(out$interval_order_validation)
})

test_that("the checker fails closed on unsupported declarations and malformed arguments", {
  out<-calendar_case("29/02/2020","unknown-pattern")
  expect_equal(out$calendar_status,"not_assessed")
  expect_equal(out$reason,"unsupported_format")
  expect_error(check_date_calendar(list(value=NA_character_),"dmy-slash",TRUE),"original")
  expect_error(check_date_calendar(list(value=2020),"year",TRUE),"original")
  expect_error(check_date_calendar(list(value="2020"),"year",NA),"confirmed")
  expect_error(check_date_calendar(list(foo="2020"),"year",TRUE),"roles")
  expect_error(calendar_case("29/02/2020",pattern_version="unknown"),"catalogue")
  expect_error(check_date_calendar(list(value="2020",value="2021"),"year",TRUE),"roles")
  expect_equal(check_date_calendar(list(value="30/02/2020"))$reason,"format_not_confirmed")
  for(version in c("date-patterns-0.1","date-patterns-1.0","date-patterns-1.1","date-patterns-1.2","date-patterns-1.3")) {
    out<-calendar_case("30/02/2020",pattern_version=version)
    expect_equal(out$calendar_status,"invalid")
    expect_equal(out$pattern_catalogue_version,version)
    expect_equal(out$policy_version,"CAL-1.1")
  }
})

test_that("calendar-core implementation does not enable existing lexical-only runs", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("date\n30/02/2020\n29/02/2020\n"))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_date_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    columns=c(value=0),pattern_id="dmy-slash")),"tester")
  before<-list_configurations(repo,f$v$version_id)
  out<-run_date_validation(repo,f$v$version_id,cfg$config_id)
  expect_false(out$calendar_validation)
  expect_equal(out$mappings[[1]]$summary$counts$recognised,2)
  expect_null(out$mappings[[1]]$rows[[1]]$calendar_status)
  expect_equal(calendar_case(out$mappings[[1]]$rows[[1]]$original_values$value)$calendar_status,"invalid")
  expect_equal(list_configurations(repo,f$v$version_id),before)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})
