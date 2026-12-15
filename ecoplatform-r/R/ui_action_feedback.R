# Route feedback by operation identity rather than the browser's last click.
# An attempt's target is scoped to its synchronous handler; background callbacks
# pass their frozen target explicitly.
workspace_action_feedback <- function(state, output, session) {
  active_target <- NULL
  tell <- function(text, kind = "success", target = active_target) {
    state$notice <- text
    state$notice_kind <- kind
    state$notice_target <- target
  }
  attempt <- function(fn, target = NULL) {
    previous <- active_target
    active_target <<- target
    on.exit({ active_target <<- previous }, add = TRUE)
    tryCatch(fn(), error = function(e) tell(paste("Operation not completed:", conditionMessage(e)), "danger", target))
  }
  output$notice <- shiny::renderUI({
    if (is.null(state$notice)) return(NULL)
    target <- state$notice_target
    shiny::div(class = paste0("alert alert-", state$notice_kind),
      role = if (identical(state$notice_kind, "danger")) "alert" else "status",
      `data-feedback-for` = if (!is.null(target)) session$ns(target), state$notice)
  })
  # The source stays bound while its accessible visual copy sits by the action.
  shiny::outputOptions(output, "notice", suspendWhenHidden = FALSE)
  list(tell = tell, attempt = attempt)
}
