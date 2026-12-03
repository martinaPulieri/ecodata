component_group_table<-function(headers,values) {
  schema<-new_validation_table("group-version","group-resource",headers)
  list(table_id=schema$table_id,schema=schema,status="complete",
    data=as.data.frame(stats::setNames(values,headers),check.names=FALSE,stringsAsFactors=FALSE))
}
component_group_positions<-function(group)vapply(group$columns,`[[`,numeric(1),"position")
component_groups_of<-function(result,structure)Filter(function(g)g$structure==structure,result$groups)

test_that("candidate construction retains full dates and linked month/year alternatives without declarations", {
  table<-component_group_table(c("year","day","month"),list(c("2011","2012"),c("03","31"),c("04","12")))
  result<-build_date_component_groups(table)
  full<-component_groups_of(result,"split");partial<-component_groups_of(result,"split-month-year")
  expect_length(full,1);expect_length(partial,1)
  expect_equal(component_group_positions(full[[1]]),c(day=1,month=2,year=0))
  expect_equal(component_group_positions(partial[[1]]),c(month=2,year=0))
  expect_equal(partial[[1]]$full_group_ids,list(full[[1]]$group_id))
  expect_equal(partial[[1]]$preferred_full_group_ids,list(full[[1]]$group_id))
  expect_equal(full[[1]]$month_year_group_id,partial[[1]]$group_id)
  expect_false(full[[1]]$confirmed);expect_false(partial[[1]]$confirmed)
  expect_null(full[[1]]$declared_pattern)
  expect_false(full[[1]]$calendar_assessed)
  expect_equal(full[[1]]$examples[[1]]$values,list(day="03",month="04",year="2011"))
  expect_equal(full[[1]]$sample_counts$complete_plausible,2)
  expect_equal(result$groups,build_date_component_groups(table)$groups)
})

test_that("month/year-only data never acquires an invented day", {
  table<-component_group_table(c("sampling_month","sampling_year"),list(c("04",""),c("2011","2012")))
  result<-build_date_component_groups(table)
  expect_length(result$groups,1)
  group<-result$groups[[1]]
  expect_equal(group$structure,"split-month-year")
  expect_null(group$columns$day);expect_null(group$examples[[1]]$values$day)
  expect_length(group$full_group_ids,0)
  expect_equal(group$sample_counts$incomplete,1)
})

test_that("shared header contexts isolate sampling and analysis components in any physical order", {
  table<-component_group_table(c("sampling_year","analysisMonth","samplingDay","analysisYear","sampling_month","analysisDay"),
    list("2011","05","03","2012","04","13"))
  result<-build_date_component_groups(table)
  full<-component_groups_of(result,"split")
  expect_length(full,2);expect_length(result$groups,4)
  positions<-lapply(full,component_group_positions)
  expect_true(any(vapply(positions,function(x)identical(x,c(day=2,month=4,year=0)),logical(1))))
  expect_true(any(vapply(positions,function(x)identical(x,c(day=5,month=1,year=3)),logical(1))))
  expect_equal(sort(vapply(full,`[[`,character(1),"header_context")),c("analysis","sampling"))
})

test_that("unclear numeric columns retain both day/month assignments and require semantic review", {
  table<-component_group_table(c("a","b","c"),list("03","04","2011"))
  result<-build_date_component_groups(table);full<-component_groups_of(result,"split")
  expect_length(full,2)
  expect_true(all(vapply(full,`[[`,logical(1),"value_only")))
  expect_true(all(vapply(full,function(g)length(g$ambiguous_roles)>0L,logical(1))))
  expect_setequal(vapply(full,function(g)paste(component_group_positions(g),collapse=","),character(1)),c("0,1,2","1,0,2"))
  expect_true(all(vapply(full,function(g)grepl("semantics",g$reason,fixed=TRUE),logical(1))))
  expect_false(any(vapply(full,`[[`,logical(1),"confirmed")))
})

test_that("named invalid or incomplete components remain review candidates while disjoint value-only rows do not form dates", {
  named<-component_group_table(c("day","month","year"),list(c("99",""),c("02","03"),c("2011","2012")))
  group<-component_groups_of(build_date_component_groups(named),"split")[[1]]
  expect_true(group$has_value_conflicts)
  expect_equal(group$sample_counts$complete_shape,1)
  expect_equal(group$sample_counts$complete_plausible,0)
  expect_equal(group$sample_counts$incomplete,1)
  expect_false(group$calendar_assessed)
  disjoint<-component_group_table(c("a","b","c"),list(c("13","",""),c("","04",""),c("","","2011")))
  expect_length(build_date_component_groups(disjoint)$groups,0)
})

test_that("duplicate labels remain positional alternatives and a physical column cannot fill two roles", {
  table<-component_group_table(c("day","month","year","year"),list("03","04","2011","2012"))
  full<-component_groups_of(build_date_component_groups(table),"split")
  expect_length(full,2)
  expect_setequal(vapply(full,function(g)g$columns$year$position,numeric(1)),c(2,3))
  expect_equal(length(unique(vapply(full,`[[`,character(1),"group_id"))),2)
  expect_length(build_date_component_groups(component_group_table("month_year",list("2011")))$groups,0)
})

test_that("group-specific aligned sampling recovers sparse values missed by the table sample", {
  a<-b<-c<-rep("",1000);a[[124]]<-"03";b[[124]]<-"04";c[[124]]<-"2011"
  table<-component_group_table(c("id","a","b","c"),list(sprintf("R%04d",1:1000),a,b,c))
  expect_false(124%in%unlist(date_component_sample(table$data)$row_numbers))
  full<-component_groups_of(build_date_component_groups(table),"split")
  expect_length(full,2)
  expect_equal(full[[1]]$sample$row_numbers,list(124L))
  expect_equal(full[[1]]$examples[[1]]$row_number,124)
})

test_that("construction is bounded and prioritises known contexts over generic numeric combinations", {
  headers<-c("record",paste0("n",1:20),"sampling_day","sampling_month","sampling_year","age_years")
  values<-c(list("2011"),rep(list("03"),20),list("13","04","2011","2011"))
  result<-build_date_component_groups(component_group_table(headers,values),max_groups=2L,max_combinations=10L)
  expect_lte(length(result$groups),2)
  expect_lte(result$combinations_examined,10)
  expect_true(result$truncated)
  expect_true(any(vapply(result$groups,function(g)g$structure=="split"&&g$header_context=="sampling",logical(1))))
  expect_true(all(vapply(result$groups,function(g)!24%in%component_group_positions(g),logical(1))))
  expect_match(paste(unlist(result$limitations),collapse=" "),"manual",fixed=TRUE)
})

test_that("prepared groups preserve source identity and do not save or confirm mappings", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture("sampling_day,sampling_month,sampling_year\n03,04,2011\n"))
  before<-list_configurations(repo,f$v$version_id)
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  result<-request$date_fields[[1]]$component_groups
  expect_length(result$groups,2)
  expect_equal(result$groups[[1]]$table$table_id,request$preparation$tables[[1]]$table_id)
  expect_equal(list_configurations(repo,f$v$version_id),before)
  expect_equal(nrow(list_operations(repo)),0)
  expect_false(any(vapply(result$groups,`[[`,logical(1),"confirmed")))
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("generic columns can fill missing contextual roles without borrowing another named family", {
  table<-component_group_table(c("sampling_day","sampling_month","year","analysis_year"),list("03","04","2011","2012"))
  full<-component_groups_of(build_date_component_groups(table),"split")
  sampling<-Filter(function(g)g$header_context=="sampling",full)
  expect_length(sampling,1)
  expect_equal(component_group_positions(sampling[[1]]),c(day=0,month=1,year=2))
  expect_false(any(vapply(full,function(g)3%in%component_group_positions(g),logical(1))))
})

test_that("group range evidence does not reject an impossible calendar combination", {
  result<-build_date_component_groups(component_group_table(c("day","month","year"),list("30","02","2020")))
  full<-component_groups_of(result,"split")[[1]]
  expect_equal(full$sample_counts$complete_plausible,1)
  expect_false(full$calendar_assessed)
  expect_equal(full$examples[[1]]$values,list(day="30",month="02",year="2020"))
  empty<-build_date_component_groups(component_group_table(c("day","month","year"),list("","","")))
  expect_length(empty$groups,2)
  expect_equal(empty$groups[[1]]$sample$sampled_count,0)
  expect_length(empty$groups[[1]]$examples,0)
})

test_that("named groups do not hide an additional unlabelled date group", {
  table<-component_group_table(c("day","month","year","a","b","c"),list("99","99","0000","03","04","2011"))
  full<-component_groups_of(build_date_component_groups(table),"split")
  value_only<-Filter(function(g)g$value_only,full)
  expect_length(value_only,2)
  expect_true(all(vapply(value_only,function(g)setequal(component_group_positions(g),c(3,4,5)),logical(1))))
  expect_true(any(vapply(full,function(g)identical(component_group_positions(g),c(day=0,month=1,year=2)),logical(1))))
})

test_that("two named day contexts can share a generic month/year pair without losing links", {
  table<-component_group_table(c("sampling_day","analysis_day","month","year"),list("03","13","04","2011"))
  result<-build_date_component_groups(table);pair<-component_groups_of(result,"split-month-year")
  full<-component_groups_of(result,"split")
  expect_length(pair,1);expect_length(full,2)
  expect_setequal(unlist(pair[[1]]$full_group_ids),vapply(full,`[[`,character(1),"group_id"))
  expect_true(all(vapply(full,function(g)g$month_year_group_id==pair[[1]]$group_id,logical(1))))
})

test_that("an identical value-only search is not repeated and reported as truncated", {
  table<-component_group_table(c("a","b","c"),list("03","04","2011"))
  result<-build_date_component_groups(table,max_groups=10L,max_combinations=6L)
  expect_length(result$groups,4)
  expect_false(result$truncated)
  expect_length(result$limitations,0)
})
