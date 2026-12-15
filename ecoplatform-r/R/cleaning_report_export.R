# Converter discovery is local and explicit. No download/install or network
# reference access occurs while a user requests a report.
report_quarto <- function() {
  package<-getNamespaceInfo(asNamespace("ecodata"),"path")
  candidates<-c(Sys.getenv("ECODATA_QUARTO"),Sys.which("quarto"),
    file.path(dirname(dirname(package)),"report-tools","bin","quarto.exe"),
    "C:/Program Files/Quarto/bin/quarto.exe",
    file.path(Sys.getenv("LOCALAPPDATA"),"Programs/Quarto/bin/quarto.exe"))
  candidates<-candidates[nzchar(candidates)&file.exists(candidates)]
  if(!length(candidates))stop("Quarto is required for reports. Install Quarto or set ECODATA_QUARTO to its executable.",call.=FALSE)
  normalizePath(candidates[1],winslash="/",mustWork=TRUE)
}

report_browser <- function() {
  candidates<-c(Sys.getenv("ECODATA_REPORT_BROWSER"),Sys.which(c("google-chrome","chromium","chromium-browser","chrome","msedge")),
    "C:/Program Files/Google/Chrome/Application/chrome.exe","C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
    "C:/Program Files/Microsoft/Edge/Application/msedge.exe","/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
  candidates<-candidates[nzchar(candidates)&file.exists(candidates)]
  if(!length(candidates))stop("Chrome or Edge is required for PDF reports. Set ECODATA_REPORT_BROWSER to its executable.",call.=FALSE)
  normalizePath(candidates[1],winslash="/",mustWork=TRUE)
}

cleaning_report_filename <- function(model,format) {
  format<-contract_enum(format,c("pdf","html","docx"),"report format")
  title<-gsub("[^A-Za-z0-9_-]+","-",model$title)
  title<-substr(gsub("^-+|-+$","",title),1,70)
  if(!nzchar(title))title<-"dataset"
  paste0(title,"_v",model$version_number,"_validation-cleaning-report.",format)
}

report_run_converter <- function(command,args,timeout=180000) {
  result<-processx::run(command,args,timeout=timeout,error_on_status=FALSE,
    windows_hide_window=TRUE,echo=FALSE)
  if(result$status!=0L)stop("Report converter failed: ",paste(utils::tail(strsplit(result$stderr,"\n",fixed=TRUE)[[1]],5),collapse=" "),call.=FALSE)
  invisible(result)
}

# A session-scoped endpoint serves HTML inline, without an attachment header.
# Resolve the selection when requested, so switching datasets cannot leave a
# cached report from the previous selection behind the preview link.
cleaning_report_browser_response <- function(model_fn) {
  path<-tempfile("ecodata-report-view-",fileext=".html")
  on.exit(unlink(path),add=TRUE)
  headers<-list("Content-Type"="text/html; charset=utf-8","Content-Disposition"="inline",
    "Cache-Control"="no-store","X-Content-Type-Options"="nosniff")
  tryCatch({
    write_cleaning_report(model_fn(),path,"html")
    list(status=200L,headers=headers,body=readBin(path,"raw",n=file.info(path)$size))
  },error=function(e){
    headers[["Content-Type"]]<-"text/plain; charset=utf-8"
    list(status=500L,headers=headers,body=charToRaw(enc2utf8(paste("Unable to show report:",conditionMessage(e)))))
  })
}

# Word does not consistently inherit cantSplit from table styles. Apply it to
# native rows so a finding's columns stay together when the table spans pages.
report_word_rows <- function(path,work) {
  root<-file.path(work,"word-layout");dir.create(root)
  utils::unzip(path,exdir=root)
  document<-file.path(root,"word","document.xml")
  xml<-xml2::read_xml(document);ns<-c(w="http://schemas.openxmlformats.org/wordprocessingml/2006/main")
  for(row in xml2::xml_find_all(xml,"//w:tbl/w:tr",ns)) {
    props<-xml2::xml_find_first(row,"w:trPr",ns)
    if(inherits(props,"xml_missing"))props<-xml2::xml_add_child(row,"w:trPr",.where=0)
    if(inherits(xml2::xml_find_first(props,"w:cantSplit",ns),"xml_missing"))xml2::xml_add_child(props,"w:cantSplit",.where=0)
  }
  xml2::write_xml(xml,document)
  rebuilt<-file.path(work,"report-styled.docx")
  # OPC packages contain file entries only. Explicit directory entries created
  # by zipr have a zero extraction version that Word rejects as corrupt.
  zip::zipr(rebuilt,list.files(root,all.files=TRUE,no..=TRUE,recursive=TRUE),root=root,mode="mirror")
  if(!file.copy(rebuilt,path,overwrite=TRUE))stop("Cannot complete Word report layout")
  invisible(path)
}

#' Render the same saved report model as HTML, Word or PDF
#' @param model Snapshot returned by build_cleaning_report().
#' @param destination Requested output file; its parent directory must exist.
#' @param format One of html, docx, pdf. PDF prints the same HTML through Chrome.
#' @return Destination invisibly. Temporary source/converter files are removed on
#'   success or failure. Quarto execution is disabled and all source text escaped.
write_cleaning_report <- function(model,destination,format) {
  format<-contract_enum(format,c("pdf","html","docx"),"report format")
  quarto<-report_quarto()
  browser<-if(format=="pdf")report_browser() else NULL
  work<-tempfile("ecodata-report-");dir.create(work)
  on.exit(unlink(work,recursive=TRUE,force=TRUE),add=TRUE)
  css<-system.file("reports","cleaning-report.css",package="ecodata",mustWork=TRUE)
  if(!file.copy(css,file.path(work,"report.css")))stop("Cannot prepare report styles")
  reference<-system.file("reports","cleaning-report-reference.docx",package="ecodata",mustWork=TRUE)
  if(!file.copy(reference,file.path(work,"report-reference.docx")))stop("Cannot prepare Word report styles")
  header<-c("---","lang: en","execute:","  enabled: false","format:","  html:",
    "    theme: none","    embed-resources: true","    html-math-method: plain","    css: report.css",
    "    toc: false","  docx:","    toc: false","    reference-doc: report-reference.docx","---","")
  source<-file.path(work,"report.qmd")
  writeLines(enc2utf8(c(header,cleaning_report_document(model))),source,useBytes=TRUE)
  target<-if(format=="pdf")"html" else format
  report_run_converter(quarto,c("render",source,"--to",target,"--no-execute","--quiet"))
  result<-file.path(work,paste0("report.",target))
  if(format=="docx")report_word_rows(result,work)
  if(format=="pdf") {
    html<-normalizePath(result,winslash="/",mustWork=TRUE)
    result<-file.path(work,"report.pdf")
    uri<-paste0("file:///",utils::URLencode(html,reserved=FALSE))
    report_run_converter(browser,c("--headless","--disable-gpu","--disable-background-networking",
      "--no-first-run","--no-default-browser-check","--no-pdf-header-footer",
      paste0("--user-data-dir=",file.path(work,"browser-profile")),
      paste0("--print-to-pdf=",normalizePath(result,winslash="/",mustWork=FALSE)),uri))
  }
  if(!file.exists(result)||file.info(result)$size<100L)stop("Report converter did not create a complete document")
  signature<-readBin(result,"raw",5L)
  if(format=="pdf"&&!identical(rawToChar(signature),"%PDF-"))stop("PDF converter returned an invalid document")
  if(format=="docx"&&!"word/document.xml"%in%utils::unzip(result,list=TRUE)$Name)stop("Word converter returned an invalid document")
  # Publish only a successfully rendered file; a failed conversion never leaves
  # a misleading empty download at the caller's destination.
  if(!file.copy(result,destination,overwrite=TRUE))stop("Cannot publish report download")
  invisible(destination)
}
