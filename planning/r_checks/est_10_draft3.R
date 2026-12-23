# est_10_draft3.R - runs behind draft 3 of page 19, after the final check of draft 2. Template read only.
# No model is called: a stub stands in. api data and invented values only. No loops.
suppressPackageStartupMessages({library(shiny); library(bslib); library(survey); library(purrr)})
data(api)
setwd("D:/repos/DrSvyR/template")
walk(c("R/fields.R", "R/llm.R", "R/chat.R"), source)
say <- function(...) cat(..., "\n")
f <- function(x, d = 6) paste(format(as.numeric(x), digits = d, scientific = FALSE, trim = TRUE), collapse = " / ")
ok <- function(value, state) character(0)
yn <- function(state) c("yes", "no", "not_known")
fld <- function(id, type = "text", stage = "design", gated = FALSE, ...)
  list(id = id, card = "a", label = id, ask = paste0(id, "?"), type = type, check = ok, gated = gated, needs = NULL, required = TRUE, stage = stage, ...)
new <- function(fields) reactiveValues(fields = fields_init(fields), chat_log = list(), log = list())
drive <- function(fields, ask, body, ...) {
  state <- new(fields); out <- NULL
  testServer(mod_chat_server, args = list(state = state, fields = fields, facts = function(s) "", ask = ask, ...),
             { session$flushReact(); out <<- body(state, session) }); out
}
said <- function(state) paste(map_chr(isolate(state$chat_log), "text"), collapse = " || ")

say("== 1 closed-list design fields and the chat ==")
typed_only <- function(value, state) { said <- map_chr(keep(isolate(state$chat_log), ~ identical(.x$who, "you")), "text")
  if (!any(map_lgl(said, ~ all(verbatim_words(value) %in% verbatim_words(.x))))) "Type the value yourself." else character(0) }
closed <- function(value, state) "Answer this one on its card. The chat cannot fill it."
set_yes <- function(p, s) list(type = "set", text = "Setting it.", field = "calibrated", value = "yes")
talk <- function(state, session) { session$setInputs(chat_user_input = "yes"); session$setInputs(chat_user_input = "what next")
  field_slot(state, "calibrated")$value %||% "nothing" }
cal <- function(chk) list(fld("calibrated", "choice", choices = yn, chat_check = chk))
say("draft 2's typed-only check, 'yes' typed once, then 'what next': field holds", drive(cal(typed_only), set_yes, talk))
say("closed check, same talk: field holds", drive(cal(closed), set_yes, talk))
two <- list(fld("row_is"), fld("calibrated", "choice", choices = yn, chat_check = closed))
also <- function(p, s) list(type = "set", text = "Both.", field = "row_is", value = "school", also = list(list(field = "calibrated", value = "yes")))
say("closed check, value slipped in through 'also':", drive(two, also, function(state, session) {
  session$setInputs(chat_user_input = "one school, yes"); paste("row_is", field_slot(state, "row_is")$value %||% "nothing", ", calibrated", field_slot(state, "calibrated")$value %||% "nothing") }))
nk <- function(...) list(fld("documented_cases", chat_check = closed, ...))
set_nk <- function(p, s) list(type = "set", text = "Unknown then.", field = "documented_cases", value = "not_known")
hold <- function(state, session) { session$setInputs(chat_user_input = "what next"); field_slot(state, "documented_cases")$value %||% "nothing" }
say("closed text field that declares unknown = 'not_known', chat sets not_known: field holds", drive(nk(unknown = "not_known"), set_nk, hold))
say("closed text field without the unknown part, same talk: field holds", drive(nk(), set_nk, hold))
isolate({ F <- cal(closed); s <- new(F); say("your own control on the closed field: problems", length(field_set(s, F, "calibrated", "yes")), ", field holds", field_value(s, "calibrated")) })
point <- function(p, s) list(type = "point", text = "See the calibration card.", card = "a")
say("the chat may still point to the card: opened", drive(cal(closed), point, function(state, session) { session$setInputs(chat_user_input = "where?"); isolate(state$open_card) }))

say("\n== 2 what R itself writes into the chat ==")
note <- "Approved by J. Doe, 3 May"
own <- list(fld("approval_note", stage = "data", own_box = TRUE), fld("weights", stage = "data"))
quiet <- function(p, s) list(type = "explain", text = "Noted.")
say("note in an own_box field: chat holds the name:", drive(own, quiet, function(state, session) { field_set(state, own, "approval_note", note); session$flushReact(); grepl("J. Doe", said(state)) }))
stamped <- list(fld("source_stamp", stage = "data"), fld("weights", stage = "data"))
say("note held outside the fields, with a stamp: chat holds the name:", drive(stamped, quiet, function(state, session) { field_set(state, stamped, "source_stamp", "3fa9c1", by = "R"); field_set(state, stamped, "weights", "pw"); session$flushReact(); grepl("J. Doe", said(state)) }))
W <- list(fld("weights"))
cover <- function(state, stage) c(weights = "given: see the card")
changed <- function(state, session) { field_set(state, W, "weights", "SECRETCOL"); session$flushReact(); first <- grepl("SECRETCOL", said(state))
  session$setInputs(approve = 1); field_set(state, W, "weights", "other"); session$flushReact(); c(summary = first, after_a_change = grepl("SECRETCOL", said(state))) }
say("a column name in the summary, no summary_extra / after a change:", drive(W, quiet, changed)); say("the same with fixed words from summary_extra:", drive(W, quiet, changed, summary_extra = cover))
summaries <- function(state) sum(grepl(SUMMARY_HEAD, map_chr(isolate(state$chat_log), "text"), fixed = TRUE))
count2 <- function(state, session) { field_set(state, W, "weights", "SECRETCOL"); session$flushReact(); session$setInputs(approve = 1); field_set(state, W, "weights", "other"); session$flushReact()
  c(summaries = summaries(state), approval_holds = isolate(approval_holds(state, W, "design"))) }
say("   with fixed words, after the change (1 summary means R did not show the change):"); print(drive(W, quiet, count2, summary_extra = cover))
coded <- function(state, stage) c(weights = paste("given, code", substr(rlang::hash(field_slot(state, "weights")$value), 1, 6)))
say("with words that change with the value:", drive(W, quiet, changed, summary_extra = coded))
Z <- list(fld("design_stamp"))
stamp <- function(state, session) { field_set(state, Z, "design_stamp", rlang::hash("SECRETCOL"), by = "R"); session$flushReact(); session$setInputs(approve = 1); field_set(state, Z, "design_stamp", rlang::hash("other"), by = "R"); session$flushReact()
  c(summaries = summaries(state), name_in_chat = grepl("SECRETCOL", said(state))) }
say("with the name held outside the fields and only a stamp inside:"); print(drive(Z, quiet, stamp))

say("\n== 3 a tool-drawn control checks before field_set() ==")
isolate({ t <- fld("title", stage = "report"); s <- new(list(t)); ns <- NS("x")
  btn <- function(control) grepl("use_title", as.character(field_ui(ns, t, s, control = control)))
  say("shared button drawn with the default input:", btn(NULL), " with the tool's own control:", btn(tags$div("mine")))
  pasted <- "id,age\n1017,44"; looks <- function(v) grepl("\n", v); if (!looks(pasted)) field_set(s, list(t), "title", pasted)
  say("refused by the tool first: entries in the shared log", length(s$log)) })

est <- function(d, m = ~api00) { a <- svymean(m, d, na.rm = TRUE); c(coef(a), SE(a), degf(d)) }
tot <- function(d, m = ~enroll) { a <- svytotal(m, d, na.rm = TRUE); c(coef(a), SE(a), degf(d)) }
say("\n== 4 a certainty cluster that was taken whole (apiclus1's largest district, weight 1, invented) ==")
z <- apiclus1; big <- as.integer(names(which.max(table(z$dnum)))); ce <- z$dnum == big; z$w <- ifelse(ce, 1, z$pw); z$st <- ifelse(ce, "certain", "rest")
z$n1 <- ifelse(ce, 1, 756); z$u <- ifelse(ce, paste("s", z$snum), paste("d", z$dnum)); z$nu <- ifelse(ce, sum(ce), 756)
keep1 <- svydesign(ids = ~dnum, strata = ~st, weights = ~w, fpc = ~n1, data = z); rowsu <- svydesign(ids = ~u, strata = ~st, weights = ~w, fpc = ~nu, data = z)
say("schools in it", sum(ce), "; single-cluster option", getOption("survey.lonely.psu"))
say("the cluster stays the one unit, population size 1: whole file", f(est(keep1)), " group inside it", f(est(subset(keep1, st == "certain"))))
say("its rows as units, fraction 1:                     whole file", f(est(rowsu)), " group inside it", f(est(subset(rowsu, st == "certain"))))

say("\n== 5 the old stratum's size with and without the marked cluster (apiclus2, one weight raised as in run 07) ==")
b2 <- as.integer(names(which.max(table(apiclus2$dnum)))); k <- apiclus2; c2 <- k$dnum == b2; k$st <- ifelse(c2, "certain", "rest"); k$w9 <- ifelse(c2, k$pw * 10, k$pw)
size <- function(N) { k$u <- ifelse(c2, paste("s", k$snum), paste("d", k$dnum)); k$g1 <- ifelse(c2, k$fpc2, N); k$g2 <- ifelse(c2, 1, k$fpc2)
  est(svydesign(ids = ~u + snum, strata = ~st, weights = ~w9, fpc = ~g1 + g2, data = k)) }
say("size 756 (marked cluster taken out)", f(size(756)), " size 757 (left in)", f(size(757)), " an invented small stratum: 49", f(size(49)), " 50", f(size(50)))
say("counts: as declared", length(unique(k$dnum)), "clusters in 1 stratum; as rebuilt", length(unique(ifelse(c2, paste("s", k$snum), paste("d", k$dnum)))), "units in 2 strata")

say("\n== 6 two independent samples in one file: round as a stratum or not (apiclus1 and apiclus2 stacked, one stage, no fpc) ==")
one <- function(d, r) data.frame(y = d$api00, e = d$enroll, cl = d$dnum, w = d$pw, r = r); a1 <- one(apiclus1, 1); a2 <- one(apiclus2, 2); st <- rbind(a1, a2)
A1 <- svydesign(ids = ~cl, weights = ~w, data = a1); A2 <- svydesign(ids = ~cl, weights = ~w, data = a2)
say("district codes that appear in both rounds:", length(intersect(a1$cl, a2$cl)))
se <- function(d) c(SE(svytotal(~e, d, na.rm = TRUE)), degf(d))
say("total enrolment, by hand, root of the summed variances:", f(c(sqrt(se(A1)[1]^2 + se(A2)[1]^2), degf(A1) + degf(A2))))
say("round added to the strata:", f(se(svydesign(ids = ~cl, strata = ~r, weights = ~w, data = st, nest = TRUE))))
say("round not a stratum, codes kept apart:", f(se(svydesign(ids = ~interaction(r, cl, drop = TRUE), weights = ~w, data = st))))
sm <- function(d) c(SE(svymean(~y, d)), degf(d))
say("mean score: round a stratum", f(sm(svydesign(ids = ~cl, strata = ~r, weights = ~w, data = st, nest = TRUE))), " not", f(sm(svydesign(ids = ~interaction(r, cl, drop = TRUE), weights = ~w, data = st))))

say("\n== 7 Match on a group that 16 rule 1 holds back ==")
D1 <- svydesign(ids = ~dnum, weights = ~pw, fpc = ~fpc, data = apiclus1); hs <- subset(D1, stype == "H")
say("high schools in apiclus1: cases", nrow(hs$variables), "; draft 2 would have shown", f(est(hs)), "; under rule 1:", if (nrow(hs$variables) < 30) "held back, not compared, not shown" else "compared")

say("\n== 8 cells for the suppression test, test threshold 10 (apistrat, school type by award eligibility) ==")
tb <- table(apistrat$stype, apistrat$awards); print(addmargins(tb)); say("cells under 10:", sum(tb < 10))
t1 <- table(apiclus1$stype, apiclus1$awards); print(addmargins(t1)); small <- t1 < 10
lone <- small & (outer(rowSums(small), rep(1, ncol(small))) == 1 | outer(rep(1, nrow(small)), colSums(small)) == 1)
say("cells under 10:", sum(small), "; of these, how many can be found from a row or column total if only cells under 10 are hidden:", sum(lone))
