# Explicit offline reference preparation helpers. Never called by validation.
select_locality_operation <- function(operations) {
  ok<-operations$instantiable&is.finite(operations$accuracy)&operations$accuracy>=0&operations$accuracy<=50&
    !grepl("ballpark",operations$description,ignore.case=TRUE)
  candidates<-which(ok)
  if(!length(candidates))stop("No accurate, non-ballpark coordinate operation available")
  i<-candidates[order(operations$accuracy[candidates])][[1]]
  as.list(as.data.frame(operations)[i,,drop=FALSE])
}

regional_locality_operation <- function(domain,inverse=TRUE) {
  identity<-switch(domain,mainland=c(number="4",epsg="1660"),sicily=c(number="3",epsg="1664"),
    sardinia=c(number="2",epsg="1662"),stop("Unknown Italian datum domain"))
  p<-sf::sf_proj_pipelines(if(inverse)"EPSG:4326" else "EPSG:4265",
    if(inverse)"EPSG:4265" else "EPSG:4326",axis_order_authority_compliant=FALSE)
  p<-as.data.frame(p)
  p<-p[grepl(paste0("Monte Mario to WGS 84 (",identity[["number"]],")"),p$description,fixed=TRUE),,drop=FALSE]
  op<-select_locality_operation(p);op$epsg_operation<-identity[["epsg"]]
  op$direction<-if(inverse)"inverse" else "forward";op$axis_order<-"traditional GIS longitude/easting, latitude/northing"
  op
}

transform_locality_reference <- function(layer,epsg) {
  source<-sf::st_crs(layer)$epsg
  if(identical(source,as.integer(epsg)))return(list(layer=layer,operations=list(list(source=source,target=epsg,
    description="Native reference coordinates",accuracy=0))))
  domains<-unique(layer$operation_domain);out<-list();operations<-list()
  for(domain in domains) {
    index<-which(layer$operation_domain==domain)
    x<-layer[index,];stages<-list();accuracy<-0
    stage<-function(target,op=NULL){
      from<-sf::st_crs(x)$epsg
      if(from==target)return(invisible(NULL))
      if(is.null(op))op<-select_locality_operation(sf::sf_proj_pipelines(paste0("EPSG:",from),paste0("EPSG:",target),
        axis_order_authority_compliant=FALSE))
      x<<-sf::st_transform(x,crs=paste0("EPSG:",target),pipeline=op$definition,allow_ballpark=FALSE,partial=FALSE)
      stages[[length(stages)+1L]]<<-c(list(source=from,target=target),op);accuracy<<-accuracy+op$accuracy
    }
    if(source==32632L) {
      stage(4326L)
      if(epsg!=4326L){stage(4265L,regional_locality_operation(domain,TRUE));stage(epsg)}
    } else if(source==3003L&&epsg==4326L) {
      stage(4265L);stage(4326L,regional_locality_operation(domain,FALSE))
    } else stage(epsg)
    invalid<-which(!sf::st_is_valid(x));repair<-NULL
    if(length(invalid)) {
      repair<-list(features=as.list(x$feature_id[invalid]),reasons=as.list(sf::st_is_valid(x[invalid,],reason=TRUE)),
        method="sf::st_make_valid on transformed derived reference; original source retained")
      x<-sf::st_make_valid(x)
    }
    if(any(sf::st_is_empty(x))||any(!sf::st_is_valid(x))||
      !all(as.character(sf::st_geometry_type(x))%in%c("POLYGON","MULTIPOLYGON")))stop("Reference transformation produced empty or invalid polygons")
    x$operation_accuracy_m<-accuracy
    out[[length(out)+1L]]<-x
    operations[[length(operations)+1L]]<-list(source=source,target=epsg,domain=domain,accuracy=accuracy,stages=stages,repair=repair,
      limitations="Gauss-Boaga projection may be evaluated beyond the nominal zone meridian for screening; regional datum operation accuracy is not certified for remote minor islands")
  }
  list(layer=do.call(rbind,out),operations=operations)
}

prepare_veneto_lagoons <- function(water) {
  if(!identical(sf::st_crs(water)$epsg,3003L)||!all(c("nome","tipo")%in%names(water)))stop("Unexpected ARPAV waterbody schema or CRS")
  water$source_row<-seq_len(nrow(water))
  water<-water[water$tipo=="Laguna - Valle"&!is.na(water$nome)&nzchar(trimws(water$nome))&
    !toupper(trimws(water$nome))%in%c("N.D.","N.D","ND","-"),]
  labels<-as.character(water$nome)
  # Reviewed grouping only: preserve the named lagoon's parent and subdivisions.
  labels[grepl("^LAGUNA DI VENEZIA($| - )",labels)]<-"Laguna di Venezia"
  groups<-ifelse(labels=="Laguna di Venezia","venezia-parent",paste0("source-row-",water$source_row))
  rows<-lapply(unique(groups),function(group){
    i<-which(groups==group);name<-labels[[i[[1]]]]
    geometry<-sf::st_union(sf::st_geometry(water[i,]))
    alias<-switch(name,"Laguna di Venezia"="Venezia|Laguna Venezia",
      "LAGUNA DI CALERI"="Caleri","LAGUNA DI CAORLE"="Caorle",
      "SACCA DEGLI SCARDOVARI"="Scardovari","SACCA DEL CANARIN"="Canarin","")
    provider_id<-if("hydroidspc"%in%names(water)&&length(i)==1L&&!is.na(water$hydroidspc[[i]]))as.character(water$hydroidspc[[i]]) else ""
    sf::st_sf(kind="locality",name=name,code=if(nzchar(provider_id))provider_id else paste0("ARPAV:",group),
      feature_id=paste0("ARPAV:water:",if(nzchar(provider_id))provider_id else group),locality_type="lagoon",
      parent="Veneto|05|Italy|Italia|IT",aliases=alias,accuracy_m=1,operation_accuracy_m=0,
      source_release="Metadata 2022-07-13; WFS snapshot 2026-12-11",operation_domain="mainland",
      source_features=paste(unique(water$nome[i]),collapse="|"),geometry=geometry)
  })
  do.call(rbind,rows)
}

# Replace only the reviewed Venice parent; retain independent CTR lagoon features.
# Internal waterbody boundaries disappear in this union. The later GIS edition
# supports lagoon-locality screening of the documented 2011 stations, not a
# certified historical shoreline or historical individual-waterbody assignment.
replace_venice_lagoon_extent <- function(lagoons,transition) {
  codes<-c("CS","VLN","VLCS","EC","PNC2","ENC3","ENC4","ENC2","ENC1","PC3","PC1","PC4","PC2","PNC1")
  if(!identical(sf::st_crs(transition)$epsg,3003L)||
    !all(c("COD_CI","SWB_NAME")%in%names(transition)))stop("Unexpected ARPAV transitional waterbody schema or CRS")
  selected<-transition[transition$COD_CI%in%codes,]
  if(nrow(selected)!=14L||anyDuplicated(selected$COD_CI)||!setequal(selected$COD_CI,codes))
    stop("Expected exactly the fourteen reviewed Venice transitional waterbodies")
  if(any(!sf::st_is_valid(selected))||any(sf::st_is_empty(selected)))stop("Unusable Venice waterbody polygons")
  index<-which(lagoons$feature_id=="ARPAV:water:venezia-parent")
  if(length(index)!=1L)stop("Expected one Venice lagoon parent")
  sf::st_geometry(lagoons)[index]<-sf::st_union(sf::st_geometry(selected))
  lagoons$source_features[index]<-paste(codes,collapse="|")
  lagoons$source_release[index]<-"ARPAV transitional waterbodies 2017-2019; metadata 2022-04-15; WFS snapshot 2026-12-11; 2011 lagoon screening suitability reviewed 2026-12-14"
  lagoons
}

prepare_italian_administrative_areas <- function(municipalities,provinces,regions) {
  for(x in list(municipalities,provinces,regions))if(!identical(sf::st_crs(x)$epsg,32632L))stop("Unexpected ISTAT CRS")
  make<-function(x,type,name,code) {
    region<-regions$DEN_REG[match(x$COD_REG,regions$COD_REG)]
    province<-if(type=="municipality")provinces$DEN_UTS[match(x$COD_UTS,provinces$COD_UTS)] else rep("",nrow(x))
    abbreviation<-if(type=="municipality")provinces$SIGLA[match(x$COD_UTS,provinces$COD_UTS)] else rep("",nrow(x))
    parent<-vapply(seq_len(nrow(x)),function(i){
      pi<-if(type=="municipality")match(x$COD_UTS[[i]],provinces$COD_UTS) else NA_integer_
      values<-c("Italy","Italia","IT",if(type!="region")c(region[[i]],strsplit(region[[i]],"/",fixed=TRUE)[[1]],sprintf("%02d",x$COD_REG[[i]])),
        if(type=="municipality")c(province[[i]],abbreviation[[i]],sprintf("%03d",x$COD_UTS[[i]]),
          if("COD_PROV"%in%names(provinces))sprintf("%03d",provinces$COD_PROV[[pi]])))
      paste(unique(values[!is.na(values)&nzchar(values)]),collapse="|")
    },character(1))
    aliases<-if(type=="municipality"&&"COMUNE_A"%in%names(x))ifelse(is.na(x$COMUNE_A)|x$COMUNE_A=="-","",x$COMUNE_A) else rep("",nrow(x))
    if(type=="province")aliases<-vapply(seq_len(nrow(x)),function(i)paste(unique(c(x$SIGLA[[i]],
      if("COD_PROV"%in%names(x))sprintf("%03d",x$COD_PROV[[i]]))),collapse="|"),character(1))
    if(type=="region")aliases<-vapply(strsplit(x[[name]],"/",fixed=TRUE),paste,collapse="|",character(1))
    sf::st_sf(kind="locality",name=as.character(x[[name]]),code=as.character(code),
      feature_id=paste0("ISTAT:",type,":",code),locality_type=type,parent=parent,aliases=aliases,
      accuracy_m=NA_real_,operation_accuracy_m=0,source_release="2026-01-01",
      operation_domain=ifelse(x$COD_REG==19,"sicily",ifelse(x$COD_REG==20,"sardinia","mainland")),
      source_features=as.character(code),geometry=sf::st_geometry(x))
  }
  do.call(rbind,list(make(municipalities,"municipality","COMUNE",municipalities$PRO_COM_T),
    make(provinces,"province","DEN_UTS",sprintf("%03d",provinces$COD_UTS)),
    make(regions,"region","DEN_REG",sprintf("%02d",regions$COD_REG))))
}
