# test_profiles.R: the model profiles, the guard and the key box's check. No model and no network:
# every request is answered by httr2::with_mocked_responses(). Run from inside SurvAI/:
#   Rscript --no-init-file tests/test_profiles.R

Sys.unsetenv(c("SURVAI_PROFILE", "ANTHROPIC_API_KEY", "OPENROUTER_API_KEY", "SURVAI_WORK_API_KEY"))
source("tests/load.R")
source("tests/scripted_chat.R")

key <- "sk-ant-test-0000"
other_key <- "sk-or-test-0000"
ANTHROPIC_MESSAGES <- "https://api.anthropic.com/v1/messages"
HAIKU <- "claude-haiku-5-5"
SONNET <- "claude-sonnet-5-6"

# Every request is kept; answer(req) is the reply.
seen <- new.env(parent = emptyenv())
mocked <- function(code, answer = function(req) stop("a request was sent")) {
  seen$requests <- list()
  httr2::with_mocked_responses(function(req) {
    seen$requests <- c(seen$requests, list(req))
    answer(req)
  }, code)
}
reply_in <- function(format) function(req) httr2::response_json(body = scripted_body(say("ok"), 1, format))
header <- function(req, name) {
  h <- httr2::req_get_headers(req, "reveal")
  h[[which(tolower(names(h)) == name)]]
}
message_of <- function(expr) tryCatch({
  expr
  ""
}, error = function(e) conditionMessage(e))

# One call of a role: the interviewer through llm_complete(), EstimatoR's through make_chat_live(),
# ExpeRt's through model_chat() with the kind of call that uses the role.
call_role <- function(profile, role, key) {
  if (role == "interviewer") return(llm_complete("s", "hello", key, cfg = profile_chat_llm(profile)))
  if (role %in% EST_ROLES) return(make_chat_live(key, profile)(role, "s")$chat("hello", echo = "none"))
  kind <- c(worker = "plan", adviser = "answer", manager = "manager")[[role]]
  call_model(call_model_for(profile, kind), kind, "s", "hello", key)
}

# ---- 1. what each home role sends ------------------------------------------------------------------

expected <- list(home = c(interviewer = HAIKU, postdoc = HAIKU, faculty = SONNET, worker = HAIKU, adviser = HAIKU,
                          manager = HAIKU),
                 home_sonnet = c(interviewer = SONNET, postdoc = SONNET, faculty = SONNET, worker = SONNET,
                                 adviser = SONNET, manager = SONNET))
iwalk(expected, function(ids, profile) {
  iwalk(ids, function(id, role) {
    mocked(call_role(profile, role, key), reply_in("anthropic"))
    req <- seen$requests[[1]]
    ok(paste("1.", profile, role, "sends", id, "to the Claude API with the key given"),
       length(seen$requests) == 1 && req$url == ANTHROPIC_MESSAGES && req$body$data$model == id &&
         identical(header(req, "x-api-key"), key))
  })
})

# ---- 2. home_sonnet is home with Sonnet ------------------------------------------------------------

without_ids <- function(p) map(p, function(v) if (is.list(v)) v[!names(v) %in% c("id", "price")] else v)
ok("2. home_sonnet equals home except for the ids and their prices",
   identical(without_ids(MODEL_PROFILES$home), without_ids(MODEL_PROFILES$home_sonnet)))
ok("2. all its ids are Sonnet 5.6",
   all(map_chr(MODEL_PROFILES$home_sonnet[PROFILE_CHAT_ROLES], "id") == SONNET))

# ---- 3. work ---------------------------------------------------------------------------------------

unfilled <- message_of(mocked(profile_chat_llm("work")))
ok("3. unfilled work stops and names what to set",
   grepl("'work' profile is not filled in", unfilled, fixed = TRUE) &&
     all(map_lgl(c("format", "base_url", "interviewer$id"), grepl, x = unfilled, fixed = TRUE)) &&
     length(seen$requests) == 0)
unfilled <- message_of(mocked(make_chat_live(key, "work")))
ok("3. and so does make_chat_live(), naming the postdoc's",
   grepl("postdoc$id", unfilled, fixed = TRUE) && length(seen$requests) == 0)

MODEL_PROFILES$work_filled <- utils::modifyList(MODEL_PROFILES$work, list(
  format = "openai", base_url = "https://work.example.test/v1",
  interviewer = list(id = "work-small"), postdoc = list(id = "work-middle"), faculty = list(id = "work-large"),
  worker = list(id = "work-small"), adviser = list(id = "work-large"), manager = list(id = "work-middle")))
iwalk(c(interviewer = "work-small", postdoc = "work-middle", faculty = "work-large", worker = "work-small",
        adviser = "work-large", manager = "work-middle"), function(id, role) {
  mocked(call_role("work_filled", role, "work-test-0000"), reply_in("openai"))
  req <- seen$requests[[1]]
  ok(paste("3. a filled work", role, "calls its own address with its own id"),
     length(seen$requests) == 1 && req$url == "https://work.example.test/v1/chat/completions" &&
       req$body$data$model == id && identical(header(req, "authorization"), "Bearer work-test-0000"))
})

# ---- 4. no Claude model through OpenRouter ---------------------------------------------------------

routed <- function(id) {
  utils::modifyList(MODEL_PROFILES$home, list(
    format = "openai", base_url = "https://openrouter.ai/api/v1", key_env = "OPENROUTER_API_KEY",
    interviewer = list(id = id), postdoc = list(id = id), faculty = list(id = id), worker = list(id = id),
    adviser = list(id = id), manager = list(id = id)))
}
walk(c("anthropic/claude-haiku-5.5", "Claude-X", "claude-sonnet-5-6"), function(id) {
  MODEL_PROFILES$routed <<- routed(id)
  said <- mocked(c(message_of(profile_model("routed", "faculty")),
                   message_of(profile_chat_llm("routed")),
                   message_of(make_chat_live(other_key, "routed"))))
  ok(paste("4. the guard stops", id, "on OpenRouter at all three doors"),
     all(grepl("not called through OpenRouter", said, fixed = TRUE)) && length(seen$requests) == 0)
})
MODEL_PROFILES$routed <- routed("openai/text-embedding-3-large")
ok("4. it lets another model through",
   profile_model("routed", "faculty")$id == "openai/text-embedding-3-large" &&
     profile_chat_llm("routed")$model == "openai/text-embedding-3-large" &&
     is.function(make_chat_live(other_key, "routed")))

# ---- 5. the key box --------------------------------------------------------------------------------

refused <- mocked(survai_key_check(other_key))
ok("5. an OpenRouter key on the Claude API is refused with no request",
   !refused$ok && refused$message == SURVAI_OPENROUTER_KEY && length(seen$requests) == 0)
refused <- mocked(survai_key_check(key, cfg = profile_chat_llm("work_filled")))
ok("5. an Anthropic key on another endpoint is refused with no request",
   !refused$ok && refused$message == SURVAI_ANTHROPIC_KEY && length(seen$requests) == 0)

status <- function(code, body = list()) function(req) httr2::response_json(status_code = code, body = body)
asked <- function() map_chr(seen$requests, "url")
models_url <- paste0("https://api.anthropic.com/v1/models/", c(HAIKU, SONNET))
right <- mocked(survai_key_check(key), status(200))
ok("5. a right key asks for each distinct model once",
   right$ok && identical(asked(), models_url) &&
     all(map_lgl(seen$requests, function(r) identical(header(r, "authorization"), paste("Bearer", key)))) &&
     all(map_lgl(c(HAIKU, SONNET), grepl, x = right$message, fixed = TRUE)))
MODEL_PROFILE <- "home_sonnet"
one <- mocked(survai_key_check(key, cfg = profile_chat_llm("home_sonnet")), status(200))
ok("5. and home_sonnet once", one$ok && identical(asked(), models_url[2]))
MODEL_PROFILE <- "home"

wrong <- mocked(survai_key_check(key), status(401))
ok("5. 401 says the key is unknown, and nothing more is asked",
   !wrong$ok && grepl("does not know this key", wrong$message, fixed = TRUE) && length(seen$requests) == 1)
unlisted <- mocked(survai_key_check(key), function(req)
  httr2::response_json(status_code = if (grepl(SONNET, req$url)) 404L else 200L, body = list()))
ok("5. 404 names the model that is not listed",
   !unlisted$ok && grepl(paste("does not list", SONNET), unlisted$message, fixed = TRUE) &&
     length(seen$requests) == 2)
failed <- mocked(survai_key_check(key), status(500, list(error = list(message = paste("broke with", key)))))
ok("5. the key is in no message",
   !failed$ok && grepl("[key]", failed$message, fixed = TRUE) &&
     !any(grepl(key, c(refused$message, right$message, wrong$message, unlisted$message, failed$message),
                fixed = TRUE)))
listed <- mocked(survai_key_check("work-test-0000", cfg = profile_chat_llm("work_filled"),
                                  models = c("work-small", "work-large")),
                 function(req) httr2::response_json(body = list(data = list(
                   list(id = "work-small", created = 1, owned_by = "w"),
                   list(id = "work-large", created = 1, owned_by = "w")))))
ok("5. another endpoint is asked for its model list, once per model",
   listed$ok && identical(asked(), rep("https://work.example.test/v1/models", 2)))

# ---- 6. the app starts, or says why not ------------------------------------------------------------

starter <- tempfile(fileext = ".R")
writeLines(c('.libPaths(c("C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix", .libPaths()))',
             'app <- shiny::shinyAppDir(".")',
             'cat("STARTED", APP_LLM$model, APP_LLM$base_url, "\\n")'), starter)
start <- function(profile) {
  if (is.na(profile)) Sys.unsetenv("SURVAI_PROFILE") else Sys.setenv(SURVAI_PROFILE = profile)
  on.exit(Sys.unsetenv("SURVAI_PROFILE"))
  said <- suppressWarnings(system2(file.path(R.home("bin"), "Rscript"), c("--no-init-file", shQuote(starter)),
                                   stdout = TRUE, stderr = TRUE))
  list(status = attr(said, "status") %||% 0L, said = paste(said, collapse = " "))
}
walk2(list(NA_character_, "home_sonnet"), c(HAIKU, SONNET), function(profile, id) {
  r <- start(profile)
  ok(paste("6. the app starts with", id, "when SURVAI_PROFILE is", if (is.na(profile)) "unset" else profile),
     r$status == 0 && grepl(paste("STARTED", id, "https://api.anthropic.com/v1"), r$said, fixed = TRUE))
})
r <- start("work")
ok("6. it stops on an unfilled work profile and says what to set",
   r$status != 0 && grepl("'work' profile is not filled in", r$said, fixed = TRUE) &&
     !grepl("STARTED", r$said, fixed = TRUE))
r <- start("nonsense")
ok("6. it stops on a name that is no profile and lists them",
   r$status != 0 && grepl("which is not a profile", r$said, fixed = TRUE) &&
     grepl("home, home_sonnet, work", r$said, fixed = TRUE) && !grepl("STARTED", r$said, fixed = TRUE))

# ---- 7. the files ----------------------------------------------------------------------------------

files <- list.files(".", recursive = TRUE, all.files = TRUE)
# llm.R is shared and still names its own default; this file holds the pattern. data/ is the library's
# copy, not the tool's text.
scanned <- setdiff(files[!startsWith(files, "data/")], c("R/llm.R", "tests/test_profiles.R"))
text_of <- function(f) readLines(f, warn = FALSE, skipNul = TRUE)
named <- keep(scanned, function(f) any(grepl("opus|sonnet-5-5|sonnet 5\\.5", text_of(f),
                                             ignore.case = TRUE, useBytes = TRUE)))
if (length(named)) cat("Named in:", paste(named, collapse = ", "), "\n")
ok("7. no file names a model the tool may not use", length(scanned) > 0 && !length(named))
in_app <- unlist(regmatches(text_of("app.R"), gregexpr("claude-[a-z0-9-]+", text_of("app.R"), ignore.case = TRUE)))
ok("7. every Claude id in app.R is one of the two approved", setequal(in_app, c(HAIKU, SONNET)))

cat("All checks passed.\n")
