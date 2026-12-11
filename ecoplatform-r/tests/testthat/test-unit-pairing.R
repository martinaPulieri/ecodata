test_that("long pairing creates scoped measurements without treating roles as values", {
  x<-unit_fixture("measurementType,measurementValue,measurementUnit\nlength,12,mm\nweight,<0.5,g\nlength,15,\n")
  before<-serialize(x$table,NULL)
  plan<-unit_pairing_plan(x$table,"long",1,type_position=0,pairs=list(list(position=1,kind="column",unit_position=2)))
  expect_length(plan$measurements,2)
  expect_equal(vapply(plan$measurements,function(m)m$position,numeric(1)),c(1,1))
  expect_equal(vapply(plan$measurements,function(m)m$scope$type_value,character(1)),c("length","weight"))
  expect_equal(plan$preview$`Original value`,c("12","15","<0.5"))
  expect_equal(plan$preview$`Original unit`,c("mm","","g"))
  expect_identical(serialize(x$table,NULL),before)
  expect_error(unit_pairing_plan(x$table,"long",c(0,1)),"one value")
  expect_error(unit_pairing_plan(x$table,"long",1,type_position=1),"distinct")
  expect_error(unit_pairing_plan(x$table,"long",1,type_position=0,pairs=list(list(position=1,kind="column",unit_position=0))),"distinct")
})

test_that("wide pairing assigns different or shared unit columns positionally", {
  x<-unit_fixture("value,value,unitA,unitB\n1,2,mm,g\n3,4,cm,kg\n")
  plan<-unit_pairing_plan(x$table,"wide",c(0,1),pairs=list(
    list(position=0,kind="column",unit_position=2),list(position=1,kind="column",unit_position=3)))
  expect_length(plan$measurements,2)
  expect_equal(vapply(plan$measurements,function(m)m$source$position,numeric(1)),c(2,3))
  expect_equal(plan$preview$`Value column`,c(1,1,2,2))
  shared<-unit_pairing_plan(x$table,"wide",c(0,1),pairs=list(
    list(position=0,kind="column",unit_position=2),list(position=1,kind="column",unit_position=2)))
  expect_equal(vapply(shared$measurements,function(m)m$source$position,numeric(1)),c(2,2))
  expect_error(unit_pairing_plan(x$table,"wide",c(0,2),pairs=list(list(position=0,kind="column",unit_position=2))),"unit column.*measurement")
  expect_error(unit_pairing_plan(x$table,"wide",0,pairs=list(list(position=0,kind="column"))),"unit column")
})

test_that("saved layout and non-column sources are restored without vocabulary comparison", {
  x<-unit_fixture();m<-new_unit_source_mapping(x$table,0,list(kind="header",expression="\u00b0C"),confirmation=unit_confirm())
  m$setup_layout<-"long"
  d<-unit_pairing_defaults(x$table,list(m))
  expect_equal(d$layout,"long");expect_equal(d$values,0)
  testthat::with_mocked_bindings({
    p<-unit_pairing_plan(x$table,"wide",0,pairs=list(list(position=0,kind="header")),saved=list(m))
    expect_equal(p$measurements[[1]]$source$expression,"\u00b0C")
  },check_unit_vocabulary=function(...)stop("No QUDT during pairing"),.package="ecodata")
})

test_that("pairing previews honour saved row scopes and registered metadata sources", {
  x<-unit_fixture("length_mm\n12\n15\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="header",expression="mm"),scope=list(rows=c(2,2)),confirmation=unit_confirm())
  p<-unit_pairing_plan(x$table,"wide",0,saved=list(m))
  expect_equal(p$preview$`Data row`,2)
  dict<-x$table;dict$table_id<-paste0(x$table$resource_id,":units")
  dict$schema<-new_validation_table(dict$version_id,dict$resource_id,c("unit"),"units")
  dict$data<-data.frame(unit="g");dict$record_ids<-"dictionary:1"
  m<-new_unit_source_mapping(x$table,0,list(kind="metadata",table_id=dict$table_id,row=1,unit_position=0,reference="Registered dictionary"),confirmation=unit_confirm())
  p<-unit_pairing_plan(x$table,"wide",0,saved=list(m),metadata_sources=list(dict))
  expect_equal(p$preview$`Original unit`,c("g","g"))
})

test_that("mixed saved layouts restore one coherent value/type cohort", {
  x<-unit_fixture("a,b,type,unit\n1,2,length,mm\n3,4,weight,g\n")
  wide<-new_unit_source_mapping(x$table,0,list(kind="manual",expression="mm",reference="Protocol"),confirmation=unit_confirm());wide$setup_layout<-"wide"
  long<-new_unit_source_mapping(x$table,1,list(kind="column",position=3),scope=list(type_position=2,type_value="weight"),confirmation=unit_confirm());long$setup_layout<-"long"
  d<-unit_pairing_defaults(x$table,list(wide,long))
  expect_equal(d$layout,"wide");expect_equal(d$values,0);expect_null(d$type_position)
  d<-unit_pairing_defaults(x$table,list(long,wide))
  expect_equal(d$layout,"long");expect_equal(d$values,1);expect_equal(d$type_position,2)
})
