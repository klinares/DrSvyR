# app.R: one page that asks the library. A chat (shinychat::chat_ui) over an ellmer client with the
#   library's lookups registered as tools (R/library_tools_ellmer.R). The search loop runs in this R
#   process; the user sees each lookup as a row that opens to the reference.
# Run from inside store/:  Rscript -e "shiny::runApp('library_app', port = 4321)"
# Settings, all from the environment; the key is read when a call is made and is never printed or stored:
#   LIBRARY_DIR            the store folder (default ../library/slice)
#   LIBRARY_CHAT_BASE_URL  an OpenAI-compatible endpoint. Unset: the page loads and says no model is set.
#   LIBRARY_CHAT_MODEL     the model's name there
#   LIBRARY_CHAT_KEY_VAR   the NAME of the environment variable that holds the key (default LIBRARY_CHAT_KEY)
# No live call is made by any test: tests/test_library_app.R points the base URL at library_app/replay.R.

suppressPackageStartupMessages({ library(shiny); library(bslib); library(dplyr); library(purrr); library(stringr); library(tibble) })
STORE <- if (file.exists("R/library_tools.R")) "." else ".."
walk(file.path(STORE, "R", c("library_tools.R", "library_tools_ellmer.R")), source)

LIB_DIR <- Sys.getenv("LIBRARY_DIR", file.path(STORE, "library", "slice"))
# The skill is found and loaded through btw (btw_tool_skill), from store/skills and nowhere else.
SKILL <- "survey-library-search"
options(btw.skills.paths = normalizePath(file.path(STORE, "skills"), winslash = "/"))
lib <- lib_open(LIB_DIR)
onStop(function() lib_close(lib))

# The skill's instructions, as btw's skill tool hands them to a model: loaded once here, so that every
#   answer starts with them and no turn is spent on asking for them.
system_prompt <- function() {
  load_skill = btw::btw_tools("skills")[[1]]
  paste(unlist(load_skill(name = SKILL)@value), collapse = "\n")
}

library_client <- function() {
  base = Sys.getenv("LIBRARY_CHAT_BASE_URL")
  if (!nzchar(base)) return(NULL)
  key_var = Sys.getenv("LIBRARY_CHAT_KEY_VAR", "LIBRARY_CHAT_KEY")
  client = ellmer::chat_openai_compatible(base_url = base, model = Sys.getenv("LIBRARY_CHAT_MODEL", "replay"), system_prompt = system_prompt(),
                                          credentials = function() Sys.getenv(key_var, "none"), echo = "none")
  client$register_tools(lib_tools(lib))
  client
}

ui <- page_fillable(
  title = "Ask the survey methods library",
  h4("Ask the survey methods library"),
  shinychat::chat_ui("chat", fill = TRUE, placeholder = "Ask a question about survey methods",
                     greeting = "Ask a question. Each lookup shows as a row you can open to see where the answer comes from."))

server <- function(input, output, session) {
  client <- library_client()
  observeEvent(input$chat_user_input, {
    if (is.null(client)) return(shinychat::chat_append("chat", "No model is set for this page yet (LIBRARY_CHAT_BASE_URL)."))
    msg = input$chat_user_input
    if (nzchar(Sys.getenv("LIBRARY_DEBUG"))) utils::str(msg)
    shinychat::chat_append("chat", client$stream_async(!!!as.list(msg), stream = "content"))
  })
}

shinyApp(ui, server)
