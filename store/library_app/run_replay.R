# run_replay.R: the page on port 4321 with the replay stand-in on 4322, for looking at it with no model.
# Run from inside store/:  Rscript --no-init-file library_app/run_replay.R
bg <- callr::r_bg(function(script, port) { source("library_app/replay.R"); replay_serve(script, port) },
                  args = list(script = "library_app/recorded/allocation.json", port = 4322L), libpath = .libPaths())
Sys.setenv(LIBRARY_CHAT_BASE_URL = "http://127.0.0.1:4322", LIBRARY_CHAT_MODEL = "replay", LIBRARY_DIR = normalizePath("library/slice", winslash = "/"))
shiny::runApp("library_app", port = 4321L, launch.browser = FALSE)
