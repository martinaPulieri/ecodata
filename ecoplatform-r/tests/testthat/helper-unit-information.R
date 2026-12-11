unit_fixture <- function(text="Temperature (°C),bodyLength_mm,value,measurementUnit,type,code\n18.2,12,<0.5 mg/L,mg/L,oxygen,U1\n19.1,15,0.8 mg/L,,oxygen,U2\n") {
  repo<-open_repository(tempfile("unit-test-"));withr::defer(close_repository(repo),envir=parent.frame())
  f<-full_fixture(repo,write_fixture(enc2utf8(text)))
  prep<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)
  list(repo=repo,f=f,table=prep$tables[[1]],preparation=prep)
}
unit_confirm <- function()list(state="confirmed",actor_id="tester",evidence="Reviewed source and scope")
