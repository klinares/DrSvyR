# llm_key.R: the key box on Start here. A key is pasted, the connection is
#   checked at once, and the status says whether the analyst can proceed.
#   Function definitions and constants only.

# The endpoint and the model, in the repository so a change is a commit. The
#   key is never here: it is pasted in the app or set on the server as key_var.
APP_LLM <- list(
  format   = "anthropic",                      # or "openai" for an OpenAI-style endpoint
  base_url = "https://api.anthropic.com/v1",
  key_var  = "ANTHROPIC_API_KEY",
  model    = "claude-opus-5")

# Keys pasted in the app, by session. Kept in memory for the session only.
.app_keys <- new.env(parent = emptyenv())

# The key in force for a session: the one pasted, else the server's, else "".
key_in_force <- function(token) .app_keys[[token]] %||% Sys.getenv(APP_LLM$key_var)

# Whether the endpoint answers with this key and lists the model. It asks for
#   the endpoint's model list: no prompt is sent and no tokens are used. The
#   key is never put in the message.
check_connection <- function(key, cfg = APP_LLM, list_models = NULL) {
  if (!nzchar(key)) return(list(ok = FALSE, message = "No key was given."))
  list_models = list_models %||%
    (if (identical(cfg$format, "anthropic")) ellmer::models_anthropic else ellmer::models_openai)
  ids = tryCatch(suppressWarnings(list_models(base_url = cfg$base_url, api_key = key))$id,
                 error = function(e) e)
  if (inherits(ids, "error"))
    return(list(ok = FALSE, message = paste0(
      "The endpoint did not answer with this key. It said: ",
      substr(gsub(key, "[key]", conditionMessage(ids), fixed = TRUE), 1, 240))))
  if (!cfg$model %in% ids)
    return(list(ok = FALSE, message = paste0(
      "Connected, but the endpoint does not list ", cfg$model, ", the model this tool is set to use.")))
  list(ok = TRUE, message = paste0("Connected. ", cfg$model, " is available."))
}

mod_key_ui <- function(id) {
  ns <- NS(id)
  bslib::card(
    bslib::card_header("Your API key"),
    tags$p(class = "small text-muted", "Paste a key and press the button. The tool asks the ",
           "endpoint for its list of models, which sends no prompt and costs nothing, and ",
           "says here whether you can proceed. The key is kept for this session only."),
    passwordInput(ns("key"), NULL, width = "100%", placeholder = "Paste your key here"),
    div(actionButton(ns("save"), "Use this key and check it", class = "btn-primary"),
        actionButton(ns("clear"), "Forget it")),
    uiOutput(ns("status")))
}

# Sets state$key_ok, which pages that need the model read. check is
#   check_connection(); a test passes its own.
mod_key_server <- function(id, state, check = check_connection) {
  moduleServer(id, function(input, output, session) {
    token <- session$token
    checked <- reactiveVal(NULL)
    run_check <- function() {
      key = key_in_force(token)
      r = if (nzchar(key)) withProgress(message = "Checking the connection", value = 0.5, check(key))
      checked(r)
      state$key_ok <- isTRUE(r$ok)
    }
    observeEvent(input$save, {
      k = trimws(input$key %||% "")
      if (!nzchar(k)) return(showNotification("Nothing pasted.", type = "warning"))
      assign(token, k, envir = .app_keys)
      updateTextInput(session, "key", value = "")
      run_check()
    })
    observeEvent(input$clear, {
      if (exists(token, envir = .app_keys)) rm(list = token, envir = .app_keys)
      run_check()
    })
    # A key set on the server is checked once, when the session opens.
    observeEvent(TRUE, run_check(), once = TRUE)
    session$onSessionEnded(function()
      if (exists(token, envir = .app_keys)) rm(list = token, envir = .app_keys))

    output$status <- renderUI({
      r = checked()
      if (is.null(r)) status_line("wait", "No key yet. Paste one to use the chat; the rest of the tool works without it.")
      else if (isTRUE(r$ok)) status_line("ok", r$message, " You can proceed.")
      else status_line("bad", r$message)
    })
  })
}
