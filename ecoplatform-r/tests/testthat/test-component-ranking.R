ranking_table<-function(headers,values) {
  schema<-new_validation_table("ranking-version","ranking-resource",headers)
  list(table_id=schema$table_id,schema=schema,status="complete",
    data=as.data.frame(stats::setNames(values,headers),check.names=FALSE,stringsAsFactors=FALSE))
}
rank_components<-function(headers,values,...)rank_date_component_groups(build_date_component_groups(ranking_table(headers,values),...))
ranked_full<-function(result)Filter(function(g)g$structure=="split",result$groups)
ranked_partial<-function(result)Filter(function(g)g$structure=="split-month-year",result$groups)

test_that("supported named full dates precede their retained partial alternative without declarations", {
  r<-rank_components(c("day","month","year"),list(c("03",""),c("04","05"),c("2011","2012")))
  expect_equal(vapply(r$groups,`[[`,character(1),"structure"),c("split","split-month-year"))
  expect_equal(r$groups[[1]]$evidence_tier,1)
  expect_lt(r$groups[[1]]$evidence_rank,r$groups[[2]]$evidence_rank)
  expect_equal(r$groups[[1]]$support_ratio,0.5)
  expect_equal(r$groups[[2]]$support_ratio,1)
  expect_equal(r$groups[[1]]$examples[[1]]$values,list(day="03",month="04",year="2011"))
  expect_false(r$groups[[1]]$confirmed);expect_false(r$groups[[1]]$calendar_assessed)
  expect_null(r$groups[[1]]$declared_pattern);expect_null(r$groups[[1]]$selected)
})

test_that("month/year-only data is strong without an invented day or precision penalty", {
  r<-rank_components(c("sampling_month","sampling_year"),list("04","2011"))
  expect_length(r$groups,1);expect_equal(r$groups[[1]]$evidence_tier,1)
  expect_equal(r$groups[[1]]$precision_penalty,0)
  expect_null(r$groups[[1]]$columns$day)
})

test_that("missing or conflicting day does not demote a supported month/year pair", {
  for(day in c("","99","n/a")) {
    r<-rank_components(c("day","month","year"),list(day,"04","2011"))
    expect_equal(r$groups[[1]]$structure,"split-month-year")
    full<-ranked_full(r)[[1]]
    expect_equal(full$evidence_tier,3)
    expect_true(length(full$ranking_warnings)>0)
    expect_length(r$groups,2)
  }
})

test_that("unlabelled small numeric components preserve tied swapped interpretations", {
  r<-rank_components(c("a","b","c"),list("03","04","2011"));full<-ranked_full(r)
  expect_length(full,2)
  expect_equal(full[[1]]$evidence_rank,full[[2]]$evidence_rank)
  expect_equal(full[[1]]$competing_group_ids,list(full[[2]]$group_id))
  expect_equal(full[[2]]$competing_group_ids,list(full[[1]]$group_id))
  expect_true(all(vapply(full,function(g)"ambiguous_roles"%in%unlist(g$ranking_warnings),logical(1))))
  expect_true(all(vapply(full,function(g)g$evidence_tier==4&&!g$confirmed,logical(1))))
  specific<-rank_components(c("a","b","c"),list("13","04","2011"))
  expect_length(ranked_full(specific),1)
  expect_equal(ranked_full(specific)[[1]]$columns$day$position,0)
})

test_that("separate named contexts and duplicate headers remain equally plausible alternatives", {
  r<-rank_components(c("sampling_day","sampling_month","sampling_year","analysis_day","analysis_month","analysis_year"),
    list("03","04","2011","13","05","2012"))
  full<-ranked_full(r)
  expect_equal(vapply(full,`[[`,character(1),"header_context"),c("sampling","analysis"))
  expect_equal(full[[1]]$evidence_rank,full[[2]]$evidence_rank)
  expect_true(all(vapply(full,function(g)"multiple_contexts"%in%unlist(g$ranking_warnings),logical(1))))
  dup<-rank_components(c("day","month","year","year"),list("03","04","2011","2012"))
  expect_equal(vapply(ranked_full(dup),function(g)g$columns$year$position,numeric(1)),c(2,3))
  shuffled<-build_date_component_groups(ranking_table(c("day","month","year","year"),list("03","04","2011","2012")))
  shuffled$groups<-rev(shuffled$groups)
  expect_equal(vapply(rank_date_component_groups(shuffled)$groups,`[[`,character(1),"group_id"),
    vapply(dup$groups,`[[`,character(1),"group_id"))
})

test_that("named invalid evidence stays above accidental numeric groups and mixed clues are explicit", {
  r<-rank_components(c("day","month","year","a","b","c"),list("99","99","0000","03","04","2011"))
  expect_equal(r$groups[[1]]$evidence_tier,3)
  expect_true(all(vapply(Filter(function(g)g$value_only,r$groups),function(g)g$evidence_tier==4,logical(1))))
  mixed<-rank_components(c("sampling_day","sampling_month","mystery"),list("13","04","2011"))
  expect_equal(ranked_full(mixed)[[1]]$evidence_tier,2)
})

test_that("sparse and incomplete samples report support and never produce nonfinite confidence", {
  r<-rank_components(c("day","month","year"),list(c("03",""),c("04","05"),c("2011","2012")))
  expect_true("missing_values"%in%unlist(ranked_full(r)[[1]]$ranking_warnings))
  empty<-rank_components(c("day","month","year"),list("","",""))
  expect_true(all(vapply(empty$groups,function(g)is.finite(g$support_ratio)&&g$support_ratio==0,logical(1))))
  expect_true(all(vapply(empty$groups,function(g)"insufficient_sample"%in%unlist(g$ranking_warnings),logical(1))))
  sparse<-rep("",1000);sparse[[124]]<-"03";month<-year<-rep("",1000);month[[124]]<-"04";year[[124]]<-"2011"
  s<-rank_components(c("day","month","year"),list(sparse,month,year))
  expect_equal(s$groups[[1]]$sample$row_numbers,list(124L))
  expect_equal(s$groups[[1]]$support_ratio,1)
})

test_that("support ratio orders comparable groups without calendar checking", {
  r<-rank_components(c("sampling_month","sampling_year","analysis_month","analysis_year"),
    list(c("04",""),c("2011","2012"),c("05","06"),c("2011","2012")))
  expect_equal(vapply(r$groups,`[[`,character(1),"header_context"),c("analysis","sampling"))
  impossible<-rank_components(c("day","month","year"),list("30","02","2020"))
  expect_equal(impossible$groups[[1]]$evidence_tier,1)
  expect_false(impossible$groups[[1]]$calendar_assessed)
})

test_that("search truncation survives ranking and empty results remain usable", {
  r<-rank_components(c("day","month","year","a","b","c"),list("03","04","2011","03","04","2011"),max_groups=2L)
  expect_true(r$truncated);expect_true(r$ranking_incomplete)
  expect_true(all(vapply(r$groups,function(g)"incomplete_search"%in%unlist(g$ranking_warnings),logical(1))))
  expect_true(length(r$limitations)>0)
  expect_length(rank_components("notes",list("text"))$groups,0)
})

test_that("preparation exposes ranking without changing source, saved declarations or operations", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("day,month,year\n03,04,2011\n"))
  before<-list_configurations(repo,f$v$version_id)
  r<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)$date_fields[[1]]$component_groups
  expect_equal(r$groups[[1]]$structure,"split")
  expect_equal(r$groups[[1]]$evidence_rank,1)
  expect_equal(list_configurations(repo,f$v$version_id),before)
  expect_equal(nrow(list_operations(repo)),0)
  expect_equal(nrow(list_validation_runs(repo)),0)
  expect_true(verify_input(repo,f$v$version_id)$ok)
})
