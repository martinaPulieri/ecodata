# Run from an ecoplatform-r source directory with existing R dependencies:
# Rscript --vanilla tools/benchmark-run-table-preparation.R <before-R-files> <evidence-directory>
# All inputs are synthetic and all databases are new temporary runtimes.
.libPaths(c(Sys.getenv("ECODATA_R_LIBRARY"),.libPaths()))
pkgload::load_all(".",quiet=TRUE)
args<-commandArgs(trailingOnly=TRUE);stopifnot(length(args)==2L)
destination<-normalizePath(args[[2]],winslash="/",mustWork=FALSE)
dir.create(destination,recursive=TRUE,showWarnings=FALSE)
ns<-asNamespace("ecodata");old<-new.env(parent=ns)
for(file in c("input_validation_tables.R","input_validation_archive.R","input_plain_archive.R","service_validation.R"))
  sys.source(file.path(args[[1]],file),envir=old)
for(file in list.files("tests/testthat",pattern="^helper.*[.]R$",full.names=TRUE))source(file)

clone_queued<-function(repo) {
  root<-tempfile("table-reuse-clone-");dir.create(file.path(root,"database"),recursive=TRUE)
  stopifnot(file.copy(file.path(repo$root,"inputs"),root,recursive=TRUE))
  backup_repository(repo,file.path(root,"database","history.sqlite"))
  root
}

# The old worker uses the preserved reader through the namespace, so all family
# services (including nested geography services) execute their original reads.
measured_run<-function(root,id,legacy=FALSE) {
  metrics<-new.env();metrics$parses<-0L;metrics$parse_bytes<-0;metrics$table_member_reads<-0L
  metrics$table_member_bytes<-0;metrics$reader_calls<-0L;metrics$cache_bytes<-0
  parse<-get("parse_preview",ns);member_read<-get("read_member",ns)
  reader<-if(legacy)old$read_validation_tables else get("read_validation_tables",ns)
  worker<-if(legacy)old$execute_validation_run else get("execute_validation_run",ns)
  elapsed<-system.time(testthat::with_mocked_bindings({
    invisible(worker(root,id,"comparison-worker"))
  },parse_preview=function(bytes,...) {
    metrics$parses<-metrics$parses+1L;metrics$parse_bytes<-metrics$parse_bytes+length(bytes)
    parse(bytes,...)
  },read_member=function(path,member,...) {
    bytes<-member_read(path,member,...)
    if(grepl("[.](csv|tsv|txt)$",member,ignore.case=TRUE)) {
      metrics$table_member_reads<-metrics$table_member_reads+1L
      metrics$table_member_bytes<-metrics$table_member_bytes+length(bytes)
    }
    bytes
  },read_validation_tables=function(repo,...) {
    metrics$reader_calls<-metrics$reader_calls+1L
    result<-reader(repo,...)
    if(!is.null(repo$table_preparation_cache))metrics$cache_bytes<-max(metrics$cache_bytes,
      as.numeric(object.size(as.list(repo$table_preparation_cache))))
    result
  },.package="ecodata"))[["elapsed"]]
  c(seconds=elapsed,unlist(as.list(metrics)))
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

# These timing cases omit date assessment so the measurement can show the table
# loading/parse cost separately from expensive per-row date/calendar evaluation.
# Every measured worker still executes real family logic and persists its output.
timing_case<-function(label,path,table_count) {
  repo<-open_repository(tempfile("table-reuse-benchmark-"));on.exit(close_repository(repo))
  f<-full_fixture(repo,path)
  op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester",label,0L,
    families=c("linkage","geography","structure","duplicates"))
  before<-after<-list()
  for(i in 1:3) {
    a<-clone_queued(repo);b<-clone_queued(repo)
    # Alternate order to limit warm-cache and concurrent-load timing bias.
    if(i%%2L) {before[[i]]<-measured_run(a,op$operation_id,TRUE);after[[i]]<-measured_run(b,op$operation_id)}
    else {after[[i]]<-measured_run(b,op$operation_id);before[[i]]<-measured_run(a,op$operation_id,TRUE)}
    assert_identical_results(a,b,op$operation_id,paste(label,"repeat",i))
  }
  x<-do.call(rbind,before);y<-do.call(rbind,after)
  stopifnot(all(y[,"parses"]==table_count),all(x[,"parses"]>y[,"parses"]),
    identical(unname(x[,"reader_calls"]),unname(y[,"reader_calls"])))
  if(grepl("ZIP",label))stopifnot(all(y[,"table_member_reads"]==table_count))
  medians<-rbind(before=apply(x,2,median),after=apply(y,2,median))
  cat("Median of three multi-family runs:",label,"\n");print(medians)
  list(before=x,after=y,medians=medians)
}
csv<-paste(c("id,value,unit,habitat",sprintf("%05d,%d,mm,marine",1:3000,1:3000)),collapse="\n")
# Keep the ZIP timing sample modest: linkage assessment/persistence of large
# declared archives can dominate the reader cost this benchmark isolates.
zip_rows<-as.integer(Sys.getenv("PERF_ZIP_ROWS",unset="100"))
stopifnot(length(zip_rows)==1L,!is.na(zip_rows),zip_rows>=1L)
core<-paste(c("id,occurrenceID,Date observed",sprintf("%05d,obs-%d,2020-03-15",seq_len(zip_rows),seq_len(zip_rows))),collapse="\n")
extension<-paste(c("coreid,value",sprintf("%05d,%d",seq_len(zip_rows),seq_len(zip_rows))),collapse="\n")
timings<-list(csv=timing_case("CSV 3000 rows",write_fixture(paste0(csv,"\n")),1L),
  zip=timing_case(paste("ZIP 2 x",zip_rows,"rows"),full_archive(paste0(core,"\n"),paste0(extension,"\n")),2L))
saveRDS(timings,file.path(destination,"timings.rds"))
cat("All equivalence and deterministic read/parse-count checks passed.\n")
