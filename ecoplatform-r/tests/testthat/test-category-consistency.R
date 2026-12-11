test_that("No dictionary exposes formatting and one-word label diagnostics independently", {
  values<-c("Copepodite stage III","Copepodite stage  III","Copepodite stage V",
    "copepodite stage V","Juvenile","Juvenile stage","Pluteus stage","01","1")
  p<-profile_categories(values,consistency=c("case","whitespace","similar_labels"))
  expect_equal(p$counts$not_assessed,length(values))
  expect_equal(p$counts$allowed,0)
  expect_false(p$membership_assessed)
  expect_true("whitespace_variant"%in%unlist(p$inventory[[2]]$diagnostics))
  expect_true("case_variant"%in%unlist(p$inventory[[4]]$diagnostics))
  expect_true("similar_label"%in%unlist(p$inventory[[6]]$diagnostics))
  expect_equal(unlist(p$inventory[[6]]$diagnostic_candidates),"Juvenile")
  expect_length(p$inventory[[7]]$diagnostics,0)
  expect_length(p$inventory[[8]]$diagnostics,0)
  expect_equal(p$diagnostic_counts$whitespace_variant,1)
  expect_equal(p$diagnostic_counts$case_variant,2)
  expect_equal(p$diagnostic_counts$similar_label,1)
  expect_equal(vapply(p$inventory,`[[`,character(1),"original_value"),values)
})

test_that("consistency options do not change exact membership or infer missing categories", {
  p<-profile_categories(c("Adult","adult","Adult  stage","Adult stage"),consistency=character())
  expect_true(all(vapply(p$inventory,function(r)!length(r$diagnostics),logical(1))))
  d<-new_category_dictionary("Adult","test")
  p<-profile_categories(c("Adult","adult","Adult stage"),d,consistency=c("case","whitespace","similar_labels"))
  expect_equal(vapply(p$inventory,`[[`,character(1),"classification"),c("allowed","case_variant","unlisted"))
  expect_length(p$inventory[[1]]$diagnostics,0)
  p<-profile_categories(c("Copepodite stage II","Copepodite stage III","01","1","NA"),
    consistency=c("case","whitespace","similar_labels"))
  expect_true(all(vapply(p$inventory,function(r)!length(r$diagnostics),logical(1))))
  expect_error(profile_categories("a",consistency="unknown"),"consistency")
})

test_that("No dictionary saved findings and counts name consistency diagnostics", {
  x<-unit_fixture("lifeStage\nCopepodite stage III\nCopepodite stage  III\nCopepodite stage V\ncopepodite stage V\nJuvenile\nJuvenile stage\n")
  cfg<-save_category_information(x$repo,x$f$v$version_id,list(new_category_mapping(x$table,0,
    consistency=c("case","whitespace","similar_labels"))),1,"tester")
  expect_equal(unlist(category_mappings(cfg)[[1]]$consistency),c("case","whitespace","similar_labels"))
  op<-submit_validation_run(x$repo,x$f$v$version_id,cfg$config_id,"tester","consistency",families="categories")
  expect_equal(execute_validation_run(x$repo$root,op$operation_id,"worker")$status,"completed")
  s<-get_validation_summary(x$repo,op$operation_id)
  expect_equal(s$mappings[[1]]$summary$diagnostic_counts$similar_label,1)
  entries<-query_results_issues(x$repo,op$operation_id,"categories")$records
  html<-as.character(results_issue_table(entries,get_validation_run(x$repo,op$operation_id),s))
  expect_match(html,"Possible case variant")
  expect_match(html,"Possible whitespace variant")
  expect_match(html,"Similar label.*review")
  expect_match(as.character(category_summary_ui(s)),"Consistency diagnostics")
  suggestions<-Filter(function(e)"similar_label"%in%unlist(e$record$diagnostics),entries)
  expect_length(suggestions,1)
  expect_equal(suggestions[[1]]$severity,"information")
  expect_match(suggestions[[1]]$record$reason,"review")
  expect_true(verify_input(x$repo,x$f$v$version_id)$ok)
})

test_that("equivalent-label groups have bounded comparison work and deselection skips it", {
  values<-c(paste0("Copepodite",strrep(" ",seq_len(100)),"stage III"),"copepodite stage III")
  idx<-category_reference_index(rep("same",100))
  expect_lte(length(get0("key:same",envir=idx)),6L)
  normalise<-category_space;processed<-0L
  testthat::with_mocked_bindings({
    p<-profile_categories(values)
    expect_true(p$inventory[[1]]$case_diagnostic)
    expect_lt(processed,20L*length(values))
    expect_true(all(vapply(p$inventory,function(r)length(r$diagnostic_candidates)<=5L,logical(1))))
  },category_space=function(x){processed<<-processed+length(x);normalise(x)},.package="ecodata")
  testthat::with_mocked_bindings({
    expect_error(p<-profile_categories(values,consistency=character()),NA)
  },category_space=function(...)stop("Deselected comparisons ran"),.package="ecodata")
})

test_that("categorical editor lists and saves selected consistency checks", {
  x<-unit_fixture("lifeStage\nAdult\nadult\n")
  request<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families="categories")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,
    config=x$f$cfg,resource=list(original_name="source.csv"),token="consistency",workspace_revision=0L))
  shiny::testServer(category_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx()),
    prepared_request=shiny::reactive(request)),{
    session$setInputs(table=x$table$table_id,column="0",mode="none")
    expect_match(output$editor$html,"Run membership and consistency checks")
    expect_match(output$editor$html,"Repeated internal whitespace|repeated internal whitespace")
    expect_match(output$editor$html,"Similar labels")
    session$setInputs(editor_context=editor_context(),consistency=c("case","whitespace"))
    draft<-collect()
    expect_equal(unlist(draft$declarations[[1]]$consistency),c("case","whitespace"))
    md<-category_draft_metadata(x$repo,x$f$cfg,draft,"tester")
    expect_equal(unlist(md$category_information$mappings[[1]]$consistency),c("case","whitespace"))
    session$setInputs(consistency=character())
    expect_length(collect()$declarations[[1]]$consistency,0)
    expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
  })
})
