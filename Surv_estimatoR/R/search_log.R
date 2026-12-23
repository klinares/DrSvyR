# search_log.R: the retrieval log, one JSON line per search in <dir>/<session>.jsonl.
# Ids, ranks and scores only: the line is built from the fields named below, so passage text handed
#   over in `row` is not written.
# Function definitions and constants only. Needs purrr attached; jsonlite installed.

LOG_SESSION_PATTERN <- "^[A-Za-z0-9][A-Za-z0-9._-]*$"   # the session is a file name

# row: a list with session, tool, role, question, facts (named), themes, queries, mode, use,
#   passages (data frame: id, rank, score), section_ids, support, store_version, seconds, note;
#   time is added. `clean` takes one string and returns one: the caller's way of clearing data from
#   text. It is applied to the question, each query and the note before anything is written.
#   dir = NULL writes nothing. Returns the file, invisibly.
log_search <- function(dir, row, clean = identity) {
  if (is.null(dir)) return(invisible(NULL))
  session = row$session %||% ""
  if (!grepl(LOG_SESSION_PATTERN, session)) stop("The log session must be letters, digits, dot, hyphen or underscore.", call. = FALSE)
  cleaned = function(x) map_chr(as.character(x), clean)
  p = row$passages
  line = list(
    time = format(Sys.time(), "%Y-%m-%dT%H:%M:%OS3Z", tz = "UTC"),
    session = session, tool = row$tool %||% "", role = row$role %||% "",
    question = cleaned(row$question %||% ""),
    facts = set_names(as.list(row$facts), names(row$facts) %||% character()),
    themes = as.list(as.character(row$themes)),
    queries = as.list(cleaned(row$queries)),
    mode = row$mode, use = as.list(as.character(row$use)),
    passages = if (length(p$id)) pmap(list(id = p$id, rank = p$rank, score = p$score), list) else list(),
    section_ids = as.list(as.character(row$section_ids)),
    support = row$support, store_version = row$store_version, seconds = row$seconds,
    note = cleaned(row$note %||% ""))
  json = jsonlite::toJSON(line, auto_unbox = TRUE, digits = NA, null = "null", na = "null")
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  file = file.path(dir, paste0(session, ".jsonl"))
  con = file(file, open = "ab")
  on.exit(close(con))
  writeBin(charToRaw(paste0(enc2utf8(as.character(json)), "\n")), con)
  invisible(file)
}
