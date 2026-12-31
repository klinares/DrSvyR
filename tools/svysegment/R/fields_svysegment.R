# fields_svysegment.R: svysegment's fields, the text of its Start here page,
#   and the readers R's checks use. Function definitions and constants only.
#   The fields are the decisions on the cards: the setup (data, the survey
#   details, design, battery, the counts to fit) and the four working cards
#   (segments, items, names, groups), in the interview's five stages (design,
#   survey, count, items, groups; R/interview_svysegment.R). What an applied field
#   does is in R/apply_svysegment.R.

APP_TOOL <- "svysegment"
APP_TAB <- "Segments"

# Start here: at most START_WHAT_MAX_WORDS words, and START_STEPS sentences.
START_WHAT <- paste(
  "It finds a small number of types of respondent, called segments, in a set of related survey",
  "questions, places each respondent in the segment their answers fit best, and compares how",
  "common each segment is across groups such as region, age or education. Every interval comes",
  "from the design the file records. No respondent record and no standard error reaches a model.")
START_STEPS_TEXT <- c(
  "Paste a key above for the chat, or choose Fill in by hand on the Segments tab.",
  "Choose the file on the Segments tab and answer the chat's questions about the survey, the design and the battery.",
  "Press Approve under the summary in the chat at each of the five steps, from the design to the groups, then download the report.")

# The cards on the Segments tab, in order. The last four are the Workspace's.
SEG_CARDS <- c(data = "The survey", context = "Your survey and research question", design = "The sample design",
               battery = "The battery", counts = "The counts to fit",
               segments = "1. How many segments", items = "2. Items", names = "3. Names",
               groups = "4. Compare groups")
# The setup cards: the file's (its box stays on the tab) and those behind the hand route.
SEG_SETUP_CARDS <- c("data", "context", "design", "battery", "counts")

# The survey details, one text field each (SURVEY_FIELDS in core.R), not
#   known allowed: the names and the report use whichever are given.
SEG_NOT_GIVEN <- "Not given"
SEG_NO_QUESTION <- "No research question set"
SEG_CONTEXT <- c("survey", "population", "topic", "notes", "question")

# The Workspace's own names for its four cards (ws_cleared, card_facts()).
WS_CARD_OF <- c(segments = "c1", items = "c2", names = "c3", groups = "c4")

# A value left out of a comparison on purpose, as a recode map writes it.
SEG_EXCLUDED <- "(excluded)"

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

# The quota part of a design the chat sets (reflex every_part_is_stated): the
#   chat may set a design only once the analyst has said something about how
#   respondents were chosen, so that "no quota" is never the chat's default. A
#   crude check: any of these words, in any case, anywhere in what the analyst
#   typed this session, passes, whatever was said. By hand it does not apply.
QUOTA_WORDS <- c("quota", "opt-in", "volunteer", "probability")
QUOTA_REASON <- "The analyst has not said whether respondents were chosen by quota. Ask them."

#   An answer the analyst typed right after a chat question that named one of
#   these words counts too ("Were they chosen by quota?" "No."), so the analyst
#   is never asked again and again (T8).
quota_said <- function(state) {
  rx = paste(QUOTA_WORDS, collapse = "|")
  if (any(grepl(rx, analyst_words(state), ignore.case = TRUE))) return(TRUE)
  log = shiny::isolate(state$chat_log) %||% list()
  log = log[seq_along(log) >= (shiny::isolate(state$chat_from) %||% 1L)]
  who = purrr::map_chr(log, function(m) m$who %||% "")
  asked = purrr::map_lgl(log, function(m) m$who %in% c("chat", "tool") && grepl(rx, m$text %||% "", ignore.case = TRUE))
  any(who == "you" & c(FALSE, utils::head(asked, -1L)))
}
check_design_chat <- function(value, state)
  if (!quota_said(state)) QUOTA_REASON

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

# ---- the four working cards ---------------------------------------------------------

# k_range: the counts the search fits, from and to.
k_range_parts <- function(value) {
  v = as.list(value)
  num = function(x) suppressWarnings(as.numeric(unlist(x))[1])
  from = num(v$from); to = num(v$to)
  list(from = from, to = to, range = if (isTRUE(is.finite(from) && is.finite(to) && from <= to)) seq(from, to))
}

check_k_range <- function(value, state) {
  p = k_range_parts(value)
  if (!is.finite(p$from) || !is.finite(p$to) || p$from != round(p$from) || p$to != round(p$to))
    return("Give the counts as whole numbers: from and to.")
  if (p$from < 2 || p$to > WISE_MAX_K || p$from > p$to)
    return(paste0("The counts run from two up to ", WISE_MAX_K, ", the first no larger than the last."))
}

# k: card 1's Use. A count the current search fitted. In a state with no
#   configuration (the contract test's, before its prepare) only the range is
#   checked; in the app a configuration exists before k can be set.
check_k <- function(value, state) {
  K = suppressWarnings(as.numeric(unlist(value))[1])
  if (!is.finite(K) || K != round(K)) return("Give the count as a whole number.")
  kr = k_range_parts(field_value(state, "k_range"))
  if (!K %in% kr$range) return(paste0("Choose a count the search fitted: from ", kr$from, " to ", kr$to, "."))
  if (is.null(state$cfg)) return(character(0))
  if (is.null(state$search)) return("The search has not run yet: it starts when you press Approve under the summary of the survey.")
  if (!search_current(state))
    return("The battery, the range or the file has changed since the search ran, so its facts no longer describe this analysis. Approve the survey again to run it.")
  if (is.null(state$search$fits[[as.character(K)]])) paste0("The search holds no fit at ", K, " segments. Approve the survey again to run it.")
}

example_k <- function(state) k_range_parts(field_value(state, "k_range"))$from

# For the contract test: what the checks need, from the applied fields. For k,
#   the search too, on the applied range.
prepare_applied <- function(state) apply_fields(state)
prepare_search <- function(state) {
  apply_fields(state)
  if (!search_current(state)) run_search(state)
}

# keep_items: card 2's Keep (every item) and Refit (fewer, once, with a reason).
battery_items_now <- function(state)
  state$cfg$items %||% battery_parts(field_value(state, "battery"))$items

check_keep <- function(value, state) {
  kept = as.character(unlist(value))
  cur = battery_items_now(state)
  drop = setdiff(cur, kept)
  if (!length(drop)) return(character(0))
  if (iteration_count() >= MAX_REFITS) return("The one round of removal has been used: keep every item.")
  if (length(kept) < 3L) return("At least three items must stay.")
  if (is.null(field_value(state, "drop_reason")))
    "Give a one-line reason for removing them first, on card 2; it goes in the log."
}

# names: card 3. One name per segment, keyed 1 to K; each entry the name, or
#   the name and a description.
names_table <- function(value) {
  v = as.list(value)
  k = sort(as.integer(names(v)))
  part = function(i, j) { x = as.character(unlist(v[[as.character(i)]])); trimws(if (length(x) >= j) x[j] else "") }
  tibble::tibble(target = as.character(k), Label = purrr::map_chr(k, part, j = 1L),
                 Description = purrr::map_chr(k, part, j = 2L))
}

check_names <- function(value, state) {
  n = length(state$model$fit$pi)
  if (!n) return("Use a count on card 1 and keep the items on card 2 first.")
  if (!setequal(names(as.list(value)), as.character(seq_len(n))))
    return(paste0("Give one name for each of the ", n, " segments, keyed 1 to ", n, "."))
  lab = names_table(value)$Label
  if (!all(nzchar(lab)) || anyDuplicated(tolower(lab))) "Every segment needs a name, and no two the same."
}

example_names <- function(state) {
  n = length(state$model$fit$pi)
  if (!n) return(NULL)
  rlang::set_names(as.list(paste("Segment", LETTERS[seq_len(n)])), as.character(seq_len(n)))
}

# recode: card 4's map for the variable being added: each value to its group,
#   SEG_EXCLUDED (or nothing) to leave it out. Two optional entries: ".label",
#   the variable's name in the report, and ".ordered", "yes" when the values
#   are in order and only neighbours may merge (always so for a cut).
recode_parts <- function(value, draft) {
  v = as.list(value)
  meta = startsWith(names(v), ".")
  one = function(g) {
    g = unlist(g)
    if (!length(g) || is.na(g[1]) || identical(as.character(g[1]), SEG_EXCLUDED)) NA_character_ else as.character(g[1])
  }
  list(map = rlang::set_names(purrr::map_chr(v[!meta], one), names(v)[!meta]),
       ordered = isTRUE(draft$cut) || seg_flag(v[[".ordered"]]),
       label = trimws(format_value(v[[".label"]])))
}

# DESIGN section 6, rules 1 to 6 (check_map()), on the replicates of the
#   scored design, which the chat never sees.
check_recode <- function(value, state) {
  d = state$domain_draft
  if (is.null(d)) return("Add the variable and your hypothesis on card 4 first.")
  sd = state$score_design
  if (is.null(sd)) return("Accept the names on card 3 first.")
  r = recode_parts(value, d)
  rep_w = weights(sd$rep_des, type = "analysis") * sd$keep
  check_map(r$map, state$raw[[d$variable]], seg_na(state), seg_weights(state), rep_w,
            ordered = r$ordered, keep = sd$keep)
}

example_recode <- function(state) {
  d = state$domain_draft
  if (is.null(d)) return(NULL)
  # Every value its own group: the recode that changes nothing.
  sub = dplyr::filter(d$values, !nonresponse)$value
  rlang::set_names(as.list(sub), sub)
}

# ---- the fields ----------------------------------------------------------------------

no_check <- function(value, state) NULL

# The survey's details are facts the interviewer can read from the file and offer for a yes,
#   not the analyst's opinion, so they are not held to the analyst's own words (verbatim);
#   the analyst still checks them in R's summary before Approve.
survey_field <- function(id, label, ask, ask_plain = NULL)
  list(id = id, card = "context", label = label, ask = ask, ask_plain = ask_plain, type = "text", check = no_check,
       verbatim = FALSE, gated = FALSE, needs = "data", required = TRUE, unknown = SEG_NOT_GIVEN, stage = "design")

# What the file's name says: "ECU_2023_LAPOP_AmericasBarometer_v1.0_w.sav" gives the
#   country Ecuador, the year 2023 and the name "LAPOP AmericasBarometer". A guess for the
#   analyst's yes, never evidence; NULL parts when the name does not show them.
SEG_COUNTRY_CODES <- c(
  ARG = "Argentina", ATG = "Antigua and Barbuda", BHS = "the Bahamas", BLZ = "Belize", BOL = "Bolivia",
  BRA = "Brazil", BRB = "Barbados", CAN = "Canada", CHL = "Chile", COL = "Colombia", CRI = "Costa Rica",
  DMA = "Dominica", DOM = "the Dominican Republic", ECU = "Ecuador", GRD = "Grenada", GTM = "Guatemala",
  GUY = "Guyana", HND = "Honduras", HTI = "Haiti", JAM = "Jamaica", KNA = "Saint Kitts and Nevis",
  LCA = "Saint Lucia", MEX = "Mexico", NIC = "Nicaragua", PAN = "Panama", PER = "Peru", PRY = "Paraguay",
  SLV = "El Salvador", SUR = "Suriname", TTO = "Trinidad and Tobago", URY = "Uruguay", USA = "the United States",
  VCT = "Saint Vincent and the Grenadines", VEN = "Venezuela")
seg_file_guess <- function(state) {
  f = field_value(state, "data")
  if (is.null(f)) return(list())
  tok = strsplit(fs::path_ext_remove(as.character(f)[1]), "[_ .-]+")[[1]]
  year = grep("^(19|20)[0-9]{2}$", tok, value = TRUE)[1]
  code = utils::head(intersect(toupper(tok), names(SEG_COUNTRY_CODES)), 1L)
  rest = tok[!grepl("^(19|20)[0-9]{2}$|^[vV][0-9]*$|^[0-9]+$|^.$", tok) & !toupper(tok) %in% code]
  list(year = if (!is.na(year)) year, country = if (length(code)) unname(SEG_COUNTRY_CODES[code]),
       name = if (length(rest)) paste(rest, collapse = " "))
}
ask_survey <- function(state) {
  g = seg_file_guess(state)
  if (is.null(g$name) && is.null(g$year)) return(NULL)
  paste0("Going by the file name, is this the ", paste(c(g$name, g$year), collapse = " "), " survey",
         if (!is.null(g$country)) paste0(", in ", g$country, ", representing its adults"),
         "? Say yes, or correct whatever is wrong.")
}
ask_population <- function(state) {
  g = seg_file_guess(state)
  if (!is.null(g$country)) paste0("Does the survey represent the adults living in ", g$country, "? Say yes, or say which population it represents.")
}

# The report's classification marking: the office's (APP_CLASSIFICATION) unless the analyst
#   gives another. The screen's banner stays the office's.
seg_classification <- function(state)
  as.character(isolate(field_value(state, "classification")) %||% APP_CLASSIFICATION)[1]
check_classification <- function(value, state) {
  v = trimws(paste(unlist(value), collapse = " "))
  if (grepl("[\r\n]", v) || nchar(v) > 80L) "Give the marking on one line, at most eighty characters."
}

# The comparison's questions, built from the variable being compared (state$domain_draft).
seg_domain_label <- function(state) {
  d = state$domain_draft
  v = field_value(state, "domain")
  lab = d$label %||% dplyr::filter(state$codebook %||% seg_codebook(state), variable == !!(v %||% ""))$label[1]
  if (!is.null(v)) paste0(v, if (!is.na(lab %||% NA) && nzchar(lab)) paste0(" (", lab, ")"))
}
ask_hypothesis <- function(state) {
  lab = seg_domain_label(state)
  if (!is.null(lab)) paste0("Before you see any result: when the segments are compared by ", lab,
                            ", which segments do you expect to be more common in which groups? In your own words.")
}
ask_recode <- function(state) {
  d = state$domain_draft
  if (is.null(d)) {
    lab = seg_domain_label(state)
    return(if (!is.null(lab)) paste0("Shall we keep the categories of ", lab, " as coded, each its own group? Say yes, or say which to merge or leave out."))
  }
  vals = dplyr::filter(d$values, !nonresponse)$value
  if (length(vals) > 8L)
    return(paste0(d$variable, " has ", length(vals), " values, too many to compare one by one. Shall I propose a few groups of them? Say yes, or say how to group them."))
  paste0("Shall we keep the categories of ", d$variable, " as coded, each its own group: ", paste(vals, collapse = ", "),
         "? Say yes, or say which to merge or leave out.")
}

APP_FIELDS <- list(
  list(id = "data", card = "data", label = "Survey file",
       ask = "Which survey file should we work with? Choose it in the survey box on the Segments tab: upload a .sav, .zsav or .dta file there, or use the demonstration survey.",
       type = "choice", choices = function(state) names(seg_files(state)),
       check = function(value, state) {
         r = seg_raw_of(state, value)
         if (inherits(r, "error")) paste("The file could not be read:", conditionMessage(r))
       },
       gated = FALSE, needs = character(0), required = TRUE, own_box = TRUE, stage = "design"),
  survey_field("survey", "Survey and year", ask_survey, "Which survey is this, and from what year?"),
  survey_field("population", "Country and population", ask_population, "Which country, and which population does the survey represent?"),
  survey_field("topic", "What this battery asks about", "In a few words, what do the questions you want to segment ask about, for example trust in institutions?"),
  list(id = "notes", card = "context", label = "Anything else the names should reflect", ask = "Is there anything else the segment names should reflect, such as who reads the results?",
       type = "text", check = no_check, gated = FALSE, needs = "data", required = FALSE, unknown = SEG_NOT_GIVEN,
       stage = "design"),
  # Asked, in the analyst's own words, before any result (the user's review of T8): it is what
  #   the comparison's variable is chosen from. "None yet" is an answer.
  list(id = "question", card = "context", label = "Research question",
       ask = "In one sentence, what should this analysis answer? Write it before you see any result; say none yet if you have no question.",
       type = "text", check = no_check, gated = FALSE, needs = "data", required = TRUE, unknown = SEG_NO_QUESTION,
       stage = "design"),
  list(id = "design", card = "design", label = "Sample design",
       ask = "Was this a probability sample, with no quotas or volunteers, and does whoever produced the data document its design?",
       type = "map", check = check_design, chat_check = check_design_chat, gated = TRUE, needs = "data", required = TRUE,
       holds = FALSE, example = example_design, stage = "design"),
  list(id = "battery", card = "battery", label = "Battery",
       ask = "Shall I propose the battery: the questions whose labels fit the topic, with the answer codes labelled don't know or refused left out?",
       type = "map", check = check_battery, gated = TRUE, needs = "data", required = TRUE, holds = FALSE, example = example_battery,
       stage = "survey"),
  # Needs only the file (T8): it is part of the survey's summary, which the design and the
  #   battery wait in, so it cannot wait for them to be applied.
  list(id = "k_range", card = "counts", label = "Counts to fit",
       ask = "Shall the search fit from two to six segments? Say another range if you want one; the search starts when you press Approve under the summary.",
       type = "map", check = check_k_range, gated = FALSE, needs = "data", required = TRUE,
       example = function(state) list(from = "2", to = "3"), stage = "survey"),
  list(id = "k", card = "segments", label = "Count to use",
       ask = "Shall I recommend the number of segments to use, from what the search found?",
       type = "number", check = check_k, gated = TRUE, needs = "k_range", required = TRUE, holds = FALSE,
       example = example_k, prepare = prepare_search, stage = "count"),
  list(id = "drop_reason", card = "items", label = "Why remove them",
       ask = "If you remove items, why? One line, in your words; it goes in the log.",
       type = "text", check = no_check, gated = FALSE, needs = "k", required = FALSE, stage = "items"),
  list(id = "keep_items", card = "items", label = "Items",
       ask = "Shall we keep every item? Removing some refits the model once, and I can first say which item separates the segments least.",
       type = "columns", choices = battery_items_now, check = check_keep, gated = TRUE, needs = "k",
       required = TRUE, holds = FALSE, example = battery_items_now, prepare = prepare_applied, stage = "items"),
  list(id = "names", card = "names", label = "Segment names",
       ask = "Shall I draft a name for segment one from its profile? Each draft goes in that segment's box on card 3, Names, where you edit the names and press Accept the names.",
       type = "map", check = check_names, gated = FALSE, needs = "keep_items", required = TRUE,
       own_box = TRUE, example = example_names, prepare = prepare_applied, stage = "groups"),
  # The report's marking, asked before the report is unlocked (the user's review of T8).
  list(id = "classification", card = "context", label = "Report classification",
       ask = function(state) paste0("Before the report is made: it will be marked ", APP_CLASSIFICATION,
                                    ", this office's setting. Is that the right classification for this report? Say yes, or give the marking it should carry."),
       type = "text", verbatim = FALSE, check = check_classification, gated = FALSE, needs = "data", required = TRUE,
       example = function(state) APP_CLASSIFICATION, stage = "groups"),
  list(id = "domain", card = "groups", label = "Variable to compare by",
       ask = "Shall I suggest a variable to compare the segments by, from your research question?",
       type = "column", choices = function(state)
         setdiff((state$codebook %||% seg_codebook(state))$variable, c(names(state$scored), names(state$domains))),
       check = no_check, gated = FALSE, needs = "names", required = FALSE, prepare = prepare_applied,
       example = function(state) {
         ch = field_choices(field_by_id(APP_FIELDS, "domain"), state)
         if ("estratosec" %in% ch) "estratosec" else ch[1]
       }, stage = "groups"),
  list(id = "hypothesis", card = "groups", label = "Hypothesis",
       ask = ask_hypothesis, ask_plain = "Before you see the comparison: what do you expect to find, in your own words?",
       type = "text", check = no_check, gated = FALSE, needs = "domain", required = TRUE,
       applies = function(state) !is.null(field_value(state, "domain")), stage = "groups"),
  list(id = "recode", card = "groups", label = "Recode",
       ask = ask_recode, ask_plain = "Shall we keep the categories of this variable as coded, each its own group? Say yes, or say which to merge or leave out.",
       # Required once a variable to compare by is given (T8): the comparison is computed
       #   from the recode, so the groups' Approve must not come before it.
       type = "map", check = check_recode, gated = TRUE, needs = c("domain", "hypothesis"), required = TRUE,
       applies = function(state) !is.null(field_value(state, "domain")),
       example = example_recode, prepare = prepare_applied, stage = "groups"))

# ---- what the chat is told ----------------------------------------------------------

# The facts for the open card: names, labels and counts R computed, never a
#   respondent row or a standard error. The open card is the one last clicked
#   or pointed to; on the four working cards, card_facts() and the decisions so
#   far (ui_workspace.R), as the Workspace chat had them.
#   Once the search has a configuration, a setup card left open (the last one pointed to)
#   gives way to the card the interview is on (the user's review of T8: the items step read
#   the setup's facts and could not say which item separates the segments least).
tool_facts <- function(state) {
  card = state$open_card %||% ""
  nx = field_next(APP_FIELDS, state)
  if (is.null(state$cfg) || (card %in% SEG_SETUP_CARDS && (is.null(state$search) || isTRUE(nx$card %in% SEG_SETUP_CARDS))))
    return(setup_facts(state))
  ws = unname(WS_CARD_OF[card])
  if (is.na(ws %||% NA)) ws = unname(WS_CARD_OF[nx$card %||% "groups"])
  if (is.na(ws %||% NA)) ws = "c4"
  paste(c(paste0("OPEN CARD: ", names(WS_CARD_OF)[WS_CARD_OF == ws], " (", WS_CARDS[[ws]], ")"),
          card_facts(state, ws, state$open_domain), compare_by_facts(state), "DECISIONS SO FAR", chat_decisions(state),
          SEG_INTERVIEW_PLAN), collapse = "\n")
}

# The variables the segments can be compared by, with their labels, while the next one is
#   being chosen: the chat matches "age" or "region" to a column by its label, not its name.
compare_by_facts <- function(state) {
  f = field_by_id(APP_FIELDS, "domain")
  if (is.null(state$scored) || !is.null(field_value(state, "domain"))) return(NULL)
  ch = field_choices(f, state)
  cb = dplyr::filter(state$codebook %||% seg_codebook(state), variable %in% ch)
  c("VARIABLES THE SEGMENTS CAN BE COMPARED BY (variable: label)",
    paste0("  ", cb$variable, ": ", dplyr::coalesce(cb$label, "")))
}

setup_facts <- function(state) {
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
    design_guess_line(nom),
    if (!is.null(d) && !inherits(d, "error")) c("CHECKS ON THE PROPOSED DESIGN",
      paste0("  ", d$checks$check, ": ", d$checks$value, " [", d$checks$status, "] ", dplyr::coalesce(d$checks$note, ""))),
    "QUESTIONS THAT CAN BE IN A BATTERY (variable: label)",
    paste0("  ", cand$variable, ": ", cand$label),
    if (NROW(na)) c("ANSWER CODES LABELLED AS NONRESPONSE (code: label, items carrying it)",
                    paste0("  ", na$code, ": ", na$response, ", ", na$n_items, " items")),
    "  A battery map is {\"items\": [...], \"na_codes\": [...], \"complete\": \"yes\" or \"no\"}.",
    SEG_INTERVIEW_PLAN)
}

# R's best guess at a documented design, one column per role, from names and labels only:
#   a column named or labelled as primary (estratopri, "Unidad de muestreo primaria") first,
#   else the first match. The chat offers it for the analyst's yes; it is not evidence.
design_guess_line <- function(nom) {
  if (!NROW(nom)) return(NULL)
  pick = nom |>
    dplyr::filter(role %in% DESIGN_ROLES$documented) |>
    dplyr::mutate(primary = grepl("prim|pri$", paste(variable, dplyr::coalesce(label, "")), ignore.case = TRUE)) |>
    dplyr::arrange(role, dplyr::desc(primary)) |>
    dplyr::distinct(role, .keep_all = TRUE)
  paste0("THE TOOL'S BEST GUESS AT A DOCUMENTED DESIGN (names and labels only; offer it whole for the analyst's yes): ",
         paste0(pick$role, " = ", pick$variable, collapse = ", "), ".")
}

# How svysegment's interviewer leads (the user's T8 review: the analyst must not have to drive).
#   Facts the chat reads beside the file's; the reflex files are Kevin's and are not changed.
SEG_INTERVIEW_PLAN <- paste(sep = "\n",
  "HOW TO LEAD THIS INTERVIEW",
  "  Survey details: read what you can from the file's name and labels and offer it as a yes-or-no question, for example the survey, producer, year and country the file name shows. When the analyst says yes, set those fields from the question's words (survey and year, and with also the country and population); when one message gives several details, set them all at once with also. Never ask again for a detail already given.",
  "  Research question: ask it once, before any result, and record the analyst's words; if it is vague, probe once (compared with what, among whom). None yet is an answer.",
  "  Ask questions a plain yes or no can answer, with your best guess inside the question; never an either-or question.",
  "  Design: in one question, offer the tool's best guess above as a documented probability sample with no quotas, naming each column, and say these are matched by name only and should match the producer's documentation. If the analyst says yes, set the design map at once (kind documented, quota no, and those columns); do not ask again for each column or for the quota. If the analyst says no or names other columns, ask only what differs.",
  "  Battery: from the topic, offer the questions whose labels fit it and the answer codes labelled as nonresponse, fitted on respondents who answered every item (complete = yes), and ask whether to use that list. If the analyst says yes, set the battery map at once. complete is about which respondents are fitted, never about whether the list is the whole battery. Do not ask the analyst to name the questions first.",
  "  Counts: propose fitting from two to six segments unless the analyst wants another range.",
  "  Count to use: from the search's facts, name the count you would weigh most seriously and why (rank on BIC, the smallest segment, convergence), and the one alternative to rule out; ask whether to use it. If the analyst says yes, set it.",
  "  Items: say which item the facts show separating the segments least, and propose keeping every item unless one is flagged; ask whether to keep them all. If yes, set the items to the full list.",
  "  Names: without being asked, draft a name for segment one from its profile; after each accepted draft, draft the next. Tell the analyst the drafts go into the boxes on card 3, Names, where they edit them and press Accept the names.",
  "  Classification: before the report, the tool asks whether the report keeps this office's marking. A yes sets that marking; another marking is set as the analyst gives it.",
  "  Comparison: offer one variable to compare the segments by that fits the research question or the topic, found by its label in the list of variables the segments can be compared by, and ask whether to use it. When the analyst names a concept (age, region), match it to a variable by its label and offer that one. One variable at a time; offer the others after.",
  "  Hypothesis: ask, before any result, which segments the analyst expects to be more common in which groups. If the answer does not say which segments or which groups (for example higher trust), probe once, neutrally: which groups, and which segments? Then record their words.",
  "  Recode: the tool asks whether to keep the categories as coded; a yes sets the map that keeps every category as its own group. For a variable with many values, such as age in years, do not ask how to group it: propose groups yourself (for age, about four bands that keep the ages the hypothesis is about together) and ask whether to use them.",
  "  Each stage has an Approve under the summary, and the tool's own note says so; do not repeat it.")
