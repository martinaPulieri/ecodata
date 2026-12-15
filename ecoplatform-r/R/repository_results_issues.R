# Read-only browser over immutable saved findings and adverse classifications.
# Successes stay in the original full-record views, not in this issue table.
query_results_issues <- function(repo, operation_id, kind="all_issues", page=1L, page_size=25L) {
  get_validation_run(repo,operation_id)
  kind<-contract_enum(kind,c("all_issues","date_checks","dates","calendar","geography","structure","linkage","units","categories","taxonomy",
    "duplicate_check","duplicates","scientific_duplicates","findings","checks"),"issue kind")
  page<-integer_bound(page,"page",.Machine$integer.max)
  page_size<-integer_bound(page_size,"page_size",200L)
  binding<-"m.table_id,m.mapping_id,json_extract(m.detail_json,'$.group_id') AS group_id"
  joins<-"LEFT JOIN validation_mappings m ON m.operation_id=d.operation_id AND m.family=d.family AND m.mapping_index=d.mapping_index"
  # In the combined view, calendar output supersedes its corresponding lexical
  # date issue. Date formats still exposes all its own adverse classifications.
  date_gate<-if(kind%in%c("all_issues","date_checks"))paste("AND NOT EXISTS (SELECT 1 FROM validation_rows c WHERE c.operation_id=d.operation_id",
    "AND c.family='calendar' AND c.mapping_index=d.mapping_index AND c.row_number=d.row_number",
    "AND ((d.status='unrecognised' AND c.status='format_mismatch') OR (d.status='missing' AND c.status='missing')",
    "OR (d.status='incomplete' AND c.status='incomplete') OR (d.status='not_evaluated' AND c.status='not_assessed')))") else ""
  cte<-paste("WITH issues AS (",
    "SELECT d.family,d.mapping_index,d.record_json,",binding,",'finding' AS entry_kind,d.severity,",
    "0 AS source_row,d.finding_id AS stable_id FROM validation_findings d",joins,"WHERE d.operation_id=?",
    "UNION ALL SELECT d.family,d.mapping_index,d.record_json,",binding,",'classification' AS entry_kind,",
    "CASE WHEN d.status IN ('impossible_date','format_mismatch','unrecognised') THEN 'error'",
    "WHEN d.status IN ('missing','incomplete','ambiguous') THEN 'warning' ELSE 'information' END AS severity,",
    "d.row_number AS source_row,CAST(d.row_number AS TEXT) AS stable_id FROM validation_rows d",joins,
    "WHERE d.operation_id=? AND ((d.family='calendar' AND d.status NOT IN",
    "('valid_date','valid_month_year','valid_year','valid_date_component','valid_date_components'))",
    "OR (d.family='dates' AND d.status<>'recognised'",date_gate,")))")
  where<-switch(kind,all_issues="1=1",findings="entry_kind='finding'",checks="1=0",
    date_checks="family IN ('dates','calendar')",
    duplicate_check="family IN ('duplicates','scientific_duplicates')","family=?")
  args<-list(operation_id,operation_id)
  if(identical(where,"family=?"))args<-c(args,list(kind))
  total<-DBI::dbGetQuery(repo$con,paste(cte,"SELECT count(*) AS n FROM issues WHERE",where),params=args)$n
  last<-max(1L,ceiling(total/page_size));page<-min(page,last)
  order<-"ORDER BY CASE severity WHEN 'critical' THEN 0 WHEN 'error' THEN 1 WHEN 'warning' THEN 2 ELSE 3 END,family,mapping_index,source_row,stable_id"
  rows<-DBI::dbGetQuery(repo$con,paste(cte,"SELECT * FROM issues WHERE",where,order,"LIMIT ? OFFSET ?"),
    params=c(args,list(page_size,(as.double(page)-1)*page_size)))
  records<-lapply(seq_len(nrow(rows)),function(i) {
    nullable<-function(name)if(is.na(rows[[name]][i]))NULL else rows[[name]][i]
    list(family=rows$family[i],kind=rows$entry_kind[i],severity=rows$severity[i],
      table_id=nullable("table_id"),mapping_id=nullable("mapping_id"),group_id=nullable("group_id"),
      record=decode_json(rows$record_json[i]))
  })
  list(total=total,page=page,page_size=page_size,records=records)
}
