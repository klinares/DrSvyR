# The acceptance test for the memory store: the app starts and answers with neither DBI nor duckdb installed.
#   Run from SurvAI_Expert/:  Rscript --no-init-file tests/no_duckdb.R
#   No model or embedding call is possible and no key is used: every model reply is recorded, the embedding is a saved
#   vector, and a call that is not recorded raises an error. Not deployed (the deploy file list leaves tests/ out).
# The parent builds a temporary library of what the app needs (its packages and everything they depend on, copied from
#   the installed libraries) WITHOUT DBI and duckdb, and a temporary copy of the app folder with no DuckDB file in it.
#   It then starts a fresh R process whose .libPaths() is that library and R's own, once per profile (the full store
#   under the test profile, the public store under the public profile). Each process:
#   - shows that DBI and duckdb cannot be loaded, loads the app with shiny::shinyAppDir(".") and times it
#   - runs the app with runApp on a free local port and gets HTTP 200 and the app's title
#   - runs the server function with shiny::testServer, so that the Ask and Methodology modules start
#   - asks one question through ask(), hybrid mode, with the plan, rerank and answer recorded
#   - asks one question in agent mode (RETRIEVAL_MODE "agent"), with the manager's replies recorded: a passages search,
#     a formulas search, then answer
#   - confirms that neither DBI nor duckdb is among loadedNamespaces().
# The parent deletes only the temporary folder it made. It prints ok / FAIL lines and exits 1 on a failure.
# A key variable is a dummy string inside the child process only; the parent's key-like variables are hidden from it.

APP_TITLE <- "SurvAI Expert"
QUESTION <- "What is the variance of the ratio estimator under simple random sampling?"

fails <- new.env()
fails$n <- 0L
check <- function(what, cond) {
  res = tryCatch(isTRUE(cond), error = function(e) { cat("     error: ", conditionMessage(e), "\n", sep = ""); FALSE })
  if (!res) fails$n = fails$n + 1L
  cat(if (res) "ok   " else "FAIL ", what, "\n", sep = "")
  invisible(res)
}

# ---- the parent: the library, the app folder, one child per profile -----------------------------------------------------

# The packages the app needs: APP_PACKAGES of app.R, those it attaches, and every pkg:: its code names.
app_packages <- function() {
  files = c("app.R", list.files("R", "[.]R$", full.names = TRUE))
  code = unlist(purrr::map(files, readLines, warn = FALSE, encoding = "UTF-8"))
  code = code[!stringr::str_detect(code, "^\\s*#")]
  named = unique(unlist(stringr::str_extract_all(code, "\\b[A-Za-z][A-Za-z0-9.]*(?=::)")))
  attached = stats::na.omit(stringr::str_match(code, "^\\s*library\\(([A-Za-z0-9.]+)\\)")[, 2])
  listed = purrr::detect(as.list(parse("app.R", keep.source = FALSE)), function(x)
    is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name("APP_PACKAGES")))
  list(listed = eval(listed[[3]]), packages = sort(unique(c(eval(listed[[3]]), attached, named, "pdftools"))), code = code)
}

# The path of each installed package, NA when it is not installed.
package_dirs <- function(pkgs) purrr::map_chr(pkgs, function(p) {
  f = find.package(p, quiet = TRUE)
  if (length(f)) normalizePath(f[1], winslash = "/") else NA_character_
})

# One child process, its working directory the app folder; its environment holds a dummy key and the temporary library.
run_child <- function(profile, script, vectors, app_dir, lib, work) {
  keyish = grep("KEY|TOKEN|SECRET|PASSWORD", names(Sys.getenv()), ignore.case = TRUE, value = TRUE)
  before = Sys.getenv(keyish, names = TRUE)
  set = c(SURVAI_PROFILE = profile, ANTHROPIC_API_KEY = "dummy-key-not-real", OPENROUTER_API_KEY = "dummy-key-not-real", R_LIBS = lib,
          R_LIBS_USER = file.path(work, "no-user-library"), R_LIBS_SITE = file.path(work, "no-site-library"),
          R_ENVIRON_USER = file.path(work, "no-environ"), R_PROFILE_USER = file.path(work, "no-profile"))
  old = Sys.getenv(names(set), unset = NA, names = TRUE)
  old_wd = setwd(app_dir)
  on.exit({
    setwd(old_wd)
    restore = c(before, old[!names(old) %in% names(before)])
    purrr::walk(names(restore), function(n) if (is.na(restore[[n]])) Sys.unsetenv(n) else do.call(Sys.setenv, as.list(restore[n])))
  })
  Sys.unsetenv(keyish)
  do.call(Sys.setenv, as.list(set))
  rscript = file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
  system2(rscript, c("--no-init-file", "--no-site-file", "--no-environ", shQuote(script), "child", profile, shQuote(vectors)))
}

parent_main <- function(work) {
  stopifnot("Run from inside SurvAI_Expert/" = file.exists("app.R") && dir.exists("www/pipeline"))
  script = normalizePath("tests/no_duckdb.R", winslash = "/")
  vectors = normalizePath("tests/parity_vectors.f32", winslash = "/")
  lib = file.path(work, "lib")
  app_dir = file.path(work, "app")
  dir.create(lib, recursive = TRUE)
  dir.create(app_dir)
  ap = app_packages()
  check("the app's code attaches or calls neither DBI nor duckdb (store_connect() is for the build and tests, never run by the app)",
        !any(stringr::str_detect(ap$code, "\\b(DBI|duckdb)::|library\\((DBI|duckdb)\\)|requireNamespace\\(.(DBI|duckdb)")))
  ip = utils::installed.packages()
  need = intersect(ap$packages, rownames(ip))
  deps = tools::package_dependencies(need, db = ip, which = c("Depends", "Imports", "LinkingTo"), recursive = TRUE)
  every = sort(unique(c(need, unlist(deps))))
  check("every package app.R lists or attaches is installed", all(c(ap$listed, "shiny", "bslib", "dplyr", "purrr", "stringr", "tibble") %in% need))
  stuck = intersect(c("DBI", "duckdb"), every)
  if (length(stuck)) {
    check(paste("an app package depends on", paste(stuck, collapse = " and "), ": stop and report it, the test cannot run"), FALSE)
    return(invisible())
  }
  check("DBI and duckdb are not among the app's packages or what they depend on", TRUE)
  dirs = package_dirs(every)
  home = normalizePath(.Library, winslash = "/")
  outside = stats::na.omit(dirs[dirname(dirs) != home])
  copied = file.copy(outside, lib, recursive = TRUE)
  check(sprintf("the temporary library holds %d packages (%d more are in R's own library) and no DBI or duckdb", length(outside), length(every) - length(outside)),
        all(copied) && !any(c("DBI", "duckdb") %in% list.files(lib)))
  file.copy(c("app.R", "R", "www"), app_dir, recursive = TRUE)
  dir.create(file.path(app_dir, "data", "catalog"), recursive = TRUE)
  file.copy("data/catalog/vocabulary.csv", file.path(app_dir, "data", "catalog"))
  dir.create(file.path(app_dir, "data", "store", "mem"), recursive = TRUE)
  file.copy(c("data/store/mem/full", "data/store/mem/public"), file.path(app_dir, "data", "store", "mem"), recursive = TRUE)
  check("the temporary app folder holds the app and the memory exports, and no DuckDB file",
        file.exists(file.path(app_dir, "app.R")) && dir.exists(file.path(app_dir, "data", "store", "mem", "full")) &&
          dir.exists(file.path(app_dir, "data", "store", "mem", "public")) && !length(list.files(app_dir, "[.]duckdb", recursive = TRUE)))
  purrr::walk(c(full = "test", public = "public"), function(profile) {
    cat("\n== ", profile, " profile, a fresh R process\n", sep = "")
    status = run_child(profile, script, vectors, app_dir, lib, work)
    check(sprintf("the %s process exited 0", profile), identical(status, 0L))
  })
}

# ---- the child: one profile, in a process that has no DBI and no duckdb --------------------------------------------------

args <- commandArgs(trailingOnly = TRUE)
if (!identical(args[1], "child")) {
  work <- tempfile("no_duckdb_")
  dir.create(work)
  tryCatch(parent_main(work), finally = unlink(work, recursive = TRUE))
  cat(if (fails$n) sprintf("\n%d check(s) FAILED\n", fails$n) else "\nAll checks passed.\n")
  quit(status = if (fails$n) 1L else 0L)
}

profile <- args[2]
vectors <- args[3]
libs <- normalizePath(.libPaths(), winslash = "/")
check("the library path holds only the temporary library and R's own base library",
      length(libs) == 2L && grepl("/lib$", libs[1]) && identical(libs[2], normalizePath(.Library, winslash = "/")))
check("DBI and duckdb cannot be loaded here", !requireNamespace("DBI", quietly = TRUE) && !requireNamespace("duckdb", quietly = TRUE))
check("no DuckDB file is reachable from the app folder", !length(list.files(".", "[.]duckdb", recursive = TRUE)) && !any(file.exists(
  c("data/store/survai.duckdb", "data/store/survai_public.duckdb"))))

# Every model and embedding call is recorded or raises an error; no network is used.
RECORDED <- list(
  plan = paste0('{"mode": "lookup", "decision": "", "error_sources": [], "intents": ["formula", "concept"], ',
                '"tags": {"tse": [], "stage": [], "design": [], "topic": []}, "parts": [{"question": "', QUESTION,
                '", "queries": ["variance ratio estimator simple random sampling"], "formula_query": "variance of the ratio estimator", ',
                '"code_query": ""}], "more_than_four": false}'),
  rerank = '{"best": ["P3", "P1", "P2"]}',
  answer = paste0("The ratio estimator's variance is approximated by linearization [S1].\n\n",
                  "It is smaller when the study and auxiliary variables are correlated [S1, S2]."))
# Agent mode: the manager's replies, in order (a passages search, a formulas search, then answer), and an answer that shows a formula.
MANAGER_REPLIES <- c('{"action": "search", "kind": "passages", "query": "variance of the ratio estimator"}',
                     '{"action": "search", "kind": "formulas", "query": "ratio estimator variance"}',
                     '{"action": "answer"}')
AGENT_ANSWER <- paste0("The ratio estimator's variance is approximated by linearization [S1].\n\n{{F:F1}}\n\n",
                       "It is smaller when the study and auxiliary variables are correlated [S1, S2].")
seen <- new.env()
seen$kinds <- character()
seen$managed <- 0L
recorded_model <- function(m, kind, system, user, key, schema = NULL) {
  if (is.null(RECORDED[[kind]]) && !identical(kind, "manager")) stop("unrecorded model call: ", kind, call. = FALSE)
  seen$kinds = c(seen$kinds, kind)
  reply = if (identical(kind, "manager")) {
    seen$managed = seen$managed + 1L
    if (seen$managed > length(MANAGER_REPLIES)) stop("unrecorded model call: a fourth manager turn", call. = FALSE)
    MANAGER_REPLIES[[seen$managed]]
  } else RECORDED[[kind]]
  structure(reply, usage = list(tokens = c(input = 1, output = 1, cached = 0), sec = 0, usd = 0))
}
no_network <- function(what) function(...) stop("no network in this test: ", what, call. = FALSE)

t0 <- Sys.time()
app <- suppressPackageStartupMessages(shiny::shinyAppDir("."))
startup_s <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
check("app.R loads as a Shiny app directory", inherits(app, "shiny.appobj"))
check("the profile, the memory folder and the public setting are the profile's",
      identical(MODEL_PROFILE, profile) && identical(PUBLIC, profile == "public") &&
        identical(MEMORY_DIR, if (profile == "public") "data/store/mem/public" else "data/store/mem/full"))
check("the store was loaded once, at startup, as a memory store; store_con() returns that object", inherits(.store$con, "memory_store") && identical(store_con(), .store$con))
check("neither DBI nor duckdb is loaded after the app has loaded", !any(c("DBI", "duckdb") %in% loadedNamespaces()))
if (profile == "public") check("public: the loaded store holds no private document", length(store_private_docs(store_con())) == 0L)

assign("call_model", recorded_model, envir = globalenv())
purrr::walk(c("embed_batch", "llm_complete", "check_connection"), function(f)
  if (exists(f, envir = globalenv())) assign(f, no_network(f), envir = globalenv()))
# The public profile checks the server's key when a session starts (OpenRouter's /key and /models, no prompt): a recorded reply.
assign("survai_get", function(url, key = NULL) list(status = 200L, body = list(data = purrr::map(
  unique(c(MODEL_PROFILES[[profile]]$worker$id, MODEL_PROFILES[[profile]]$adviser$id)), function(i) list(id = i)))), envir = globalenv())
meta <- store_vectors(store_con())
saved <- readBin(vectors, "numeric", n = meta$dimensions, size = 4L)   # the first gold question's saved embedding
assign("query_embedder", function(profile, key) list(model = meta$model, dimensions = meta$dimensions, run = function(texts)
  list(vectors = matrix(rep(saved, length(texts)), nrow = length(texts), byrow = TRUE), usd = 0)), envir = globalenv())
check("a model call that is not recorded, an embedding request and the chat all raise an error",
      grepl("unrecorded", tryCatch(call_model(list(), "judge", "", "", ""), error = conditionMessage)) &&
        grepl("no network", tryCatch(embed_batch(), error = conditionMessage)) && grepl("no network", tryCatch(llm_complete(), error = conditionMessage)))

# ---- HTTP: runApp on a free local port --------------------------------------------------------------------------------

web <- new.env()
port <- httpuv::randomPort()
pool <- curl::new_pool()
deadline <- Sys.time() + 120
invisible(curl::multi_add(curl::new_handle(url = sprintf("http://127.0.0.1:%d/", port), timeout = 100), pool = pool,
                          done = function(r) { web$status = r$status_code; web$body = rawToChar(r$content); web$done = TRUE },
                          fail = function(msg) { web$error = msg; web$done = TRUE }))
poll <- function() {
  curl::multi_run(timeout = 0, pool = pool)
  if (isTRUE(web$done) || Sys.time() > deadline) shiny::stopApp() else later::later(poll, 0.1)
}
later::later(poll, 0.5)
shiny::runApp(app, host = "127.0.0.1", port = port, launch.browser = FALSE, quiet = TRUE)
check(sprintf("runApp serves the page on port %d: HTTP 200 and the app's title", port),
      identical(web$status, 200L) && grepl(paste0("<title>[^<]*", APP_TITLE), web$body))

# ---- the server function: the Ask and Methodology modules start -------------------------------------------------------

shiny::testServer(app, {
  session$flushReact()
  shown <- function(id) paste(as.character(tryCatch(output[[id]]$html, error = function(e) "")), collapse = "")
  check("the server starts: the Methodology page is drawn from the memory store (its library table has counts)",
        grepl("Code examples", paste(shown("methodology-what"), shown("methodology-addresses"), shown("methodology-tested"), shown("methodology-more"))))
  check("the server starts: the Ask module is up and shows its call count", grepl("model calls used", output[["ask-calls"]], fixed = TRUE))
})

# ---- one question through ask(), hybrid, every call recorded ---------------------------------------------------------------

check("the app's search mode is hybrid with a rerank", identical(RETRIEVAL_MODE, "hybrid") && isTRUE(RERANK))
res <- ask(QUESTION)
check("ask(): plan, rerank and answer were the three recorded calls, and nothing else", identical(seen$kinds, c("plan", "rerank", "answer")) && res$calls == 3L)
check("ask(): the search was hybrid and reranked, on the memory store", identical(res$retrieval$mode, "hybrid") && isTRUE(res$retrieval$reranked))
check("ask(): the reply has an answer and sources", nzchar(res$answer) && sum(res$gathered$sources$kind == "passage") >= 5L && nzchar(res$html))
check("ask(): the citations pass: every one is a source given, and the answer cites", isTRUE(res$checks$cites_valid) && res$checks$cites >= 1L)

# ---- one question in agent mode, every call recorded ---------------------------------------------------------------------------

assign("RETRIEVAL_MODE", "agent", envir = globalenv())
RECORDED$answer <- AGENT_ANSWER
seen$kinds <- character()
ag <- ask(QUESTION)
check("agent mode: plan, a passages search with its rerank, a formulas search, answer: six recorded calls, three of them the manager's, and nothing else",
      identical(seen$kinds, c("plan", "manager", "rerank", "manager", "manager", "answer")) && ag$calls == 6L && identical(ag$retrieval$agent$stop, "answered"))
check("agent mode: the searches were hybrid, on the memory store, a passages search and a formulas search",
      identical(ag$retrieval$mode, "agent") && identical(ag$retrieval$agent$searches$kind, c("passages", "formulas")) &&
        identical(ag$retrieval$agent$searches$mode, c("hybrid", "hybrid")) && isTRUE(ag$retrieval$reranked))
check("agent mode: the citations pass, the answer cites, and the formula token is the library's (a formula was gathered)",
      isTRUE(ag$checks$cites_valid) && ag$checks$cites >= 1L && isTRUE(ag$checks$tokens_valid) && nrow(ag$gathered$formulas) > 0L && nzchar(ag$html))
check("agent mode: neither DBI nor duckdb is loaded", !any(c("DBI", "duckdb") %in% loadedNamespaces()))

# ---- the end ---------------------------------------------------------------------------------------------------------------

check("neither DBI nor duckdb is in loadedNamespaces() at the end", !any(c("DBI", "duckdb") %in% loadedNamespaces()))
mem_k <- tryCatch(utils::read.csv(text = system2("tasklist", c("/FI", shQuote(paste0("PID eq ", Sys.getpid())), "/FO", "CSV", "/NH"), stdout = TRUE),
                                  header = FALSE)[1, 5], error = function(e) "unknown")
cat(sprintf("--   %s: start-up %.1f s, process memory %s, R heap %.0f MB\n", profile, startup_s, mem_k, sum(gc()[, 2])))
quit(status = if (fails$n) 1L else 0L)
