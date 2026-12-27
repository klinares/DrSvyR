# fields_svymeasurement.R: svymeasurement's fields, the text of its Start here page,
#   and the readers R's checks use. Function definitions and constants only.
#   The fields are the decisions on the cards: the setup (data, the survey
#   details, design, battery, the factor counts to explore) and the four working
#   cards (structure, model, names, groups), in the interview's five stages
#   (design, survey, model, items, groups; R/interview_svymeasurement.R). What an applied field
#   does is in R/apply_svymeasurement.R.

APP_TOOL <- "svymeasurement"
APP_TAB <- "Measurement"

# Start here: at most START_WHAT_MAX_WORDS words, and START_STEPS sentences.
START_WHAT <- paste(
  "It checks how well a set of related survey questions measures the one or more things behind them,",
  "such as trust or satisfaction, places each respondent on them, and compares groups such as region,",
  "age or education. Every interval comes from the design the file records. No respondent record and",
  "no standard error reaches a model.")
START_STEPS_TEXT <- c(
  "Paste a key above for the chat, or choose Fill in by hand on the Measurement tab.",
  "Choose the file on the Measurement tab and answer the chat's questions about the survey, the design and the battery.",
  "Press Approve under the summary in the chat at each of the five steps, from the design to the groups, then download the report.")

# The cards on the Measurement tab, in order. The last four are the working cards.
MEAS_CARDS <- c(data = "The survey", context = "Your survey and research question", design = "The sample design",
                battery = "The battery", counts = "The factor counts to explore",
                structure = "1. Structure", model = "2. Model", names = "3. Names",
                groups = "4. Compare groups")
# The setup cards: the file's (its box stays on the tab) and those behind the hand route.
MEAS_SETUP_CARDS <- c("data", "context", "design", "battery", "counts")

# The survey details, one text field each (SURVEY_FIELDS in core.R), not
#   known allowed: the names and the report use whichever are given.
MEAS_NOT_GIVEN <- "Not given"
MEAS_NO_QUESTION <- "No research question set"
MEAS_CONTEXT <- c("survey", "population", "topic", "notes", "question")

# The working cards' keys (ws_cleared, meas_card_facts()).
WS_CARD_OF <- c(structure = "c1", model = "c2", names = "c3", groups = "c4")

# A value left out of a comparison on purpose, as a recode map writes it.
MEAS_EXCLUDED <- "(excluded)"

# ---- reading what the checks need ----------------------------------------------------

# A per-session store for what is slow to make and does not change: files
#   read, design frames and item frames built. state$cache is an environment,
#   so writing to it does not invalidate anything. An error is kept, so a file
#   that does not read is not read again.
meas_cache <- function(state, key, make) {
  env = isolate(state$cache)
  if (!exists(key, envir = env, inherits = FALSE))
    assign(key, tryCatch(make(), error = function(e) e), envir = env)
  get(key, envir = env)
}

# The files the analyst can choose: those uploaded this session, then the
#   demonstration survey in data/. Name -> path.
meas_files <- function(state) {
  demo = demo_survey_path()
  c(state$files %||% list(), if (!is.null(demo)) rlang::set_names(list(demo), fs::path_file(demo)))
}

meas_path <- function(state, name) meas_files(state)[[as.character(name)[1]]]

meas_raw_of <- function(state, name) {
  path = meas_path(state, name)
  if (is.null(path)) return(simpleError(paste0("There is no file '", name, "'.")))
  meas_cache(state, paste0("raw:", path), function() read_survey(path))
}

# The applied file's data and codebook, or NULL.
meas_raw <- function(state) {
  v = field_value(state, "data")
  if (is.null(v)) return(NULL)
  r = meas_raw_of(state, v)
  if (inherits(r, "error")) NULL else r
}

meas_codebook <- function(state) {
  raw = meas_raw(state)
  if (is.null(raw)) return(NULL)
  meas_cache(state, paste0("cb:", meas_path(state, field_value(state, "data"))), function() build_codebook(raw))
}

# A yes or no that may arrive as TRUE, "yes" or "true".
meas_flag <- function(x, default = FALSE) {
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
  list(kind = kind, quota = meas_flag(v$quota),
       map = rlang::set_names(purrr::map_chr(roles, function(r) as.character(unlist(v[[r]]) %||% NA_character_)[1]), roles))
}

# The design frame and its checks for a value, built once.
meas_design <- function(state, value) {
  p = design_parts(value)
  meas_cache(state, paste0("design:", digest::digest(list(meas_path(state, field_value(state, "data")), p$kind, p$map))),
            function() {
              dd = build_design_frame(meas_raw(state), p$map, p$kind)
              list(dd = dd, checks = design_checks(dd, p$kind), degf = design_degf(dd))
            })
}

check_design <- function(value, state) {
  p = design_parts(value)
  if (!p$kind %in% names(DESIGN_KINDS))
    return(paste0("How the sample was drawn must be one of: ", paste(names(DESIGN_KINDS), collapse = ", "), "."))
  miss = names(p$map)[is.na(p$map) | !nzchar(p$map)]
  if (length(miss)) return(paste0("Choose a column for: ", paste(DESIGN_ROLE_LABELS[miss], collapse = ", "), "."))
  absent = setdiff(p$map, meas_codebook(state)$variable)
  if (length(absent)) return(paste0("Not a column in the file: ", paste(absent, collapse = ", "), "."))
  d = meas_design(state, value)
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
  cb = meas_codebook(state)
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
#   blank, scale (ordinal or continuous; recommended from the answers when not
#   given), and complete, whether to use item-complete cases only. Ordered
#   categories always need complete cases; continuous items can use everyone
#   who answered at least one.
battery_parts <- function(value) {
  v = as.list(value)
  given = tolower(trimws(as.character(unlist(v$scale)) %||% ""))
  scale = if (length(given) && nzchar(given[1])) given[1] else NA_character_
  list(items = as.character(unlist(v$items)), na_codes = as.numeric(unlist(v$na_codes)), scale = scale,
       complete = !identical(scale, "continuous") || meas_flag(v$complete, default = TRUE))
}

# The battery's item frame, its table, and the scale in use, built once.
meas_battery <- function(state, value) {
  p = battery_parts(value)
  meas_cache(state, paste0("battery:", digest::digest(list(meas_path(state, field_value(state, "data")), p))),
             function() {
               build = function(complete) build_item_frame(
                 meas_raw(state), set_names(p$items, p$items), na_codes = p$na_codes,
                 complete_cases = complete, min_items = if (complete) length(p$items) else 1L)
               fr = build(p$complete)
               rec = recommend_scale(fr$cats)
               scale = if (is.na(p$scale)) rec else p$scale
               # Left to the recommendation, a continuous scale still honours complete = no.
               if (is.na(p$scale) && scale == "continuous" && !meas_flag(as.list(value)$complete, TRUE)) fr = build(FALSE)
               list(frame = fr, summary = item_summary(fr), scale = scale, recommended = rec)
             })
}

check_battery <- function(value, state) {
  p = battery_parts(value)
  if (length(p$items) < 3L) return("Choose at least three items.")
  if (anyDuplicated(p$items))
    return(paste0("Listed more than once: ", paste(unique(p$items[duplicated(p$items)]), collapse = ", "), "."))
  if (!is.na(p$scale) && !p$scale %in% names(MEAS_SCALES))
    return(paste0("scale must be one of: ", paste(names(MEAS_SCALES), collapse = ", "), "."))
  cand = candidate_items(meas_codebook(state))$variable
  if (length(setdiff(p$items, cand)))
    return(paste0("Not an item that can be in a battery: ", paste(setdiff(p$items, cand), collapse = ", "), "."))
  if (anyNA(p$na_codes)) return("A nonresponse code is not a number.")
  b = meas_battery(state, value)
  if (inherits(b, "error")) return(paste("The battery could not be summarised:", conditionMessage(b)))
  flat = names(b$frame$cats)[b$frame$cats < 2]
  if (length(flat)) paste0("Everyone gave the same answer to: ", paste(flat, collapse = ", "), ". Leave it out.")
}

example_battery <- function(state) {
  cb = meas_codebook(state)
  if (is.null(cb)) return(NULL)
  demo = c("b12", "b13", "b18", "b21", "b31", "b37")
  items = if (all(demo %in% cb$variable)) demo else utils::head(candidate_items(cb)$variable, 5L)
  list(items = items, na_codes = detect_na_codes(meas_raw(state), items)$code, scale = "ordinal", complete = "yes")
}

# ---- the four working cards ---------------------------------------------------------

# k_range: the numbers of factors the search explores, from and to.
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
  if (p$from < 1 || p$to > MEAS_MAX_K || p$from > p$to)
    return(paste0("The counts run from one up to ", MEAS_MAX_K, ", the first no larger than the last."))
}

# The items of the configuration, or of the battery when there is none yet.
battery_items_now <- function(state)
  state$cfg$items %||% battery_parts(field_value(state, "battery"))$items

# model: card 1's structure, the flat map of spec_parts() (R/model.R). Nothing in
#   it reaches the estimation until check_spec() has passed it. In a state with
#   no configuration (the contract test's, before its prepare) only the
#   structure itself is checked.
check_model <- function(value, state) {
  p = spec_parts(value)
  if (length(p$problems)) return(p$problems)
  bad = check_spec(p$spec, battery_items_now(state))
  if (length(bad)) return(bad)
  if (is.null(state$cfg)) return(character(0))
  if (is.null(state$search)) return("The search has not run yet: it starts when you press Approve under the summary of the survey.")
  if (!search_current(state))
    "The battery, the design, the counts or the file has changed since the search ran, so its results no longer describe this analysis. Approve the survey again to run it."
}

example_model <- function(state)
  spec_value(list(type = "one", factors = list(f1 = battery_items_now(state))))

# For the contract test: what the checks need, from the applied fields. For the
#   structure, the search too, on the applied range.
prepare_applied <- function(state) apply_fields(state)
prepare_search <- function(state) {
  apply_fields(state)
  if (!search_current(state)) run_search(state)
}

# keep_items: card 2's decision. Every item accepts the model; fewer, once and
#   with a reason, sends the battery back to the search without them.
check_keep <- function(value, state) {
  kept = as.character(unlist(value))
  drop = setdiff(battery_items_now(state), kept)
  if (length(drop)) {
    if (iteration_count(state) >= MEAS_MAX_DROPS)
      return("The one round of removal has been used: keep every item, or choose another structure on card 1.")
    if (length(kept) < 3L) return("At least three items must stay.")
    if (is.null(field_value(state, "drop_reason")))
      return("Give a one-line reason for removing them first, on card 2; it goes in the log.")
    return(character(0))
  }
  if (is.null(state$cfg)) return(character(0))
  if (is.null(state$model)) return("Approve a structure first.")
  if (!isTRUE(state$model_check$ok))
    paste(paste0("This model cannot be accepted, because ", unacceptable_words(state$model_check), "."),
          paste(state$model_check$problems, collapse = " "),
          "Choose another structure on card 1, or remove an item.")
}

# names: card 3. One entry per factor, keyed by the factor's key in the
#   structure: the name, a description, and what a high position means, in
#   that order or named label, description and high_end.
names_table <- function(value) {
  v = as.list(value)
  part = function(x, j, nm) {
    y = if (!is.null(names(x)) && any(nzchar(names(x)))) as.list(x)[[nm]] else { u = unlist(x); if (length(u) >= j) u[[j]] }
    trimws(paste(as.character(unlist(y)), collapse = " "))
  }
  tibble(factor = names(v), Label = map_chr(v, part, 1L, "label"),
         Description = map_chr(v, part, 2L, "description"), High_end = map_chr(v, part, 3L, "high_end"))
}

# A names table as the field's value.
names_value <- function(tab) set_names(
  pmap(tab, function(Label, Description, High_end, ...) c(Label, Description, High_end)), tab$factor)

check_names <- function(value, state) {
  f = if (!is.null(state$spec)) spec_factors(state$spec)
  if (!length(f)) return("Approve a structure and accept the model on card 2 first.")
  if (!setequal(names(as.list(value)), f) || length(as.list(value)) != length(f))
    return(paste0("Give one name for each factor, keyed by: ", paste(f, collapse = ", "), "."))
  lab = names_table(value)$Label
  if (!all(nzchar(lab)) || anyDuplicated(tolower(lab))) "Every factor needs a name, and no two the same."
}

example_names <- function(state) {
  f = if (!is.null(state$spec)) spec_factors(state$spec)
  if (length(f)) set_names(map(LETTERS[seq_along(f)], function(l) c(paste("Factor", l), "", "")), f)
}

# recode: card 4's map for the variable being added: each value to its group,
#   MEAS_EXCLUDED (or nothing) to leave it out. Two optional entries: ".label",
#   the variable's name in the report, and ".ordered", "yes" when the values
#   are in order and only neighbours may merge (always so for a cut).
recode_parts <- function(value, draft) {
  v = as.list(value)
  meta = startsWith(names(v), ".")
  one = function(g) {
    g = unlist(g)
    if (!length(g) || is.na(g[1]) || identical(as.character(g[1]), MEAS_EXCLUDED)) NA_character_ else as.character(g[1])
  }
  list(map = rlang::set_names(purrr::map_chr(v[!meta], one), names(v)[!meta]),
       ordered = isTRUE(draft$cut) || meas_flag(v[[".ordered"]]),
       label = trimws(format_value(v[[".label"]])))
}

# The recode's six rules (check_map(), R/data.R), on the replicates of the
#   design, which the chat never sees; then what a comparison needs.
check_recode <- function(value, state) {
  d = state$domain_draft
  if (is.null(d)) return("Add the variable and your hypothesis on card 4 first.")
  an = state$analysis
  if (is.null(an) || is.null(state$scored)) return("Accept the names on card 3 first.")
  r = recode_parts(value, d)
  p = check_map(r$map, state$raw[[d$variable]], meas_na(state), meas_weights(state),
                weights(an$rep_des, type = "analysis") * an$keep, ordered = r$ordered, keep = an$keep)
  if (length(p)) return(p)
  if (length(unique(r$map[!is.na(r$map)])) < 2L) "A comparison needs at least two groups."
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

# A question the chat can act on only with a key. Without one the same question says where the
#   answer is given by hand, and offers nothing the chat cannot do.
ask_with <- function(ask, by_hand) function(state)
  if (!isTRUE(state$key_ok)) by_hand else if (is.function(ask)) ask(state) else ask

# The variables groups can be compared by: everything but the battery, the id, the weight and
#   those already compared, with at least two values that are answers.
compare_choices <- function(state) {
  cb = state$codebook %||% meas_codebook(state)
  raw = meas_raw(state)
  if (is.null(raw)) return(character(0))
  codes = as.numeric(state$na_codes %||% numeric(0))
  usable = meas_cache(state, paste0("comparable:", digest::digest(list(meas_path(state, field_value(state, "data")), codes))),
    function() purrr::keep(cb$variable, function(v) {
      x = raw[[v]]
      u = suppressWarnings(unique(as.numeric(unclass(x))))
      sum(!is.na(u) & !u %in% demo_na_codes(x, codes)) >= 2L
    }))
  setdiff(usable, c(battery_items_now(state), unname(state$design_map[c("id", "weight")]), names(state$domains)))
}

# ---- values in words ------------------------------------------------------------------
# A map as the cards and the summaries say it, never as its raw entries. No full stop: the
#   line it goes in adds one. NULL for a field whose value is already words.
meas_field_words <- function(state, id, value) {
  if (is.null(value)) return(NULL)
  x = switch(id, design = design_value_words(value), battery = battery_value_words(value), k_range = range_words(value),
             model = local({ p = spec_parts(value); if (!length(p$problems)) spec_words(p$spec) }),
             names = names_words(value), recode = recode_words(value))
  if (!is.null(x)) sub("[.]$", "", x)
}

design_value_words <- function(value) {
  p = design_parts(value)
  paste0(DESIGN_KINDS[[p$kind]], ": ", paste(tolower(DESIGN_ROLE_LABELS[names(p$map)]), p$map, collapse = ", "), "; ",
         if (p$quota) "respondents selected by quota" else "no quota")
}
battery_value_words <- function(value) {
  p = battery_parts(value)
  paste0(length(p$items), " items: ", paste(p$items, collapse = ", "), "; read as don't know or refused: ",
         if (length(p$na_codes)) paste(p$na_codes, collapse = ", ") else "none",
         if (!is.na(p$scale)) paste0("; answers treated as ", tolower(MEAS_SCALES[[p$scale]])),
         if (p$complete) "; respondents who answered every item" else "; respondents who answered at least one item")
}
range_words <- function(value) {
  p = k_range_parts(value)
  if (identical(p$from, p$to)) return(n_verb(p$from, "factor", "factors"))
  paste("from", p$from, "to", p$to, "factors")
}
# Each factor by its key, with what was given for it; nothing for what was left blank.
names_words <- function(value) {
  t = names_table(value)
  paste0(t$factor, " is named ", t$Label, if_else(nzchar(t$Description), paste0(" (", sub("[.]$", "", t$Description), ")"), ""),
         if_else(nzchar(t$High_end), paste0(", high means ", sub("[.]$", "", t$High_end)), ""), collapse = "; ")
}
# Each group with the values it takes, runs of numbers as ranges. A group that is one value
#   under its own name is only named.
recode_words <- function(value) {
  p = recode_parts(value, list())
  m = p$map
  g = unique(m[!is.na(m)])
  one = function(k) {
    v = names(m)[m %in% k]
    if (identical(v, unname(k))) k else paste0(k, " (", paste(value_ranges(v, names(m)), collapse = ", "), ")")
  }
  paste0(if (nzchar(p$label)) paste0("called ", p$label, " in the report; "),
         if (length(g)) paste0("groups: ", paste(map_chr(unname(g), one), collapse = "; ")) else "no group",
         if (anyNA(m)) paste0("; left out: ", paste(value_ranges(names(m)[is.na(m)], names(m)), collapse = ", ")),
         if (p$ordered) "; values in order, only neighbours merged")
}

# field_ui() (shared) prints a field's value as text. It is given the same field with a map
#   already in words; the status, who set it and the needs are the field's own.
meas_field_ui <- function(ns, f, state, evidence = NULL, control = NULL) {
  ids = c(f$id, unlist(f$needs))
  slots = rlang::set_names(purrr::map(ids, function(id) field_slot(state, id)), ids)
  said = function(v) meas_field_words(state, f$id, v) %||% v
  if (!is.null(slots[[f$id]]$value)) slots[[f$id]]$value = said(slots[[f$id]]$value)
  if (!is.null(slots[[f$id]]$applied)) slots[[f$id]]$applied$value = said(slots[[f$id]]$applied$value)
  field_ui(ns, f, if (identical(f$type, "map")) list(fields = slots) else state, evidence = evidence, control = control)
}

# The survey's details are facts the interviewer can read from the file and offer for a yes,
#   not the analyst's opinion, so they are not held to the analyst's own words (verbatim);
#   the analyst still checks them in R's summary before Approve.
survey_field <- function(id, label, ask, ask_plain = NULL)
  list(id = id, card = "context", label = label, ask = ask, ask_plain = ask_plain, type = "text", check = no_check,
       verbatim = FALSE, gated = FALSE, needs = "data", required = TRUE, unknown = MEAS_NOT_GIVEN, stage = "design")

# What the file's name says: "ECU_2023_LAPOP_AmericasBarometer_v1.0_w.sav" gives the
#   country Ecuador, the year 2023 and the name "LAPOP AmericasBarometer". A guess for the
#   analyst's yes, never evidence; NULL parts when the name does not show them.
MEAS_COUNTRY_CODES <- c(
  ARG = "Argentina", ATG = "Antigua and Barbuda", BHS = "the Bahamas", BLZ = "Belize", BOL = "Bolivia",
  BRA = "Brazil", BRB = "Barbados", CAN = "Canada", CHL = "Chile", COL = "Colombia", CRI = "Costa Rica",
  DMA = "Dominica", DOM = "the Dominican Republic", ECU = "Ecuador", GRD = "Grenada", GTM = "Guatemala",
  GUY = "Guyana", HND = "Honduras", HTI = "Haiti", JAM = "Jamaica", KNA = "Saint Kitts and Nevis",
  LCA = "Saint Lucia", MEX = "Mexico", NIC = "Nicaragua", PAN = "Panama", PER = "Peru", PRY = "Paraguay",
  SLV = "El Salvador", SUR = "Suriname", TTO = "Trinidad and Tobago", URY = "Uruguay", USA = "the United States",
  VCT = "Saint Vincent and the Grenadines", VEN = "Venezuela")
meas_file_guess <- function(state) {
  f = field_value(state, "data")
  if (is.null(f)) return(list())
  tok = strsplit(fs::path_ext_remove(as.character(f)[1]), "[_ .-]+")[[1]]
  year = grep("^(19|20)[0-9]{2}$", tok, value = TRUE)[1]
  code = utils::head(intersect(toupper(tok), names(MEAS_COUNTRY_CODES)), 1L)
  rest = tok[!grepl("^(19|20)[0-9]{2}$|^[vV][0-9]*$|^[0-9]+$|^.$", tok) & !toupper(tok) %in% code]
  list(year = if (!is.na(year)) year, country = if (length(code)) unname(MEAS_COUNTRY_CODES[code]),
       name = if (length(rest)) paste(rest, collapse = " "))
}
ask_survey <- function(state) {
  g = meas_file_guess(state)
  if (is.null(g$name) && is.null(g$year)) return(NULL)
  paste0("Going by the file name, is this the ", paste(c(g$name, g$year), collapse = " "), " survey",
         if (!is.null(g$country)) paste0(", in ", g$country, ", representing its adults"),
         "? Say yes, or correct whatever is wrong.")
}
ask_population <- function(state) {
  g = meas_file_guess(state)
  if (!is.null(g$country)) paste0("Does the survey represent the adults living in ", g$country, "? Say yes, or say which population it represents.")
}

# The report's classification marking: the office's (APP_CLASSIFICATION) unless the analyst
#   gives another. The screen's banner stays the office's.
meas_classification <- function(state)
  as.character(isolate(field_value(state, "classification")) %||% APP_CLASSIFICATION)[1]
check_classification <- function(value, state) {
  v = trimws(paste(unlist(value), collapse = " "))
  if (grepl("[\r\n]", v) || nchar(v) > 80L) "Give the marking on one line, at most eighty characters."
}

# The comparison's questions, built from the variable being compared (state$domain_draft).
meas_domain_label <- function(state) {
  d = state$domain_draft
  v = field_value(state, "domain")
  lab = d$label %||% dplyr::filter(state$codebook %||% meas_codebook(state), variable == !!(v %||% ""))$label[1]
  if (!is.null(v)) paste0(v, if (!is.na(lab %||% NA) && nzchar(lab)) paste0(" (", lab, ")"))
}
ask_hypothesis <- function(state) {
  lab = meas_domain_label(state)
  if (!is.null(lab)) paste0("Before you see any result: when the groups are compared by ", lab,
                            ", which groups do you expect to be higher, and on which factor? In your own words.")
}
ask_recode <- function(state) {
  d = state$domain_draft
  if (is.null(d)) {
    lab = meas_domain_label(state)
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
       ask = "Which survey file should we work with? Choose it in the survey box on the Measurement tab: upload a .sav, .zsav or .dta file there, or use the demonstration survey.",
       type = "choice", choices = function(state) names(meas_files(state)),
       check = function(value, state) {
         r = meas_raw_of(state, value)
         if (inherits(r, "error")) paste("The file could not be read:", conditionMessage(r))
       },
       gated = FALSE, needs = character(0), required = TRUE, own_box = TRUE, stage = "design"),
  survey_field("survey", "Survey and year", ask_with(ask_survey, "Which survey is this, and from what year? Give it on the card Your survey and research question, under Fill in by hand on the Measurement tab."), "Which survey is this, and from what year?"),
  survey_field("population", "Country and population", ask_with(ask_population, "Which country, and which population does the survey represent? Give it on the card Your survey and research question."), "Which country, and which population does the survey represent?"),
  survey_field("topic", "What this battery asks about", "In a few words, what are the questions meant to measure, for example trust in institutions?"),
  list(id = "notes", card = "context", label = "Anything else the names should reflect", ask = "Is there anything else the factor names should reflect, such as who reads the results?",
       type = "text", check = no_check, gated = FALSE, needs = "data", required = FALSE, unknown = MEAS_NOT_GIVEN,
       stage = "design"),
  # Asked, in the analyst's own words, before any result (the user's review of T8): it is what
  #   the comparison's variable is chosen from. "None yet" is an answer.
  list(id = "question", card = "context", label = "Research question",
       ask = "In one sentence, what should this analysis answer? Write it before you see any result; say none yet if you have no question.",
       type = "text", check = no_check, gated = FALSE, needs = "data", required = TRUE, unknown = MEAS_NO_QUESTION,
       stage = "design"),
  list(id = "design", card = "design", label = "Sample design",
       ask = ask_with("Was this a probability sample, with no quotas or volunteers, and does whoever produced the data document its design?",
                      "How was the sample drawn? Say so on the card The sample design, under Fill in by hand on the Measurement tab."),
       type = "map", check = check_design, chat_check = check_design_chat, gated = TRUE, needs = "data", required = TRUE,
       holds = FALSE, example = example_design, stage = "design"),
  list(id = "battery", card = "battery", label = "Battery",
       ask = ask_with("Shall I propose the battery: the questions whose labels fit the topic, with the answer codes labelled don't know or refused left out?",
                      "Which questions belong to the battery? Choose them on the card The battery, under Fill in by hand on the Measurement tab."),
       type = "map", check = check_battery, gated = TRUE, needs = "data", required = TRUE, holds = FALSE, example = example_battery,
       stage = "survey"),
  # Needs only the file (T8): it is part of the survey's summary, which the design and the
  #   battery wait in, so it cannot wait for them to be applied.
  list(id = "k_range", card = "counts", label = "Factor counts to explore",
       ask = ask_with("Shall the search explore from one to four factors? Say another range if you want one; the search starts when you press Approve under the summary.",
                      "How many factors should the search explore? Choose the counts on the card The factor counts to explore. The search starts when you press Approve under the summary."),
       type = "map", check = check_k_range, gated = FALSE, needs = "data", required = TRUE,
       example = function(state) list(from = "1", to = "2"), stage = "survey"),
  list(id = "model", card = "structure", label = "Structure",
       ask = ask_with("Shall I propose a structure, which items measure which factor and how the factors relate, from what the questions ask and what the search found?",
                      "Which items measure which factor, and how do the factors relate? Set it on card 1, Structure, and press Check and propose this structure."),
       type = "map", check = check_model, gated = TRUE, needs = c("battery", "k_range"), required = TRUE, holds = FALSE,
       example = example_model, prepare = prepare_search, stage = "model"),
  list(id = "drop_reason", card = "model", label = "Why remove them",
       ask = "If you remove items, why? One line, in your words; it goes in the log.",
       type = "text", check = no_check, gated = FALSE, needs = "model", required = FALSE, stage = "items"),
  list(id = "keep_items", card = "model", label = "Items",
       ask = ask_with("Shall we keep every item and accept this model? Removing some goes back to the search once, and I can first say which item the factors explain least.",
                      "Is every item kept? Accept the model on card 2, Model, or remove items there; removing some goes back to the search once."),
       type = "columns", choices = battery_items_now, check = check_keep, gated = TRUE, needs = "model",
       required = TRUE, holds = FALSE, example = battery_items_now, prepare = prepare_applied, stage = "items"),
  list(id = "names", card = "names", label = "Factor names",
       ask = ask_with("Shall I draft a name for the first factor from the items that load on it? Each draft goes in that factor's box on card 3, Names, where you edit the names and press Accept the names.",
                      "What is each factor called? Write the names on card 3, Names, beside the items that load on each, and press Accept the names."),
       type = "map", check = check_names, gated = FALSE, needs = "keep_items", required = TRUE,
       own_box = TRUE, example = example_names, prepare = prepare_applied, stage = "groups"),
  # The report's marking, asked before the report is unlocked (the user's review of T8).
  #   Its box is on card 3, under the names, which is where the interview has got to.
  list(id = "classification", card = "names", label = "Report classification",
       ask = ask_with(function(state) paste0("Before the report is made: it will be marked ", APP_CLASSIFICATION,
                                    ", this office's setting. Is that the right classification for this report? Say yes, or give the marking it should carry."),
                      "Which classification should the report carry? Its box is on card 3, under the names."),
       type = "text", verbatim = FALSE, check = check_classification, gated = FALSE, needs = "data", required = TRUE,
       example = function(state) APP_CLASSIFICATION, stage = "groups"),
  list(id = "domain", card = "groups", label = "Variable to compare by",
       ask = ask_with("Shall I suggest a variable to compare groups by, from your research question?",
                      "Which variable should the groups be compared by? Choose it on card 4, Compare groups."),
       type = "column", choices = compare_choices,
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
       ask = ask_with(ask_recode, "Which values go in which group? Fill the boxes on card 4, Compare groups, and press Check and propose this recode."),
       ask_plain = "Shall we keep the categories of this variable as coded, each its own group? Say yes, or say which to merge or leave out.",
       # Required once a variable to compare by is given (T8): the comparison is computed
       #   from the recode, so the groups' Approve must not come before it.
       type = "map", check = check_recode, gated = TRUE, needs = c("domain", "hypothesis"), required = TRUE,
       applies = function(state) !is.null(field_value(state, "domain")),
       example = example_recode, prepare = prepare_applied, stage = "groups"))

# ---- what the chat is told ----------------------------------------------------------

# The facts for the open card: names, labels and results the engine computed,
#   never a respondent row or a standard error. The open card is the one last
#   clicked or pointed to. Once there is a configuration, a setup card left open
#   gives way to the card the interview is on.
tool_facts <- function(state) {
  card = state$open_card %||% ""
  nx = field_next(APP_FIELDS, state)
  if (is.null(state$cfg) || (card %in% MEAS_SETUP_CARDS && (is.null(state$search) || isTRUE(nx$card %in% MEAS_SETUP_CARDS))))
    return(setup_facts(state))
  if (!card %in% names(WS_CARD_OF)) card = nx$card %||% "groups"
  if (!card %in% names(WS_CARD_OF)) card = "groups"
  # A card left open past the one the interview has gone back to holds nothing.
  if (isTRUE(match(nx$card %||% "", names(WS_CARD_OF)) < match(card, names(WS_CARD_OF)))) card = nx$card
  paste(c(paste0("OPEN CARD: ", card, " (", MEAS_CARDS[[card]], ")"),
          meas_card_facts(state, card, state$open_domain), compare_by_facts(state),
          # A comparison is asked about whatever card was clicked last: the values of one
          #   being set up go with every request, or the chat cannot set the recode, and so
          #   do the figures of the one open or added last, or it cannot say what was found.
          if (card != "groups" && (!is.null(state$domain_draft) || length(state$domains))) groups_facts(state, state$open_domain),
          "DECISIONS SO FAR", meas_decisions(state), MEAS_INTERVIEW_PLAN), collapse = "\n")
}

# What the tool knows about one working card. domain: the comparison open on card 4.
meas_card_facts <- function(state, card, domain = NULL) {
  out = switch(card,
    structure = if (!is.null(state$search)) structure_facts(state),
    model = if (!is.null(state$model)) model_facts(state),
    names = if (!is.null(state$model)) names_facts(state),
    groups = groups_facts(state, domain))
  paste(out %||% "Nothing has been computed on this card yet.", collapse = "\n")
}

two <- function(x) if_else(is.finite(x), sprintf("%.2f", x), "")
# Fit indices, everywhere: two decimals would print 0.996 as 1.00.
three <- function(x) if_else(is.finite(x), sprintf("%.3f", x), "")

structure_facts <- function(state) {
  s = state$search
  dict = state$analysis$dictionary
  e = s$eigen
  sol = solution_rows(s)
  by_k = map(sort(unique(s$loadings$k)), function(kk) {
    L = filter(s$loadings, k == kk)
    r = if (NROW(s$correlations)) filter(s$correlations, k == kk)
    c(paste0("  With ", kk, if (kk == 1) " factor" else " factors", " (item: loading on each; flag):"),
      map_chr(s$items, function(it) {
        x = filter(L, item == it)
        paste0("    ", it, ": ", paste(x$factor, two(x$loading), collapse = ", "),
               if (!is.na(x$flag[1])) paste0(" [", x$flag[1], "]"))
      }),
      if (NROW(r)) paste0("    correlations: ", paste0(r$a, " with ", r$b, " ", two(r$r), collapse = ", ")))
  })
  ok = sol$Factors[sol$Solution == "found"]
  start = map_chr(ok, function(k) paste0("  From ", k, ": ", spec_words(suggest_spec(s, k))))
  now = field_slot(state, "model")$value
  c("THE BATTERY (item: question)", paste0("  ", dict$item, ": ", dict$question),
    "HOW MANY FACTORS THE ANSWERS SUGGEST", paste0("  ", search_sentences(s)),
    paste0("  Eigenvalue ", e$factor, ": ", two(e$eigenvalue), " [", two(e$lo), ", ", two(e$hi), "]; random data ", two(e$random_95)),
    "EXPLORATORY SOLUTIONS (point estimates; every item may load on every factor)", md_table(mutate(sol, across(where(is.double), three))),
    unlist(by_k),
    if (length(start)) c("STARTING STRUCTURES (each item on the factor it loads on most; f1, f2 are placeholders for keys that say what the factor is)", start),
    "HOW TO SET THE STRUCTURE",
    "  The model field is a flat map: {\".type\": ..., \"<factor key>\": [items], \"<factor key>\": [items]}. Never nest the factors inside another entry.",
    paste0("  .type is one of: ", paste0(names(CFA_TYPES), " (", CFA_TYPES, ")", collapse = ", "), "."),
    "  second_order and bifactor also need \".general\": \"<key of the general factor>\".",
    "  \".free\" is optional: a list of extra links, each \"item ~~ item\" or \"factor =~ item\".",
    "  A factor key is one word of letters, digits and underscores, starting with a letter, and not the name of an item. Every item goes on exactly one factor; in a bifactor model an item may be left to the general factor alone.",
    "  one needs three items; correlated two factors; second_order three factors; bifactor two narrower ones; each factor at least two items. A bifactor model with only two narrower factors also needs four items on one of them, or an item left to the general factor alone.",
    if (!is.null(now)) paste0("THE STRUCTURE ON THE CARD: ", spec_words(spec_parts(now)$spec)))
}

model_facts <- function(state) {
  m = state$model; ms = state$measure; ck = state$model_check
  dict = state$analysis$dictionary
  L = loading_rows(m, ms, dict)
  it = item_rows(m, ms, dict)
  rr = if (!is.null(ms)) filter(residual_rows(ms), clear)
  rel = if (!is.null(ms)) reliability_rows(ms)
  cr = if (!is.null(ms)) correlation_rows(ms)
  so = if (!is.null(ms)) second_order_rows(ms)
  sib = sibling_rows(ck)
  c(paste0("THE STRUCTURE: ", spec_words(state$spec)),
    paste0("CAN IT BE ACCEPTED: ", if (ck$ok) "yes" else paste("no.", paste(ck$problems, collapse = " "))),
    "HOW WELL IT FITS", paste0("  ", fit_sentences(m, ms, ck)),
    "LOADINGS (95 percent intervals; where it says not determined, never give a value)",
    paste0("  ", L$item, " on ", L$factor, if_else(L$role == "cross_loading", " (second loading)", ""), ": ", L$shown),
    if (NROW(so)) c("THE FACTORS' LOADINGS ON THE GENERAL FACTOR", paste0("  ", so$factor, ": ", so$shown)),
    if (NROW(cr)) c("CORRELATIONS", paste0("  ", cr$a, " with ", cr$b, ": ", cr$shown)),
    if (NROW(rel)) c("RELIABILITY", paste0("  ", rel$what, ", ", if_else(rel$score == "total", "all items", rel$score), ": ", rel$shown)),
    "HOW MUCH OF EACH ITEM THE FACTORS EXPLAIN (rank 1 most, the last rank least)",
    paste0("  ", it$item, " ranks ", it$rank, " of ", nrow(it), ": ", it$explained_shown),
    if (!is.null(rr)) c("PAIRS MORE OR LESS ALIKE THAN THE MODEL SAYS (tested with the survey's design)",
      if (nrow(rr)) paste0("  ", rr$item_a, " and ", rr$item_b, ": ", sprintf("%+.2f", rr$left_over)) else "  None."),
    if (NROW(ck$mi)) c("WHAT COULD BE FREED (a ranking only, with no cut-off)", paste0("  ", design_misses(ck$design_kind)$ranking, "."),
      paste0("  ", utils::head(ck$mi$free, 5L))),
    "THE SAME FACTORS AS OTHER STRUCTURES (a bifactor model nearly always fits best, because it has the most to adjust)",
    "  Each row keeps every one of these factors, with the same items. A row says nothing about a structure with other factors, or about a bifactor model that leaves items on the general factor alone: never carry a row's problems over to such a structure.",
    md_table(mutate(sib, across(where(is.double), three),
                    Structure = if_else(!Current & str_detect(Structure, regex("bifactor", ignore_case = TRUE)),
                                        paste0(Structure, ", with every one of these factors a specific factor and no item on the general factor alone"), Structure),
                    Current = if_else(Current, "yes", ""))),
    if (length(cau <- model_cautions(m, ms, ck, state$analysis$merged, factor_labels(state)))) c("CAUTIONS", paste0("  ", cau)))
}

names_facts <- function(state) {
  L = loading_table(state$model)
  c("FACTORS TO NAME (key first)",
    map_chr(spec_factors(state$spec), function(f)
      paste0(format_factor_block(L, f, state$analysis$dictionary), "\n  ", factor_role_line(L, f))),
    "  The names field is a map keyed by factor key; each entry is [name, description, what a high position means].")
}

groups_facts <- function(state, domain = NULL) {
  d = state$domain_draft
  if (!is.null(d)) return(c(
    paste0("VARIABLE BEING RECODED\n  ", d$variable, ": ", d$label), "ITS VALUES (interviews in the file)",
    paste0("  ", d$values$value, " (n = ", d$values$n, ")",
           if_else(d$values$nonresponse, " [nonresponse: becomes Not stated]", ""))))
  domain = intersect(domain, names(state$domains))
  if (length(domain)) return(sub("\nTASK\n.*$", "", domain_prompt(state, domain[1])))
  # None is open on the card: the one added last is what the analyst is most likely asking about.
  if (length(state$domains)) c(
    paste0("No comparison is open on the card. Compared so far: ", paste(names(state$domains), collapse = ", "),
           ". The figures below are those of the one added last."),
    sub("\nTASK\n.*$", "", domain_prompt(state, utils::tail(names(state$domains), 1L))))
}

# The choices made so far, one line each. The survey context and research
#   question are the analyst's own text, carried as data like the rest.
meas_decisions <- function(state) {
  cfg = state$cfg
  c("Intervals are 95 percent intervals.",
    if (nzchar(state$context %||% "")) paste("Survey context:", state$context),
    if (nzchar(state$question %||% "")) paste("Research question:", state$question),
    if (!is.null(cfg)) with(cfg_design_words(state), paste0("Design: ", name, ". The estimates are ", estimator, ".")),
    if (!is.null(cfg)) paste0("Battery: ", paste(cfg$items, collapse = ", "), "; answers treated as ",
                              tolower(MEAS_SCALES[[cfg$scale]]), "; ", sum(state$analysis$keep), " respondents."),
    if (!is.null(state$search)) paste0("Factor counts explored: ", min(cfg$k_range), " to ", max(cfg$k_range), "."),
    if (NROW(state$item_drops)) paste0("Items removed: ", state$item_drops$items, ". Reason given: ", state$item_drops$reason),
    if (NROW(state$specs_tried)) paste0("Structure fitted: ", state$specs_tried$structure),
    if (isTRUE(state$model_accepted)) "The last structure fitted is accepted, with every item kept.",
    if (!is.null(state$scored)) paste0("Names accepted: ", paste0(state$labels$factor, " = ", state$labels$Label, collapse = "; "), "."),
    unlist(imap(state$domains %||% list(), function(e, v)
      paste0("Comparison added: ", e$label, " (", v, "). Hypothesis: ", e$hypothesis))))
}

# The variables groups can be compared by, with their labels, while the next one is
#   being chosen: the chat matches "age" or "region" to a column by its label, not its name.
compare_by_facts <- function(state) {
  f = field_by_id(APP_FIELDS, "domain")
  if (is.null(state$scored) || !is.null(field_value(state, "domain"))) return(NULL)
  ch = field_choices(f, state)
  cb = filter(state$codebook %||% meas_codebook(state), variable %in% ch)
  c("VARIABLES GROUPS CAN BE COMPARED BY (variable: label)",
    paste0("  ", cb$variable, ": ", coalesce(cb$label, "")))
}

setup_facts <- function(state) {
  lines = function(...) paste(c(...), collapse = "\n")
  cb = meas_codebook(state)
  if (is.null(cb)) return(lines("FILES AVAILABLE", paste0("  ", names(meas_files(state)))))
  raw = meas_raw(state)
  nom = filter(nominate_design(cb), !is.na(variable))
  cand = candidate_items(cb)
  na = tryCatch(detect_na_codes(raw, cand$variable), error = function(e) NULL)
  design = field_slot(state, "design")
  d = if (!is.null(design$value) && !length(check_design(design$value, state))) meas_design(state, design$value)
  lines(
    paste0("FILE: ", field_value(state, "data"), ", ", nrow(raw), " respondents, ", ncol(raw), " variables."),
    "HOW THE SAMPLE MAY HAVE BEEN DRAWN (the design map's kind, and the columns it names)",
    paste0("  ", names(DESIGN_KINDS), ": ", DESIGN_KINDS, "; columns: ", map_chr(DESIGN_ROLES, paste, collapse = ", ")),
    "  A design map is {\"kind\": ..., \"quota\": \"yes\" or \"no\", and one column for each role of that kind}.",
    "COLUMNS WHOSE NAME OR LABEL MATCHES A DESIGN ROLE (candidates only, not evidence of the design)",
    paste0("  ", nom$role, ": ", nom$variable, " (", coalesce(nom$label, ""), ")"),
    design_guess_line(nom),
    if (!is.null(d) && !inherits(d, "error")) c("CHECKS ON THE PROPOSED DESIGN",
      paste0("  ", d$checks$check, ": ", d$checks$value, " [", d$checks$status, "] ", coalesce(d$checks$note, ""))),
    "QUESTIONS THAT CAN BE IN A BATTERY (variable: label, distinct codes in the file with nonresponse)",
    paste0("  ", cand$variable, ": ", cand$label, ", ", cand$n_distinct),
    if (NROW(na)) c("ANSWER CODES LABELLED AS NONRESPONSE (code: label, items carrying it)",
                    paste0("  ", na$code, ": ", na$response, ", ", na$n_items, " items")),
    "  A battery map is {\"items\": [...], \"na_codes\": [...], \"scale\": \"ordinal\" or \"continuous\", \"complete\": \"yes\" or \"no\"}.",
    paste0("  scale: ordinal, answers as ordered categories, is recommended when no item has more than ", MEAS_ORDINAL_MAX,
           " answers besides nonresponse; continuous otherwise. Left out, the tool uses its recommendation. ordinal always uses respondents who answered every item."),
    paste0("  A factor counts map (the field k_range) is {\"from\": \"<lowest count>\", \"to\": \"<highest count>\"}, two whole numbers from one up to ",
           MEAS_MAX_K, ", never a list or a sentence. It is not gated: set it with also when the analyst gives the range with the battery."),
    MEAS_INTERVIEW_PLAN)
}

# The best guess at a documented design, one column per role, from names and labels only:
#   a column named or labelled as primary (estratopri, "Unidad de muestreo primaria") first,
#   else the first match. The chat offers it for the analyst's yes; it is not evidence.
design_guess_line <- function(nom) {
  if (!NROW(nom)) return(NULL)
  pick = nom |>
    filter(role %in% DESIGN_ROLES$documented) |>
    mutate(primary = grepl("prim|pri$", paste(variable, coalesce(label, "")), ignore.case = TRUE)) |>
    arrange(role, desc(primary)) |>
    distinct(role, .keep_all = TRUE)
  paste0("THE TOOL'S BEST GUESS AT A DOCUMENTED DESIGN (names and labels only; offer it whole for the analyst's yes): ",
         paste0(pick$role, " = ", pick$variable, collapse = ", "), ".")
}

# How the interviewer leads: the analyst must not have to drive. Facts the chat reads
#   beside the file's.
MEAS_INTERVIEW_PLAN <- paste(sep = "\n",
  "HOW TO LEAD THIS INTERVIEW",
  "  Survey details: read what you can from the file's name and labels and offer it as a yes-or-no question, for example the survey, producer, year and country the file name shows. When the analyst says yes, set those fields from the question's words (survey and year, and with also the country and population); when one message gives several details, set them all at once with also. Never ask again for a detail already given.",
  "  Research question: ask it once, before any result, and record the analyst's words; if it is vague, probe once (compared with what, among whom). None yet is an answer.",
  "  Ask questions a plain yes or no can answer, with your best guess inside the question; never an either-or question.",
  "  Design: in one question, offer the tool's best guess above as a documented probability sample with no quotas, naming each column, and say these are matched by name only and should match the producer's documentation. If the analyst says yes, set the design map at once (kind documented, quota no, and those columns); do not ask again for each column or for the quota. If the analyst says no or names other columns, ask only what differs.",
  "  Battery: from the topic, offer the questions whose labels fit it, the answer codes labelled as nonresponse, and whether the answers are treated as ordered categories or as continuous (the tool's recommendation), and ask whether to use that list. If the analyst says yes, set the battery map at once with complete = yes. Offer questions with the same kind of answers together. complete is about which respondents are used, never about whether the list is the whole battery. Do not ask the analyst to name the questions first.",
  "  Counts: propose exploring from one to four factors unless the analyst wants another range.",
  "  Structure: from what the questions ask first and the search second, propose which items measure which factor and whether the factors are one, correlated, second_order or bifactor. Give each factor a key that says what it is. Name the one alternative worth considering and why. Prefer the simplest structure that fits the meaning; do not propose a bifactor or second_order one only because it fits better. Ask whether to use it. If the analyst says yes, set the model map. When the analyst spells out the structure and asks for it, set the model map at once, with keys you choose, and put any warning in your text: do not ask first, the choice is theirs and nothing is fitted before Approve. In a bifactor model an item may be left on the general factor alone: leave it out of every specific factor.",
  "  Items: if the model cannot be accepted, say why in plain words and propose another structure. Otherwise say which item the factors explain least, and propose keeping every item unless one clearly does not belong; ask whether to keep them all. If yes, set the items to the full list.",
  "  Never give a value for anything marked not determined: say the data do not determine it.",
  "  Names: without being asked, draft a name for the first factor from the items that load on it; after each accepted draft, draft the next, and say what a high position on it means, from the answer wording. Write every name in the language the analyst writes to you in, whatever language the questions are in. Tell the analyst the drafts go into the boxes on card 3, Names, where they edit them and press Accept the names.",
  "  Classification: before the report, the tool asks whether the report keeps this office's marking. A yes sets that marking; another marking is set as the analyst gives it.",
  "  Comparison: offer one variable to compare groups by that fits the research question or the topic, found by its label in the list of variables groups can be compared by, and ask whether to use it. When the analyst names a concept (age, region), match it to a variable by its label and offer that one. One variable at a time; offer the others after.",
  "  Hypothesis: ask, before any result, which groups the analyst expects to be higher, and on which factor. If the answer does not say which groups or which factor, probe once, neutrally. Then record their words.",
  "  Recode: the tool asks whether to keep the categories as coded; a yes sets the map that keeps every category as its own group. For a variable with many values, such as age in years, do not ask how to group it: propose groups yourself (for age, about four bands that keep the ages the hypothesis is about together) and ask whether to use them.",
  "  Each stage has an Approve under the summary, and the tool's own note says so; do not repeat it.")
