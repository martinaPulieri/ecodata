test_that("all six altered acceptedNameUsage examples produce reviewable findings", {
  values<-c("Metridia longa sp.","Polynoidae spp.","Metridia subsp.",
    "Metridia longa cf. longa","Microcalanus SP.1","Microcalanus SP.2")
  a<-scan_taxonomic_names(values,list(precision="mixed"),taxonomy_rules())
  ids<-function(x)vapply(x$diagnostics,`[[`,character(1),"rule_id")
  expect_true(all(lengths(lapply(a,`[[`,"diagnostics"))>0L))
  expect_true("TAX-05"%in%ids(a[[1]]))
  expect_true("TAX-08"%in%ids(a[[3]]))
  for(i in 5:6){
    expect_true(all(c("TAX-03","TAX-05")%in%ids(a[[i]])))
    expect_equal(a[[i]]$parsed$local_identifier,as.character(i-4L))
    expect_true(any(vapply(a[[i]]$diagnostics,function(d)d$severity=="warning",logical(1))))
  }
  expect_identical(vapply(a,`[[`,character(1),"original_value"),values)
  expect_equal(a[[2]]$diagnostics[[1]]$severity,"information")
  expect_true("TAX-06"%in%ids(a[[4]]))
})

test_that("markers are whole tokens and legitimate subgenera remain unflagged", {
  clean<-c("Acartia (Acartiura) longiremis","Oikopleura (Vexillaria) vanhoeffeni",
    "Quercus (Lepidobalanus) robur L.","Coffea affinis","Spartina alterniflora",
    "Quercus robur F. Smith","Quercus robur subsp. broteroana")
  a<-scan_taxonomic_names(clean,list(precision="mixed"),taxonomy_rules())
  expect_true(all(lengths(lapply(a,`[[`,"diagnostics"))==0L))
  for(value in c("Metridia spp.","Microcalanus sP. 1","Metridia longa spp.","Metridia SUBSP."))
    expect_gt(length(scan_taxonomic_names(value,list(precision="mixed"),taxonomy_rules())[[1]]$diagnostics),0L)
  unknown<-scan_taxonomic_names("Quercus (unfinished",list(precision="mixed"),taxonomy_rules())[[1]]
  expect_false(unknown$structure_assessed)
  expect_true("TAX-13"%in%vapply(unknown$diagnostics,`[[`,character(1),"rule_id"))
  expect_equal(unknown$diagnostics[[1]]$severity,"information")
})

test_that("new marker rules are pinned separately from the original catalogue", {
  old<-taxonomy_rules("taxonomy-formatting-1.0")
  expect_equal(old$catalogue_version,"taxonomy-formatting-1.0")
  expect_false("TAX-13"%in%names(old$rules))
  expect_equal(taxonomy_rules()$catalogue_version,"taxonomy-formatting-1.1")
  legacy<-scan_taxonomic_names(c("Microcalanus SP.1","Quercus (unfinished"),list(precision="mixed"),old)
  expect_true(all(lengths(lapply(legacy,`[[`,"diagnostics"))==0L))
})

test_that("persisted findings include all six altered names but no subgenus false positives", {
  values<-c("Metridia longa sp.","Polynoidae spp.","Metridia subsp.",
    "Metridia longa cf. longa","Microcalanus SP.1","Microcalanus SP.2",
    "Acartia (Acartiura) longiremis","Oikopleura (Vexillaria) vanhoeffeni")
  x<-taxonomy_execution_fixture(paste0("acceptedNameUsage\n",paste(values,collapse="\n"),"\n"))
  id<-taxonomy_execute(x,"six-markers")
  records<-query_validation_details(x$repo,id,"taxonomy",page_size=200)$records
  flagged<-unique(vapply(records,`[[`,character(1),"original_value"))
  expect_setequal(flagged,values[1:6])
  expect_equal(get_validation_summary(x$repo,id)$taxonomy_counts$flagged_labels,6)
  expect_true(all(vapply(records,function(r)r$catalogue_version=="taxonomy-formatting-1.1",logical(1))))
  check_ids<-vapply(query_validation_details(x$repo,id,"checks",page_size=200)$records,`[[`,character(1),"rule_id")
  expect_true("TAX-13"%in%check_ids)
  for(r in records)expect_true(all(vapply(r$targets,function(t)identical(t$original_value,r$original_value),logical(1))))
  repo<-open_repository(x$repo$root);on.exit(close_repository(repo))
  expect_equal(query_validation_details(repo,id,"taxonomy",page_size=200)$records,records)
})
