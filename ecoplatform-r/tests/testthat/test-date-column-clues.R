date_clue_table<-function(headers,values) {
  schema<-new_validation_table("version-clues","resource-clues",headers)
  data<-as.data.frame(stats::setNames(values,headers),stringsAsFactors=FALSE,check.names=FALSE)
  list(schema=schema,data=data)
}
date_clue_positions<-function(table) vapply(suggest_date_mappings(table),function(m)m$columns$value$position,numeric(1))

test_that("date header aliases survive case separators and camel case even with malformed values", {
  headers<-c("DATA PRELIEVO","data_prelievo","Data-Prelievo","eventDate","EVENT_DATE","sampling_date","samplingDate","  Sampling Date  ","data_campionamento","analysis_date")
  table<-date_clue_table(headers,rep(list(c("bad date","NA")),length(headers)))
  expect_equal(date_clue_positions(table),0:9)
  suggestions<-suggest_date_mappings(table)
  expect_true(all(vapply(suggestions,function(m)!m$confirmed&&m$source=="suggested",logical(1))))
  expect_true(all(vapply(suggestions,function(m)is.null(m$declared_pattern),logical(1))))
  expect_equal(suggestions[[1]]$columns$value$original_header,"DATA PRELIEVO")
})

test_that("incidental header substrings do not become date suggestions", {
  table<-date_clue_table(c("metadata","geodeticDatum","candidate_id","update_count","database","data_quality","id"),
    list(c("free text","notes"),c("WGS84","EPSG:4326"),c("A1","A2"),c("1","2"),c("db1","db2"),c("good","bad"),c("001","002")))
  expect_length(suggest_date_mappings(table),0)
})

test_that("year-like numeric values remain provisional value clues without an invented role", {
  suggestions<-suggest_date_mappings(date_clue_table("id",list(c("2011","2012"))))
  expect_length(suggestions,1)
  expect_match(suggestions[[1]]$evidence,"year-like numeric",fixed=TRUE)
  expect_false(suggestions[[1]]$confirmed)
  expect_null(suggestions[[1]]$declared_pattern)
  expect_equal(suggestions[[1]]$date_role,"unconfirmed_date")
})

test_that("existing time header clues survive without matching runtime substrings", {
  table<-date_clue_table(c("time","sampling_time","EventTime","runtime"),rep(list(c("bad"," ")),4))
  suggestions<-suggest_date_mappings(table)
  expect_equal(date_clue_positions(table),0:2)
  expect_true(all(vapply(suggestions,function(m)!m$confirmed,logical(1))))
  expect_true(all(vapply(suggestions,function(m)grepl("from header",m$evidence,fixed=TRUE),logical(1))))
})

test_that("combined evidence retains value-only and malformed named candidates independently", {
  table<-date_clue_table(c("DATA PRELIEVO","x","sampling_date","metadata","year"),
    list(c("03/04/2011","bad date"),c("2011-04-03","2011-05-04"),c("bad date","NA"),c("2011-04","2011-05"),c("2011","2012")))
  suggestions<-suggest_date_mappings(table)
  expect_equal(date_clue_positions(table),0:4)
  expect_match(suggestions[[1]]$evidence,"header and bounded sample values",fixed=TRUE)
  expect_match(suggestions[[2]]$evidence,"bounded sample values",fixed=TRUE)
  expect_false(grepl("from header",suggestions[[2]]$evidence,fixed=TRUE))
  expect_match(suggestions[[3]]$evidence,"from header",fixed=TRUE)
  expect_match(suggestions[[4]]$evidence,"bounded sample values",fixed=TRUE)
  expect_null(suggestions[[1]]$declared_pattern)
  expect_false(suggestions[[1]]$confirmed)
  expect_equal(table$data[[1]],c("03/04/2011","bad date"))
})

test_that("blank named columns and duplicate headers preserve independent identities", {
  table<-date_clue_table(c("DATA PRELIEVO","DATA PRELIEVO","x"),list(c(""," "),c("bad","NA"),c(""," ")))
  suggestions<-suggest_date_mappings(table)
  expect_equal(date_clue_positions(table),c(0,1))
  expect_equal(vapply(suggestions,function(m)m$columns$value$original_header,character(1)),rep("DATA PRELIEVO",2))
  expect_false(identical(suggestions[[1]]$mapping_id,suggestions[[2]]$mapping_id))
})

test_that("existing split groups keep roles while independent date fields receive both clues", {
  table<-date_clue_table(c("year","day","month","eventDate"),list("2011","03","04","03/04/2011"))
  suggestions<-suggest_date_mappings(table)
  expect_length(suggestions,2)
  expect_equal(vapply(suggestions[[1]]$columns,function(c)c$position,numeric(1)),c(day=1,month=2,year=0))
  expect_match(suggestions[[2]]$evidence,"header and bounded sample values",fixed=TRUE)
})

test_that("suggestion preparation is read-only and never confirms a column or ambiguous format", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("DATA PRELIEVO,metadata,geodeticDatum\n03/04/2011,note,WGS84\n05/06/2011,note,WGS84\n"))
  hash<-get_input(repo,f$v$version_id)$resources$sha256
  before<-list_configurations(repo,f$v$version_id)
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  hints<-assess_validation_prerequisites(request$preparation)$date_suggestions
  expect_length(hints,1)
  expect_match(hints[[1]]$evidence,"header and bounded sample values",fixed=TRUE)
  expect_false(hints[[1]]$confirmed)
  expect_null(hints[[1]]$declared_pattern)
  expect_null(request$date_fields[[1]]$fields[[1]]$selected)
  expect_equal(request$date_fields[[1]]$fields[[1]]$examples,list("03/04/2011","05/06/2011"))
  expect_equal(list_configurations(repo,f$v$version_id),before)
  expect_equal(get_input(repo,f$v$version_id)$resources$sha256,hash)
  expect_equal(nrow(list_operations(repo)),0)
})
