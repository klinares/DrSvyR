# test_measures.R: the approved calculations as commons measures. No model is
# called: the agent's replies are scripted and its address is dead. From inside
# Surv_estimatoR/:
#   Rscript --no-init-file tests/test_measures.R

source("tests/load.R")
data(api, package = "survey")

prints <- function(x, printed) {
  digits <- nchar(sub("^[^.]*[.]?", "", printed))
  isTRUE(sprintf("%.*f", digits, x) == printed)
}
COLUMNS <- c("request_id", "label", "variable", "stat", "group", "estimate", "se",
             "ci_low", "ci_high", "moe", "moe_basis", "df", "n", "n_missing", "n_eff",
             "status", "note", "design_id", "data_id", "script", "version")

# apistrat with a column of names that must never reach the model.
survey_data <- apistrat
survey_data$pupil <- sprintf("zqpupil-%03d", seq_len(nrow(survey_data)))

decl <- decl_new(sampling = "probability", weight = "pw", weight_sums_to = "population",
                 strata = "stype", fpc = "fpc", variance_method = "taylor_fpc")
requests <- list(
  list(id = "r_mean", variable = "api00", stat = "mean", label = "API 2000"),
  list(id = "r_elem", variable = "stype", stat = "proportion",
       event = list(op = "==", value = "E"), label = "Elementary share"),
  list(id = "r_held", variable = "api00", stat = "mean",
       domain = list(list(var = "stype", op = "==", value = "H"),
                     list(var = "api00", op = ">", value = 700)),
       label = paste("High schools above 700, as at", survey_data$pupil[1])))

# --- construction -------------------------------------------------------------
calc <- calc_new(survey_data, decl, requests)
ok("calc_new() builds a commons object with the design and data ids",
   inherits(calc$commons, "commons") && calc$design_id == decl$design_id &&
     calc$data_id == data_id(survey_data))

defined <- tempfile(fileext = ".yaml")
writeLines(c("$version: 0.1.0", "tables:", "- name: apistrat", "  columns:",
             "  - name: api00", "    type: number(quantity)", "  definitions:",
             "  - name: avg_api", "    expr: AVG(api00)"), defined)
ok_error("a dictionary with definitions stops calc_new()",
         calc_new(survey_data, decl, requests, dictionary = defined),
         "may not define calculations")
clean <- tempfile(fileext = ".yaml")
dictionary_write(survey_data, clean, "apistrat")
ok("a clean dictionary is accepted",
   inherits(calc_new(survey_data, decl, requests, dictionary = clean)$commons, "commons"))
ok_error("two requests with one id stop calc_new()",
         calc_new(survey_data, decl, requests[c(1, 1)]), "its own short id")

# --- calc_run: no model -------------------------------------------------------
m <- calc_run(calc, "r_mean")
ok("calc_run: apistrat mean api00 662.2874, SE 9.408941, every column",
   prints(m$estimate, "662.2874") && prints(m$se, "9.408941") &&
     identical(names(m), COLUMNS) && m$df == 197 && m$n == "200" &&
     m$design_id == decl$design_id && m$data_id == data_id(survey_data) &&
     m$script == "estimate.R" && m$version == EST_VERSION && m$status == "shown")
e <- calc_run(calc, "r_elem")
ok("calc_run: the elementary share has SE 0 and a margin above 0",
   e$se == 0 && isTRUE(e$moe > 0) && e$status == "shown")
h <- calc_run(calc, "r_held")
held_raw <- estimate_request(survey_data, decl, requests[[3]])
ok("a held domain row has no numbers and no count in the returned table",
   h$status == "held" && is.na(h$estimate) && is.na(h$se) && is.na(h$n) &&
     held_raw$n < 30 && is.finite(held_raw$estimate) && is.finite(held_raw$se))
ok("the label in the model's copy has the data value removed",
   grepl("[removed]", h$label, fixed = TRUE) && !grepl("zqpupil", h$label))
logged <- calc_log(calc)
ok("the log holds the exact rows with source 'R', the held count included",
   nrow(logged) == 3 && all(logged$source == "R") && logged$n[3] == held_raw$n &&
     logged$estimate[1] == m$estimate)

refused <- calc_run(calc, "zz_not_approved")
ok("calc_run refuses an unapproved request id without repeating it",
   inherits(refused, "est_refusal") && !grepl("zz_not", refused$message))
direct <- function(measure, request_id, design_id = calc$design_id) {
  calc$commons$measure(measure, list(request_id = request_id, design_id = design_id))
}
ok_error("the measure refuses an unapproved request id",
         direct("design_mean", "zz_not_approved"), "Invalid value")
ok_error("the measure refuses another design id",
         direct("design_mean", "r_mean", "d-0000000000"), "Invalid value")
ok_error("the measure refuses a request of the other statistic",
         direct("design_mean", "r_elem"), "another statistic")
ok("nothing refused was logged", nrow(calc_log(calc)) == 3)

# --- the agent, on scripted replies -------------------------------------------
oa <- function(content = NULL, calls = NULL) {
  list(choices = list(list(index = 0,
    finish_reason = if (is.null(calls)) "stop" else "tool_calls",
    message = purrr::compact(list(role = "assistant", content = content,
                                  tool_calls = calls)))),
    usage = list(prompt_tokens = 1, completion_tokens = 1, total_tokens = 2))
}
tool_reply <- function(id, tool, arguments) {
  oa(calls = list(list(id = id, type = "function", `function` = list(
    name = tool, arguments = as.character(jsonlite::toJSON(arguments, auto_unbox = TRUE))))))
}
measure_reply <- function(id, measure, request_id, design_id = calc$design_id) {
  inner <- jsonlite::toJSON(list(request_id = request_id, design_id = design_id),
                            auto_unbox = TRUE)
  tool_reply(id, "call_measure", list(name = measure, arguments = as.character(inner)))
}

# Runs one chat on the replies; returns the request bodies as text.
talk <- function(agent, replies) {
  seen <- new.env()
  seen$bodies <- character()
  mock <- function(req) {
    seen$bodies <- c(seen$bodies, as.character(
      jsonlite::toJSON(req$body$data, auto_unbox = TRUE, null = "null", digits = NA)))
    httr2::response_json(body = replies[[length(seen$bodies)]])
  }
  httr2::with_mocked_responses(mock, agent$chat("Run the approved requests.", echo = "none"))
  seen$bodies
}
# The text of the tool results in the last request, by tool call id.
tool_texts <- function(bodies) {
  messages <- jsonlite::fromJSON(bodies[length(bodies)], simplifyVector = FALSE)$messages
  results <- purrr::keep(messages, function(x) x$role == "tool")
  purrr::set_names(purrr::map_chr(results, function(x) paste(unlist(x$content), collapse = " ")),
                   purrr::map_chr(results, "tool_call_id"))
}

client <- ellmer::chat_openai_compatible("http://127.0.0.1:9/v1", model = "m",
                                         credentials = function() "test")
calc <- calc_new(survey_data, decl, requests)
agent <- calc_agent(calc, client)
tools <- names(agent$get_tools())
ok("the agent's tools are exactly the trusted-only set",
   setequal(tools, CALC_TOOLS))
ok("no tool name contains run_r, run_sql or call_metrics",
   !any(grepl("run_r|run_sql|call_metrics", tools)))

bodies <- talk(agent, list(
  tool_reply("c_search", "search_pool", list(query = "mean and proportion")),
  tool_reply("c_table", "describe_table", list(table = "design")),
  measure_reply("c_mean", "design_mean", "r_mean"),
  measure_reply("c_elem", "design_proportion", "r_elem"),
  measure_reply("c_held", "design_mean", "r_held"),
  measure_reply("c_badid", "design_mean", "zz_not_approved"),
  measure_reply("c_baddesign", "design_mean", "r_mean", "d-0000000000"),
  measure_reply("c_wrongstat", "design_mean", "r_elem"),
  oa("done")))
said <- tool_texts(bodies)

logged <- calc_log(calc)
ok("the agent path called call_measure and logged three rows with source 'agent'",
   nrow(logged) == 3 && all(logged$source == "agent") &&
     identical(logged$request_id, c("r_mean", "r_elem", "r_held")))
invisible(calc_run(calc, "r_mean"))
both <- calc_log(calc)
ok("the agent's row is the same as calc_run's row",
   isTRUE(all.equal(both[1, names(both) != "source"], both[4, names(both) != "source"],
                    check.attributes = FALSE)) && both$source[4] == "R")
ok("the model got the mean table with every column",
   all(purrr::map_lgl(COLUMNS, grepl, x = said[["c_mean"]], fixed = TRUE)) &&
     grepl("662.287", said[["c_mean"]], fixed = TRUE) &&
     grepl("9.408941", said[["c_mean"]], fixed = TRUE))
ok("an unapproved request id is refused on the agent path",
   grepl("Invalid value", said[["c_badid"]]) && !grepl("662", said[["c_badid"]]))
ok("another design id is refused on the agent path",
   grepl("Invalid value", said[["c_baddesign"]]) && !grepl("662", said[["c_baddesign"]]))
ok("the other statistic's request is refused on the agent path",
   grepl("another statistic", said[["c_wrongstat"]]))

sent <- paste(bodies, collapse = "\n")
has <- function(x) any(purrr::map_lgl(unique(x), grepl, x = sent, fixed = TRUE))
# The check is shown to work on what the model did receive.
ok("the captured bodies are searchable", has("662.287") && has("design_proportion"))
ok("no name, school code or pupil value is in any request body",
   !has(c("zqpupil", survey_data$pupil)) && !has(as.character(survey_data$cds)) &&
     !has(as.character(survey_data$sname)) && !has(as.character(survey_data$name)))
ok("no weight is in any request body",
   !has(sprintf("%.2f", as.numeric(survey_data$pw))))
# No list of the outcome's or another measured column's values either: a whole
# row of the file would hold several of these together.
ok("no row of the file is in any request body",
   !any(purrr::map_lgl(seq_len(nrow(survey_data)), function(i) {
     all(purrr::map_lgl(c("api00", "api99", "meals", "enroll"), function(v) {
       grepl(paste0("\\b", survey_data[[v]][i], "\\b"), sent)
     }))
   })))
held_forms <- function(x) c(sprintf("%.7g", x), sprintf("%.4f", x), sprintf("%.3f", x))
ok("no number of the held row is in any request body",
   !has(unlist(purrr::map(c(held_raw$estimate, held_raw$se, held_raw$ci_low,
                            held_raw$ci_high, held_raw$moe), held_forms))))
held_line <- grep("r_held", strsplit(said[["c_held"]], "\n")[[1]], value = TRUE)
held_cells <- trimws(strsplit(held_line, "|", fixed = TRUE)[[1]])[-1]
names(held_cells) <- COLUMNS
ok("the held row the model got has NA for its numbers and its n",
   held_cells[["status"]] == "held" &&
     all(held_cells[c("estimate", "se", "ci_low", "ci_high", "moe", "df", "n")] == "NA"))

# --- an error planted inside a measure ----------------------------------------
kept <- estimate_request
estimate_request <- function(data, decl, request) {
  warning("WARNSECRET ", data$pupil[2])
  stop("ERRSECRET ", data$pupil[3])
}
calc <- calc_new(survey_data, decl, requests)
bodies <- talk(calc_agent(calc, client),
               list(measure_reply("c_err", "design_mean", "r_mean"), oa("done")))
planted <- tool_texts(bodies)[["c_err"]]
own <- calc_run(calc, "r_mean")
estimate_request <- kept
ok("a planted error reaches the model as a fixed sentence, without its text",
   grepl("stopped with an error", planted) &&
     !any(grepl("SECRET|zqpupil", bodies)))
ok("calc_run returns the same refusal, and nothing is logged",
   inherits(own, "est_refusal") && !grepl("SECRET|zqpupil", own$message) &&
     nrow(calc_log(calc)) == 0)

cat("All checks passed.\n")
