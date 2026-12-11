# fields_svysegment.R: svysegment's fields, the text of its Start here page,
#   and the readers R's checks use. Function definitions and constants only.
#   The fields are the decisions on the three setup cards (data, design,
#   battery). The four working cards (segments, items, names, groups) become
#   fields in Part B; until then they keep their own controls.

APP_TOOL <- "svysegment"
APP_TAB <- "Segments"

# Start here: at most START_WHAT_MAX_WORDS words, and START_STEPS sentences.
START_WHAT <- paste(
  "It finds a small number of types of respondent, called segments, in a set of related survey",
  "questions, places each respondent in the segment their answers fit best, and compares how",
  "common each segment is across groups such as region, age or education. Every interval comes",
  "from the design the file records. No respondent record and no standard error reaches a model.")
START_STEPS_TEXT <- c(
  "Paste a key above for the chat, or fill every setup field by hand on the Segments tab.",
  "Choose the file, say how the sample was drawn and pick the battery, then confirm each card.",
  "Work through the four cards from the number of segments to the groups, and download the report.")

# The cards on the Segments tab, in order. The last four are the Workspace's.
SEG_CARDS <- c(data = "The survey", design = "The sample design", battery = "The battery",
               segments = "1. How many segments", items = "2. Items", names = "3. Names",
               groups = "4. Compare groups")

# The survey details, one text field each (SURVEY_FIELDS in core.R), not
#   known allowed: the names and the report use whichever are given.
SEG_NOT_GIVEN <- "Not given"
SEG_NO_QUESTION <- "No research question set"

# ---- reading what the checks need ----------------------------------------------------

# A per-session store for what is slow to make and does not change: files
#   read, design frames and item frames built. state$cache is an environment,
#   so writing to it does not invalidate anything. An error is kept, so a file
#   that does not read is not read again.
seg_cache <- function(state, key, make) {
  env = isolate(state$cache)
  if (!exists(key, envir = env, inherits = FALSE))
    assign(key, tryCatch(make(), error = function(e) e), envir = env)
  get(key, envir = env)
}

# The files the analyst can choose: those uploaded this session, then the
#   demonstration survey in data/. Name -> path.
seg_files <- function(state) {
  demo = demo_survey_path()
  c(state$files %||% list(), if (!is.null(demo)) rlang::set_names(list(demo), fs::path_file(demo)))
}

seg_path <- function(state, name) seg_files(state)[[as.character(name)[1]]]

seg_raw_of <- function(state, name) {
  path = seg_path(state, name)
  if (is.null(path)) return(simpleError(paste0("There is no file '", name, "'.")))
  seg_cache(state, paste0("raw:", path), function() read_survey(path))
}

# The applied file's data and codebook, or NULL.
seg_raw <- function(state) {
  v = field_value(state, "data")
  if (is.null(v)) return(NULL)
  r = seg_raw_of(state, v)
  if (inherits(r, "error")) NULL else r
}

seg_codebook <- function(state) {
  raw = seg_raw(state)
  if (is.null(raw)) return(NULL)
  seg_cache(state, paste0("cb:", seg_path(state, field_value(state, "data"))), function() build_codebook(raw))
}

# A yes or no that may arrive as TRUE, "yes" or "true".
seg_flag <- function(x, default = FALSE) {
  x = unlist(x)
  if (!length(x) || is.na(x[1])) return(default)
  isTRUE(as.logical(x[1])) || tolower(as.character(x[1])) %in% c("yes", "true", "y")
}

# ---- the design --------------------------------------------------------------------

# The design field's value is a map: kind, quota, and a column for each role
#   that kind names. This is it as the Design screen used it: the map a named
#   character vector in DESIGN_ROLES order.
design_parts <- function(value) {
  v = as.list(value)
  kind = as.character(unlist(v$kind) %||% "")[1]
  roles = DESIGN_ROLES[[kind]] %||% character(0)
  list(kind = kind, quota = seg_flag(v$quota),
       map = rlang::set_names(purrr::map_chr(roles, function(r) as.character(unlist(v[[r]]) %||% NA_character_)[1]), roles))
}

# The design frame and its checks for a value, built once.
seg_design <- function(state, value) {
  p = design_parts(value)
  seg_cache(state, paste0("design:", digest::digest(list(seg_path(state, field_value(state, "data")), p$kind, p$map))),
            function() {
              dd = build_design_frame(seg_raw(state), p$map, p$kind)
              list(dd = dd, checks = design_checks(dd, p$kind))
            })
}

check_design <- function(value, state) {
  p = design_parts(value)
  if (!p$kind %in% names(DESIGN_KINDS))
    return(paste0("How the sample was drawn must be one of: ", paste(names(DESIGN_KINDS), collapse = ", "), "."))
  miss = names(p$map)[is.na(p$map) | !nzchar(p$map)]
  if (length(miss)) return(paste0("Choose a column for: ", paste(DESIGN_ROLE_LABELS[miss], collapse = ", "), "."))
  absent = setdiff(p$map, seg_codebook(state)$variable)
  if (length(absent)) return(paste0("Not a column in the file: ", paste(absent, collapse = ", "), "."))
  d = seg_design(state, value)
  if (inherits(d, "error")) return(paste("The design could not be built:", conditionMessage(d)))
  stops = dplyr::filter(d$checks, status == "stop")
  if (nrow(stops)) paste0("STOP: ", stops$check, ": ", dplyr::coalesce(stops$note, ""))
}

# A value that passes, for the contract test: on the demonstration survey its
#   documented design, elsewhere the first nominated column for each role.
example_design <- function(state) {
  cb = seg_codebook(state)
  if (is.null(cb)) return(NULL)
  demo = c(id = "idnum", strata = "estratopri", psu = "upm", weight = "wt")
  if (all(demo %in% cb$variable)) return(c(list(kind = "documented", quota = "no"), as.list(demo)))
  nom = dplyr::filter(nominate_design(cb), !is.na(variable))
  first = function(role) dplyr::filter(nom, role == !!role)$variable[1] %||% NA_character_
  c(list(kind = "documented", quota = "no"),
    rlang::set_names(purrr::map(DESIGN_ROLES$documented, first), DESIGN_ROLES$documented))
}

# ---- the battery --------------------------------------------------------------------

# The battery field's value is a map: the items, the nonresponse codes to
#   blank, and whether to fit on item-complete cases only (yes by default, as
#   the Items screen had it).
battery_parts <- function(value) {
  v = as.list(value)
  list(items = as.character(unlist(v$items)), na_codes = as.numeric(unlist(v$na_codes)),
       complete = seg_flag(v$complete, default = TRUE))
}

seg_battery <- function(state, value) {
  p = battery_parts(value)
  seg_cache(state, paste0("battery:", digest::digest(list(seg_path(state, field_value(state, "data")), p))),
            function() {
              fr = build_item_frame(seg_raw(state), rlang::set_names(p$items, p$items),
                                    na_codes = p$na_codes, complete_cases = p$complete)
              list(frame = fr, summary = item_summary(fr))
            })
}

check_battery <- function(value, state) {
  p = battery_parts(value)
  if (length(p$items) < 3L) return("Choose at least three items.")
  cand = candidate_items(seg_codebook(state))$variable
  if (length(setdiff(p$items, cand)))
    return(paste0("Not an item that can be in a battery: ", paste(setdiff(p$items, cand), collapse = ", "), "."))
  if (anyNA(p$na_codes)) return("A nonresponse code is not a number.")
  b = seg_battery(state, value)
  if (inherits(b, "error")) paste("The battery could not be summarised:", conditionMessage(b))
}

example_battery <- function(state) {
  cb = seg_codebook(state)
  if (is.null(cb)) return(NULL)
  demo = c("pol1", "anestg", "soct2", "idio2", "sd2new2", "sd5new2")
  items = if (all(demo %in% cb$variable)) demo else utils::head(candidate_items(cb)$variable, 5L)
  list(items = items, na_codes = detect_na_codes(seg_raw(state), items)$code, complete = "yes")
}

# ---- the fields ----------------------------------------------------------------------

no_check <- function(value, state) NULL

survey_field <- function(id, label, ask)
  list(id = id, card = "data", label = label, ask = ask, type = "text", check = no_check,
       gated = FALSE, needs = "data", required = TRUE, unknown = SEG_NOT_GIVEN)

APP_FIELDS <- list(
  list(id = "data", card = "data", label = "Survey file",
       ask = "Which survey file should we work with? You can upload a .sav, .zsav or .dta file, or use the demonstration survey.",
       type = "choice", choices = function(state) names(seg_files(state)),
       check = function(value, state) {
         r = seg_raw_of(state, value)
         if (inherits(r, "error")) paste("The file could not be read:", conditionMessage(r))
       },
       gated = FALSE, needs = character(0), required = TRUE),
  survey_field("survey", "Survey and year", "Which survey is this, and from what year?"),
  survey_field("population", "Country and population", "Which country, and which population does the survey represent?"),
  survey_field("topic", "What this battery asks about", "In a few words, what do the questions in the battery ask about?"),
  list(id = "notes", card = "data", label = "Anything else the names should reflect", ask = "Is there anything else the segment names should reflect, such as who reads the results?",
       type = "text", check = no_check, gated = FALSE, needs = "data", required = FALSE, unknown = SEG_NOT_GIVEN),
  list(id = "question", card = "data", label = "Research question",
       ask = "What do you want this analysis to answer? Write it before you see any result.",
       type = "text", check = no_check, gated = FALSE, needs = "data", required = FALSE, unknown = SEG_NO_QUESTION),
  list(id = "design", card = "design", label = "Sample design",
       ask = "How was the sample drawn, and is that documented by whoever produced the data?",
       type = "map", check = check_design, gated = TRUE, needs = "data", required = TRUE, example = example_design),
  list(id = "battery", card = "battery", label = "Battery",
       ask = "Which questions make up the battery, and which answer codes mean don't know or refused?",
       type = "map", check = check_battery, gated = TRUE, needs = "data", required = TRUE, example = example_battery))

# ---- what the chat is told ----------------------------------------------------------

# The facts for the setup cards: names, labels and counts R computed; never a
#   respondent row.
tool_facts <- function(state) {
  lines = function(...) paste(c(...), collapse = "\n")
  cb = seg_codebook(state)
  if (is.null(cb)) return(lines("FILES AVAILABLE", paste0("  ", names(seg_files(state)))))
  raw = seg_raw(state)
  nom = dplyr::filter(nominate_design(cb), !is.na(variable))
  cand = candidate_items(cb)
  na = tryCatch(detect_na_codes(raw, cand$variable), error = function(e) NULL)
  design = field_slot(state, "design")
  d = if (!is.null(design$value) && !length(check_design(design$value, state))) seg_design(state, design$value)
  lines(
    paste0("FILE: ", field_value(state, "data"), ", ", nrow(raw), " respondents, ", ncol(raw), " variables."),
    "HOW THE SAMPLE MAY HAVE BEEN DRAWN (the design map's kind, and the columns it names)",
    paste0("  ", names(DESIGN_KINDS), ": ", DESIGN_KINDS, "; columns: ",
           purrr::map_chr(DESIGN_ROLES, paste, collapse = ", ")),
    "  A design map is {\"kind\": ..., \"quota\": \"yes\" or \"no\", and one column for each role of that kind}.",
    "COLUMNS WHOSE NAME OR LABEL MATCHES A DESIGN ROLE (candidates only, not evidence of the design)",
    paste0("  ", nom$role, ": ", nom$variable, " (", dplyr::coalesce(nom$label, ""), ")"),
    if (!is.null(d) && !inherits(d, "error")) c("R'S CHECKS ON THE PROPOSED DESIGN",
      paste0("  ", d$checks$check, ": ", d$checks$value, " [", d$checks$status, "] ", dplyr::coalesce(d$checks$note, ""))),
    "QUESTIONS THAT CAN BE IN A BATTERY (variable: label)",
    paste0("  ", cand$variable, ": ", cand$label),
    if (NROW(na)) c("ANSWER CODES LABELLED AS NONRESPONSE (code: label, items carrying it)",
                    paste0("  ", na$code, ": ", na$response, ", ", na$n_items, " items")),
    "  A battery map is {\"items\": [...], \"na_codes\": [...], \"complete\": \"yes\" or \"no\"}.")
}
