test_that("prepared Gauss-Boaga reference transformations retain a declared CRS", {
  x<-sf::st_sf(operation_domain="mainland",operation_accuracy_m=0,
    geometry=sf::st_sfc(geographic_square(1760000,4990000,1770000,5000000),crs=3003))
  out<-transform_locality_reference(x,3004L)
  expect_equal(sf::st_crs(out$layer)$epsg,3004L)
  expect_true(all(sf::st_is_valid(out$layer)))
  expect_equal(out$operations[[1]]$accuracy,0)
  expect_gt(sf::st_bbox(out$layer)[["xmin"]],2000000)
  expect_equal(sf::st_crs(x)$epsg,3003L)
})

test_that("unreviewed equal lagoon labels remain separate and missing-name sentinels are excluded", {
  water<-sf::st_sf(nome=c("VALLE SAN CARLO","VALLE SAN CARLO","N.D."),hydroidspc=c(10L,20L,30L),
    tipo=rep("Laguna - Valle",3),geometry=sf::st_sfc(geographic_square(0,0,10,10),
      geographic_square(20,0,30,10),geographic_square(40,0,50,10),crs=3003))
  out<-prepare_veneto_lagoons(water)
  expect_equal(nrow(out),2)
  expect_true(all(out$name=="VALLE SAN CARLO"))
  expect_setequal(out$code,c("10","20"))
  expect_equal(length(unique(out$feature_id)),2)
})

test_that("prepared locality geometry is validated once rather than per observation", {
  layer<-sf::st_sf(kind="locality",name="Laguna di Venezia",code="VE",feature_id="VE",locality_type="lagoon",
    parent="Veneto|05",aliases="Venezia",accuracy_m=1,source_release="test",
    geometry=sf::st_sfc(geographic_square(1760000,4990000,1770000,5000000),crs=3003))
  ref<-prepare_geographic_reference(list(places_3003=layer),NULL,
    list(reference_id="indexed",licence="Synthetic",viewpoint="test"))
  calls<-0L;original<-sf::st_is_valid
  testthat::with_mocked_bindings({
    for(x in c("1765000","1765100","1765200"))expect_equal(geographic_locality_assessment(
      projected_coordinate_assessment(x,"4995000","EPSG:3003"),"Venezia",ref,list(type="lagoon"))$outcome,"pass")
  },st_is_valid=function(...){calls<<-calls+1L;original(...)},.package="sf")
  expect_equal(calls,0L)
})

test_that("administrative parents use official zero-padded region and province codes", {
  geom<-sf::st_sfc(geographic_square(700000,5000000,701000,5001000),crs=32632)
  m<-sf::st_sf(COMUNE="Venezia",PRO_COM_T="027042",COMUNE_A="-",COD_REG=5,COD_UTS=27,geometry=geom)
  p<-sf::st_sf(DEN_UTS="Venezia",SIGLA="VE",COD_REG=5,COD_UTS=27,geometry=geom)
  r<-sf::st_sf(DEN_REG="Veneto",COD_REG=5,geometry=geom)
  out<-prepare_italian_administrative_areas(m,p,r)
  expect_true(geographic_alias_matches(out$parent[out$locality_type=="municipality"],"027"))
  expect_true(geographic_alias_matches(out$parent[out$locality_type=="municipality"],"05"))
  expect_false(geographic_alias_matches(out$parent[out$locality_type=="region"],"Veneto"))
})

test_that("regional datum operations are selected by identity rather than overlapping envelopes", {
  for(domain in c("mainland","sicily","sardinia")) {
    op<-regional_locality_operation(domain)
    expect_equal(op$epsg_operation,unname(c(mainland="1660",sicily="1664",sardinia="1662")[[domain]]))
    expect_equal(op$accuracy,4)
    expect_false(grepl("ballpark",op$description,ignore.case=TRUE))
  }
})

test_that("a historical locality cannot pass against a legacy modern layer", {
  layer<-sf::st_sf(kind="locality",name="Venezia",code="VE",geometry=sf::st_sfc(
    geographic_square(1760000,4990000,1770000,5000000),crs=3003))
  ref<-prepare_geographic_reference(list(places_3003=layer),NULL,
    list(reference_id="legacy",licence="Synthetic",viewpoint="test"))
  expect_equal(geographic_locality_assessment(projected_coordinate_assessment("1765000","4995000","EPSG:3003"),
    "Venezia",ref,country_context="historical")$outcome,"uncertain")
})
test_that("Venice screening uses only the fourteen reviewed transitional waterbodies", {
  codes<-c("CS","VLN","VLCS","EC","PNC2","ENC3","ENC4","ENC2","ENC1","PC3","PC1","PC4","PC2","PNC1")
  water<-sf::st_sf(nome=c("LAGUNA DI VENEZIA","VALLE SAN CARLO"),tipo=rep("Laguna - Valle",2),
    geometry=sf::st_sfc(geographic_square(0,0,10,10),geographic_square(100,0,110,10),crs=3003))
  bodies<-sf::st_sf(COD_CI=c(codes,"OTHER"),SWB_NAME=c(codes,"Unrelated lagoon"),
    geometry=sf::st_sfc(lapply(seq_len(15),function(i)geographic_square(i*20,0,i*20+10,10)),crs=3003))
  old<-prepare_veneto_lagoons(water)
  out<-replace_venice_lagoon_extent(old,bodies)
  parent<-out[out$feature_id=="ARPAV:water:venezia-parent",]
  expect_equal(nrow(out),nrow(old))
  expect_equal(length(sf::st_intersects(sf::st_sfc(sf::st_point(c(125,5)),crs=3003),parent)[[1]]),1)
  expect_equal(length(sf::st_intersects(sf::st_sfc(sf::st_point(c(305,5)),crs=3003),parent)[[1]]),0)
  expect_setequal(strsplit(parent$source_features,"|",fixed=TRUE)[[1]],codes)
  expect_match(parent$source_release,"2017-2019")
  expect_identical(out[out$name=="VALLE SAN CARLO",],old[old$name=="VALLE SAN CARLO",])
  expect_error(replace_venice_lagoon_extent(old,bodies[bodies$COD_CI!="ENC3",]),"fourteen")
  expect_error(replace_venice_lagoon_extent(old,rbind(bodies,bodies[1,])),"fourteen")
})
