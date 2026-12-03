test_that("sampling is deterministic bounded distributed and preserves original row positions", {
  values<-rep("2011-04-03",1000)
  hint<-infer_date_format(values)
  expect_equal(hint$sample$sampled_count,50)
  expect_equal(hint$sample$eligible_count,1000)
  expect_equal(unlist(hint$sample$row_numbers)[c(1,50)],c(1,1000))
  expect_true(any(unlist(hint$sample$row_numbers)>400&unlist(hint$sample$row_numbers)<600))
  expect_equal(hint$sample,infer_date_format(values)$sample)
  expect_equal(hint$recognised_count,50)
  expect_equal(hint$pattern_counts$`ymd-dash`,50)
  expect_equal(hint$sample$scope,"sample_only")
  expect_match(hint$reason,"sample",ignore.case=TRUE)
  values<-c("","  ","2011-04-03","\t","NA"," 2011-04-04 ")
  hint<-infer_date_format(values)
  expect_equal(unlist(hint$sample$row_numbers),c(3,5,6))
  expect_equal(hint$sample$values,list("2011-04-03","NA"," 2011-04-04 "))
  expect_equal(hint$unrecognised_count,2)
  expect_null(hint$selected)
})

test_that("all supported single-field formats are recognised without a header", {
  cases<-list(
    list("2011-04-03","ymd-dash"),list("15/03/2011","dmy-slash"),
    list("03/15/2011","mdy-slash"),list("15-03-2011","dmy-dash"),
    list("03-15-2011","mdy-dash"),list("2011","year"),list("2011-04","year-month"),
    list("2011-04-03T12:00:00Z","timestamp-z"),list("2011-04-03T12:00:00","timestamp-no-zone"),
    list("2011-04-03/2011-04-04","ymd-interval"),list("15/03/11","dmy-slash-yy"),list("03/15/11","mdy-slash-yy"))
  for(case in cases) {
    hint<-infer_date_format(case[[1]])
    expect_equal(hint$selected,case[[2]],info=case[[1]])
    expect_equal(hint$recognised_count,1)
    for(header in c("col_17","","unfamiliar_label","geodeticDatum")) {
      clues<-date_column_clues(header,case[[1]])
      expect_true(clues$values,info=paste(header,case[[1]]))
      expect_equal(clues$formats,hint)
    }
  }
})

test_that("ambiguous order and mixed samples keep distinct row and pattern counts", {
  hint<-infer_date_format(rep("03/04/2011",80))
  expect_null(hint$selected)
  expect_setequal(unlist(hint$candidates),c("dmy-slash","mdy-slash"))
  expect_equal(hint$recognised_count,50)
  expect_equal(hint$pattern_counts$`dmy-slash`,50)
  expect_equal(hint$pattern_counts$`mdy-slash`,50)
  expect_equal(hint$unrecognised_count,0)
  mixed<-infer_date_format(c("15/03/2011","2011-04-03","bad","NA"))
  expect_null(mixed$selected)
  expect_length(mixed$candidates,0)
  expect_true(all(c("dmy-slash","ymd-dash")%in%unlist(mixed$observed_candidates)))
  expect_equal(mixed$recognised_count,2)
  expect_equal(mixed$unrecognised_count,2)
  expect_true(date_column_clues("anything",c("bad","2011-04-03"))$values)
})

test_that("distributed sampling catches late conflicting formats missed by a prefix", {
  hint<-infer_date_format(c(rep("2011-04-03",99),"15/03/2011"))
  expect_null(hint$selected)
  expect_true(all(c("dmy-slash","ymd-dash")%in%unlist(hint$observed_candidates)))
  expect_equal(hint$sample$row_numbers[[50]],100)
  expect_equal(hint$sample$values[[50]],"15/03/2011")
  # Shape recognition is not calendar validation, even for an impossible date.
  expect_equal(infer_date_format("30/02/2020")$selected,"dmy-slash")
  expect_setequal(unlist(infer_date_format("31/13/2020")$candidates),c("dmy-slash","mdy-slash"))
})

test_that("the exact recogniser rejects loose shape false positives while preserving named candidates", {
  for(value in c("2011-04-03Tgarbage","2011/04/03","2011-4-3","not a date","NA")) {
    expect_false(date_column_clues("col_17",value)$values,info=value)
    expect_true(date_column_clues("sampling_date",value)$header)
    expect_equal(infer_date_format(value)$recognised_count,0)
  }
  empty<-infer_date_format(c(""," ","\t"))
  expect_null(empty$selected);expect_equal(empty$sample$sampled_count,0)
  expect_equal(empty$recognised_count,0);expect_length(empty$examples,0)
})

test_that("sampled suggestions preserve source evidence and never replace full validation", {
  repo<-new_test_repo()
  values<-rep("2011-04-03",100);values[[2]]<-"bad"
  f<-full_fixture(repo,write_fixture(paste(c("col_17",values),collapse="\n")))
  before<-list_configurations(repo,f$v$version_id)
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  field<-request$date_fields[[1]]$fields[[1]]
  expect_equal(field$selected,"ymd-dash")
  expect_false(2%in%unlist(field$sample$row_numbers))
  suggestions<-assess_validation_prerequisites(request$preparation)$date_suggestions
  expect_length(suggestions,1);expect_false(suggestions[[1]]$confirmed)
  expect_null(suggestions[[1]]$declared_pattern)
  expect_equal(list_configurations(repo,f$v$version_id),before)
  saved<-save_date_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    columns=c(value=0),pattern_id="ymd-dash")),"tester")
  actual<-run_date_validation(repo,f$v$version_id,saved$config_id)
  expect_equal(length(actual$mappings[[1]]$rows),100)
  expect_equal(actual$mappings[[1]]$rows[[2]]$status,"unrecognised")
  expect_equal(actual$mappings[[1]]$rows[[2]]$original_values$value,"bad")
  expect_true(verify_input(repo,f$v$version_id)$ok)
})
