date_cleaning_fixture<-function(repo) {
  text<-paste0('occurrenceID,eventDate,collectionDate\n',
    'OBS-001,2024/03/07,\nOBS-002,2024-3-7,\nOBS-003,2024.12.31,\n',
    'OBS-004,,21/03/2024\nOBS-005,03/04/2024,\nOBS-006,31/02/2024,\n',
    'OBS-007,07/03/24,\nOBS-008,2024-03,\nOBS-009,2024-03-07T10:30:00+02:00,\n',
    'OBS-010,2024-03-07,\nOBS-011,2024-02-29,29/02/2024\n')
  v<-register_input(write_fixture(text),list(title="Date cleaning example"),repo,original_names="observations.csv")
  table<-new_validation_table(v$version_id,v$resource_ids[1],c("occurrenceID","eventDate","collectionDate"))
  m1<-new_date_mapping(table,"event","sampling_date",c(value=1L),"user","tester","Confirmed date field",TRUE)
  m2<-new_date_mapping(table,"collection","sampling_date",c(value=2L),"user","tester","Confirmed collection date",TRUE,
    declared_pattern="dmy-slash",date_order="DMY",date_order_evidence="Confirmed collection field format")
  cfg<-make_config(repo,v$version_id,validation_spec=new_validation_spec(list(m1,m2),pattern_version="date-patterns-1.3",
    enabled_patterns=c("ymd-dash","dmy-slash","mdy-slash")))
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","date-cleaning-source",families="dates")
  execute_validation_run(repo$root,run$operation_id,"date-cleaning-test")
  list(v=v,cfg=cfg,table=table,run=run$operation_id)
}
