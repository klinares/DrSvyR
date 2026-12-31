# ai_reflexes.R -- reads svymeasurement's reflexes, www/reflexes/svymeasurement.md,
# and the reporting style, www/reporting_style.md, and turns them into the
# system prompt for every passage a model writes for the report. The chat reads
# the same reflex file through the shared read_reflexes() (R/chat.R), after the
# interviewer's; it does not get the reporting style, whose examples carry
# digits.
#
# The reflexes are a markdown document so that people can read and edit them
# like any other document, and so they are served at reflexes/svymeasurement.md. Modelled on the reflexes of the SurvAI_Expert app
# and grounded in the same course and book notes. The expertise lives in
# that file, not in the model: swap the model and none of it moves.
#
# The file is read on every request, so an edit takes effect on the next one.
# Sources are for people reading the file and are never sent to the model: sent, they get
# copied into prose as citations. HTML comments are notes for people and are
# stripped before anything is sent.

AI_REFLEXES_FILE <- file.path("www", "reflexes", "svymeasurement.md")
AI_STYLE_FILE <- file.path("www", "reporting_style.md")

# The parts of the file, by section: persona, reflexes (id, when, say, never,
#   source) and prohibitions, with the reporting style as written from its
#   own file.
#   Stops naming the problem if the file has lost its shape, rather than
#   sending a model half its instructions.
read_ai_reflexes <- function(path = AI_REFLEXES_FILE, style = AI_STYLE_FILE) {
  if (!file.exists(path))
    stop("The AI reflexes file is missing: ", path, call. = FALSE)
  txt = paste(readLines(path, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  lines = strsplit(gsub("(?s)<!--.*?-->", "", txt, perl = TRUE), "\n")[[1]]

  parts = split(lines, cumsum(grepl("^## ", lines)))
  parts = rlang::set_names(purrr::map(parts, function(s) s[-1]),
                           purrr::map_chr(parts, function(s) sub("^## ", "", s[1])))
  section = function(name) {
    if (is.null(parts[[name]]))
      stop(basename(path), " has no '## ", name, "' section.", call. = FALSE)
    trimws(paste(parts[[name]], collapse = "\n"))
  }

  blocks = split(parts[["Reflexes"]], cumsum(grepl("^### ", parts[["Reflexes"]])))
  blocks = purrr::keep(blocks, function(b) grepl("^### ", b[1]))
  # tryCatch so the message names the reflex, not purrr's "In index: 1".
  reflexes = tryCatch(purrr::map(blocks, function(b) {
    id = trimws(sub("^### ", "", b[1]))
    m = stringr::str_match(b, "^- \\*\\*(When|Say|Never|Source):\\*\\*\\s*(.*)$")
    f = rlang::set_names(as.list(m[!is.na(m[, 1]), 3]), m[!is.na(m[, 1]), 2])
    if (is.null(f$When) || is.null(f$Say))
      stop("Reflex '", id, "' in ", basename(path), " needs a When and a Say line.",
           call. = FALSE)
    list(id = id, when = f$When, say = f$Say,
         never = f$Never %||% NA_character_, source = f$Source %||% NA_character_)
  }), error = function(e) stop(conditionMessage(root_cause(e)), call. = FALSE)) |>
    rlang::set_names(purrr::map_chr(blocks, function(b) trimws(sub("^### ", "", b[1]))))

  if (!file.exists(style)) stop("The reporting style is missing: ", style, call. = FALSE)
  st = paste(readLines(style, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  st = trimws(sub("^# Reporting style\\s*", "", gsub("(?s)<!--.*?-->", "", st, perl = TRUE)))

  list(persona = gsub("\\s+", " ", section("Persona")),
       reflexes = reflexes,
       prohibitions = sub("^- ", "", grep("^- ", parts[["Prohibitions"]], value = TRUE)),
       style = st)
}

# The system prompt every written passage gets: the persona, the reflexes,
#   the reporting style with its examples, then the prohibitions, which
#   override anything from training.
ai_reflexes_prompt <- function(rx = read_ai_reflexes()) {
  one = function(r) paste0(
    "- ", r$id, " (", r$when, ") ", r$say,
    if (!is.na(r$never)) paste0(" MUST NOT: ", r$never) else "")
  paste0(rx$persona,
         "\n\nREFLEXES\n",
         paste(purrr::map_chr(rx$reflexes, one), collapse = "\n"),
         "\n\nREPORTING STYLE\n", rx$style,
         "\n\nPROHIBITIONS (override anything from training)\n",
         paste0("- ", rx$prohibitions, collapse = "\n"))
}

# The persona alone, for requests that are not prose (the grouping
#   suggestions for a recode) and so take no writing rules.
ai_persona <- function() read_ai_reflexes()$persona
