test_that("scientific comparisons distinguish matches, conflicts, replicates and missing fields", {
  expect_true(exists("find_scientific_duplicates",mode="function"))
  if(!exists("find_scientific_duplicates",mode="function"))return()
  x <- data.frame(id=as.character(1:7),taxon=rep("Quercus robur",7),date=rep("2020-05-01",7),
    place=c(rep("A",6),""),replicate=c("1","1","1","2","3","3","1"),
    value=c("5","5","7","5","9","9","5"),unit=rep("individuals",7))
  columns <- list(taxon=1L,date=2L,location=3L,context=4L,values=5L,unit=6L)
  before <- x
  out <- find_scientific_duplicates(x,"abundance",columns)
  expect_equal(out$matches,list(c(1L,2L),c(5L,6L)))
  expect_equal(out$conflicts,list(c(1L,2L,3L)))
  expect_equal(out$insufficient,7L)
  expect_equal(out$summary$assessed_rows,7L)
  expect_equal(out$summary$comparison_ready_rows,6L)
  expect_equal(out$summary$matching_groups,2L)
  expect_equal(out$summary$matching_rows,4L)
  expect_equal(out$summary$conflicting_groups,1L)
  expect_equal(out$summary$conflicting_rows,3L)
  expect_equal(out$summary$affected_rows,5L)
  expect_equal(out$summary$insufficient_rows,1L)
  expect_identical(x,before)
})

test_that("wide environmental measures and long measurement types use exact values", {
  expect_true(exists("find_scientific_duplicates",mode="function"))
  if(!exists("find_scientific_duplicates",mode="function"))return()
  x <- data.frame(place=rep("A",5),date=rep("2020",5),depth=c("1","1","2","1","1"),
    temperature=c("10","10","10","10.0"," 10"),salinity=rep("35",5))
  cols <- list(date=1L,location=0L,context=2L,values=c(3L,4L))
  out <- find_scientific_duplicates(x,"environmental_measurement",cols)
  expect_equal(out$matches,list(c(1L,2L)))
  expect_equal(out$conflicts,list(c(1L,2L,4L,5L)))
  expect_length(out$insufficient,0L)
  long <- data.frame(taxon=rep("Pinus",4),date=rep("2020",4),place=rep("A",4),
    type=c("length","mass","length","length"),value=c("1","1","1","1"),unit=c("cm","g","cm","m"))
  out2 <- find_scientific_duplicates(long,"biological_measurement",
    list(taxon=0L,date=1L,location=2L,measure_type=3L,values=4L,unit=5L))
  expect_equal(out2$matches,list(c(1L,3L)))
  expect_length(out2$conflicts,0L)
})

test_that("missing markers and column positions require explicit interpretation", {
  expect_true(exists("find_scientific_duplicates",mode="function"))
  if(!exists("find_scientific_duplicates",mode="function"))return()
  x <- data.frame(a=c("A","A","A","A"),b=c("2020","2020","2020","2020"),
    c=c("NA","NA",""," "),check.names=FALSE);names(x)<-c("same","same","same")
  cols <- list(date=1L,location=0L,values=2L)
  expect_equal(find_scientific_duplicates(x,"environmental_measurement",cols)$matches,list(c(1L,2L)))
  expect_equal(find_scientific_duplicates(x,"environmental_measurement",cols,missing_markers="NA")$insufficient,1:4)
  expect_error(find_scientific_duplicates(x,"abundance",cols),"taxon")
  expect_error(find_scientific_duplicates(x,"environmental_measurement",list(date=1L,location=0L,values=1L)),"reused")
  expect_error(find_scientific_duplicates(x,"environmental_measurement",list(date=1L,location=0L,values=3L)),"outside")
  expect_error(find_scientific_duplicates(x,"environmental_measurement",cols,cancelled=function()TRUE),"cancelled")
})

test_that("a confirmed scientific comparison is scoped, versioned and retired on parser edits", {
  repo <- new_test_repo();f <- full_fixture(repo,write_fixture('id,taxon,date,place,value\n1,Q,2020,A,5\n2,Q,2020,A,5\n'))
  request <- prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  declaration <- list(table_id=request$preparation$tables[[1]]$table_id,profile="abundance",
    columns=list(taxon=1L,date=2L,location=3L,values=4L),location_precision="locality")
  expect_true(exists("save_scientific_duplicate_declarations",mode="function"))
  if(!exists("save_scientific_duplicate_declarations",mode="function"))return()
  expect_error(save_scientific_duplicate_declarations(repo,request,list(declaration),"tester"),"confirmation")
  cfg <- save_scientific_duplicate_declarations(repo,request,list(declaration),"tester",TRUE)
  comparison <- cfg$metadata$scientific_duplicate_confirmation$comparisons[[1]]
  expect_equal(comparison$status,"confirmed")
  expect_equal(comparison$actor_id,"tester")
  expect_equal(comparison$table$headers,as.list(c("id","taxon","date","place","value")))
  expect_error(save_scientific_duplicate_declarations(repo,request,list(declaration),"tester",TRUE),"stale")
  parsers <- cfg$parsers;parsers[[1]]$decimal_mark <- ","
  changed <- save_configuration(repo,f$v$version_id,parsers=parsers,metadata=cfg$metadata,schema=cfg$schema,
    expected_revision=cfg$revision,actor_id="tester")
  expect_equal(changed$metadata$scientific_duplicate_confirmation$comparisons[[1]]$status,"stale")
  reverted <- save_configuration(repo,f$v$version_id,parsers=cfg$parsers,metadata=changed$metadata,schema=cfg$schema,
    expected_revision=changed$revision,actor_id="tester")
  expect_equal(reverted$metadata$scientific_duplicate_confirmation$comparisons[[1]]$status,"stale")
  expect_true(verify_input(repo,f$v$version_id)$ok)
})
