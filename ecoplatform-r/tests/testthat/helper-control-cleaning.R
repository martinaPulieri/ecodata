control_cleaning_fixture<-function(repo,extra=FALSE) {
  rows<-list(c("OBS-001","São Tomé\u0007","plain"),
    c("OBS-002","plain","\u007fConcentration: 12 µg/L – 20 °C"),
    c("OBS-003","North\u200bSea","plain"),c("OBS-004","plain","\ufeffSediment sample"),
    c("OBS-005\u0007","plain","plain"),c("OBS-006","plain","taxon: \ufffd"))
  if(extra)rows<-c(rows,list(c("OBS-007","plain","line\nnext"),c("OBS-008","plain","می\u200cرود"),
    c("OBS-009","plain","\U0001f469\u200d\U0001f52c"),c("OBS-010","plain","e\u0301\u0007")))
  quote<-function(v)paste0('"',gsub('"','""',v,fixed=TRUE),'"')
  text<-paste0("occurrenceID,locality,sampleNotes\n",paste(vapply(rows,function(r)paste(quote(r),collapse=","),character(1)),collapse="\n"),"\n")
  cleaning_fixture(repo,text,name="control_characters_example.csv")
}
