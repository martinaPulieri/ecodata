geographic_square <- function(x0,y0,x1,y1) sf::st_polygon(list(matrix(
  c(x0,y0,x1,y0,x1,y1,x0,y1,x0,y0),ncol=2,byrow=TRUE)))

synthetic_geographic_reference <- function() {
  countries<-sf::st_sf(unit_id=c("A","B"),code=c("AA","BB"),name=c("Alpha","Beta"),
    geometry=sf::st_sfc(geographic_square(0,0,10,10),geographic_square(10,0,20,10),crs=4326))
  layers<-list(countries=countries,
    land=sf::st_sfc(geographic_square(-5,-5,25,15),crs=4326),
    lakes=sf::st_sfc(geographic_square(4,4,6,6),crs=4326),
    disputed=sf::st_sfc(geographic_square(9,2,11,4),crs=4326))
  lookup<-data.frame(unit_id=c("A","B"),code=c("AA","BB"),name=c("Alpha","Beta"))
  prepare_geographic_reference(layers,lookup,list(reference_id="synthetic-1.0",licence="Synthetic test fixture",
    viewpoint="synthetic",limitations=as.list(c("coarse_screening","historical_boundaries_not_assessed"))))
}

geographic_case <- function(lon=2,lat=2,values=list(country_code="AA",environment="land"),reference=synthetic_geographic_reference(),...) {
  check_geographic_consistency(check_coordinate_pair(as.character(lat),as.character(lon),crs="EPSG:4326"),
    values=values,reference=reference,environment_values=list(marine="sea",terrestrial="land"),...)
}
