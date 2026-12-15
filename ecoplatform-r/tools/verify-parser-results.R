# Synthetic complete-worker compatibility verification for the parser stage.
# Run from ecoplatform-r: Rscript --vanilla tools/verify-parser-results.R <evidence-directory>
.libPaths(c(Sys.getenv("ECODATA_R_LIBRARY"),.libPaths()))
pkgload::load_all(".",quiet=TRUE)
args<-commandArgs(trailingOnly=TRUE);stopifnot(length(args)==1L)
destination<-normalizePath(args[[1]],winslash="/",mustWork=FALSE)
dir.create(destination,recursive=TRUE,showWarnings=FALSE)
old<-new.env(parent=asNamespace("ecodata"))
sys.source("tests/fixtures/parser-reference/strict-parser.R",envir=old)
for(file in list.files("tests/testthat",pattern="^helper.*[.]R$",full.names=TRUE))source(file)

clone_queued<-function(repo) {
  root<-tempfile("table-reuse-clone-");dir.create(file.path(root,"database"),recursive=TRUE)
  stopifnot(file.copy(file.path(repo$root,"inputs"),root,recursive=TRUE))
  backup_repository(repo,file.path(root,"database","history.sqlite"))
  root
}

# Bind only the preserved parser functions into the same current worker, so
# table reuse and every validation family are identical on both sides.
measured_run<-function(root,id,legacy=FALSE) {
  run<-function()execute_validation_run(root,id,"parser-comparison-worker")
  elapsed<-system.time({
    if(legacy)testthat::with_mocked_bindings(invisible(run()),parse_preview=old$parse_preview,
      lexical_records=old$lexical_records,complete_detection_prefix=old$complete_detection_prefix,.package="ecodata")
    else invisible(run())
  })[["elapsed"]]
  c(seconds=elapsed)
}
assert_identical_results<-function(a,b,id,label) {
  ra<-open_repository(a);rb<-open_repository(b)
  on.exit({close_repository(ra);close_repository(rb)})
  stopifnot(identical(get_validation_result(ra,id),get_validation_result(rb,id)))
  for(table in c("validation_mappings","validation_rows","validation_checks","validation_findings","validation_finding_targets")) {
    x<-DBI::dbGetQuery(ra$con,paste("SELECT * FROM",table,"ORDER BY rowid"))
    y<-DBI::dbGetQuery(rb$con,paste("SELECT * FROM",table,"ORDER BY rowid"))
    stopifnot(identical(x,y))
  }
  cat("Identical scientific payload and five result tables:",label,"\n")
}

common<-c("linkage","dates","geography","structure","duplicates")
compare_fixture<-function(label,build) {
  repo<-open_repository(tempfile("table-reuse-fixture-"));on.exit(close_repository(repo))
  f<-build(repo)
  families<-if(is.null(f$families))common else f$families
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester",label,0L,
    families=families,max_output_rows=if(is.null(f$max_output_rows))100000L else f$max_output_rows,
    reference_root=if(is.null(f$reference))NULL else f$reference$root,
    reference_manifest=if(is.null(f$reference))NULL else f$reference$path)
  a<-clone_queued(repo);b<-clone_queued(repo)
  baseline<-measured_run(a,op$operation_id,TRUE);optimized<-measured_run(b,op$operation_id,FALSE)
  assert_identical_results(a,b,op$operation_id,label)
  rbind(before=baseline,after=optimized)
}

comparisons<-list()
comparisons$csv<-compare_fixture("quoted CSV with duplicate headers and missing markers",function(repo)
  full_fixture(repo,write_fixture(enc2utf8('id,id,eventDate,value,unit,habitat\n001,001,2020-03-15,"a,b",mm,marine\n001,001,2020-03-15,"a,b",mm,marine\n002,002,03/04/2020,"line\nbreak",NA,É\n'))))
comparisons$zip<-compare_fixture("declared ZIP",function(repo)full_fixture(repo,full_archive()))
comparisons$plain<-compare_fixture("approved plain ZIP",function(repo) {
  f<-full_fixture(repo,plain_zip_fixture())
  for(member in c("Occurrence.tsv","MeasurementOrFact.tsv"))
    f$cfg<-approve_zip_settings(repo,f$v$version_id,f$cfg$config_id,member)
  f
})
comparisons$malformed<-compare_fixture("malformed CSV",function(repo)full_fixture(repo,write_fixture("id,value\n1,2,extra\n")))
comparisons$partial<-compare_fixture("declared ZIP with malformed sibling",function(repo)
  full_fixture(repo,full_archive(extension='coreid,value\n"unclosed')))
comparisons$geography<-compare_fixture("geographic mappings and pinned synthetic references",function(repo) {
  f<-geography_execution_fixture(repo);f$reference<-geography_reference_fixture();f
})
comparisons$units_categories<-compare_fixture("unit and category mappings with lexical exceptions",function(repo) {
  f<-full_fixture(repo,write_fixture("value,unit,habitat\n1,mm,Marine\n2,unknown_scale_938, marine \n"))
  t<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)$tables[[1]]
  unit<-new_unit_source_mapping(t,0,list(kind="column",position=1),confirmation=unit_confirm())
  f$cfg<-save_unit_information(repo,f$v$version_id,list(unit),1,"tester")
  category<-new_category_mapping(t,2,new_category_dictionary("marine","Synthetic protocol"))
  f$cfg<-save_category_information(repo,f$v$version_id,list(category),2,"tester")
  f$families<-c(common,"units","categories");f
})
comparisons$quota<-compare_fixture("unchanged output row quota",function(repo) {
  f<-full_fixture(repo,full_archive());f$max_output_rows<-1L;f
})
saveRDS(comparisons,file.path(destination,"equivalence.rds"))


cat('All complete validation comparisons passed.\n')
