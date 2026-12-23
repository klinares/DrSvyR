# ask.R: the library from a shell, for people and for Claude Code (the survey-library skill).
#   Rscript --no-init-file build/ask.R search "<query>"    search, no chat call (at most one embedding call):
#                                                          passages, formulas with their LaTeX, R code
#   Rscript --no-init-file build/ask.R ask "<question>"    the app's pipeline: plan, search, rerank, answer, check
#                                                          (3 chat calls)
# Run from SurvAI_Expert/. The profile is SURVAI_PROFILE (unset: app.R's default); the key is the variable it names.
# Citations: a passage id (source/folder/document#p0012) names the document and the place in it.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 2L || !args[1] %in% c("search", "ask")) stop('Usage: Rscript --no-init-file build/ask.R search|ask "<text>"', call. = FALSE)
suppressPackageStartupMessages(source("app.R"))
con <- store_con()   # the memory store, as the app reads it
text <- paste(args[-1], collapse = " ")

if (args[1] == "search") {
  r <- search_library(con, text, rerank = FALSE)
  P <- r$passages
  writeLines(c(
    sprintf("# Search: %s\n\nMode: %s%s. Cite a result by its id in brackets.", text, r$mode, if (length(r$note)) paste0(" (", r$note, ")") else ""),
    "\n## Passages\n",
    if (nrow(P)) sprintf("[%s] %s | %s | %s\n%s\n", P$passage_id, P$title, P$heading_path, P$pages,
                         str_trunc(str_squish(P$text), 700)),
    "## Formulas\n",
    if (nrow(r$formulas)) with(r$formulas, sprintf("[%s] %s\n$$ %s $$\nSymbols: %s\n", passage_id, coalesce(name, ""), latex, coalesce(symbols, ""))),
    "## R code\n",
    if (nrow(r$code)) with(r$code, sprintf("[%s] %s (packages: %s)\n```r\n%s\n```\n", passage_id, coalesce(task, ""), coalesce(packages, ""), code))))
}

if (args[1] == "ask") {
  r <- ask(text, con = con)
  rn <- renumber_sources(r$answer, r$gathered)
  Fm <- rn$gathered$formulas
  a <- str_replace_all(rn$answer, FORMULA_TOKEN_RX, function(m) map_chr(m, function(one) {
    i <- match(str_match(one, FORMULA_TOKEN_RX)[, 2], Fm$fid)
    if (is.na(i)) one else paste0("\n$$ ", Fm$latex[i], " $$\n")
  }))
  S <- rn$cited
  ck <- r$checks
  writeLines(c(
    sprintf("# %s\n\nMode: %s; search: %s%s; %d calls, about %.4f USD.\n", text, r$mode, r$retrieval$mode,
            if (isTRUE(r$retrieval$reranked)) " + rerank" else "", r$calls, r$usd),
    a, "\n## Sources\n",
    if (nrow(S)) sprintf("[%s] %s | %s | %s  (%s)", S$label, S$title, S$heading, S$pages, S$passage_id),
    sprintf("\nChecks: %d of %d sentences uncited; citations valid: %s; code parses: %s; functions not found: %s",
            ck$uncited, ck$units, ck$cites_valid, ck$code_parses, if (length(ck$unverified)) paste(ck$unverified, collapse = ", ") else "none")))
}
