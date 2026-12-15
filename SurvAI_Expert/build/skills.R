# skills.R: writes the skills bank Claude Code loads from SurvAI_Expert/.claude/skills/<name>/SKILL.md.
#   Rerun after the library or www/reflexes/ change:  Rscript --no-init-file build/skills.R  (from SurvAI_Expert/)
# - survey-library: build/skills/survey-library.md with the library's counts (how to search from a shell).
# - survey-methodologist: build/skills/survey-methodologist.md around www/reflexes/answer.md and advise.md.
# - one topic skill per SKILL_AREAS entry, from the PUBLIC catalog only (documents of data/catalog/manifest.csv;
#   nothing from private_* files): when to use it (the vocabulary's definitions), verified formulas (general,
#   named, with symbols, found in SKILL_MIN_DOCS documents or more, rendering in KaTeX) as stored, each with
#   an R pattern from the library's code (keyword search, no call), the checks a methodologist makes (one
#   worker call per area, each check citing a passage given) and the searches to run.

suppressPackageStartupMessages({ source("app.R"); library(DBI); library(duckdb) })   # app.R no longer attaches DBI and duckdb
SKILL_DIR <- ".claude/skills"
SKILL_MAX_LINES <- 149L   # topic skills stay under 150 lines
SKILL_FORMULAS <- 6L
SKILL_MIN_DOCS <- 2L
SKILL_CODE_LINES <- 14L    # an R pattern longer than this is left out
SKILL_PASSAGES <- 30L      # passages the worker reads for an area's checks
SKILL_AREAS <- list(
  `sampling-design` = c("sampling frames", "coverage", "simple random sampling", "systematic sampling", "stratification",
    "sample allocation", "cluster sampling", "multistage sampling", "PPS sampling", "two-phase sampling", "area sampling",
    "multiple frames", "nonprobability sampling", "rare populations", "panel and longitudinal designs"),
  `sample-size-and-design-effects` = c("sample size determination", "design effect", "intraclass correlation", "cost models",
    "survey management and costs"),
  `estimation-and-variance` = c("Horvitz-Thompson estimation", "ratio estimation", "regression and GREG estimation",
    "domain estimation", "means, totals and proportions", "confidence intervals", "quantiles", "Taylor linearization",
    "replication variance methods", "finite population correction", "degrees of freedom", "variance components"),
  `weighting-and-calibration` = c("base weights", "nonresponse adjustment", "response propensity", "poststratification",
    "raking", "calibration", "weight trimming"),
  `nonresponse-and-missing-data` = c("imputation", "multiple imputation", "item nonresponse", "missing data mechanisms",
    "response rates", "nonresponse bias", "responsive and adaptive design", "paradata", "incentives", "contact and recruitment"),
  `measurement-and-questionnaire-design` = c("interviewer effects", "mode effects", "mixed-mode surveys", "web surveys",
    "telephone surveys", "face-to-face surveys", "question wording", "response scales", "cognitive response process",
    "satisficing", "social desirability", "context and order effects", "pretesting and cognitive interviewing",
    "reliability", "validity", "measurement error models", "latent variable models"),
  `total-survey-error-and-data-quality` = c("TSE framework", "mean squared error", "data quality", "coding and editing",
    "record linkage", "administrative data", "found and big data", "web scraping and APIs", "privacy and disclosure"),
  `modelling-survey-data` = c("survey-weighted regression", "linear regression", "regression diagnostics", "logistic regression",
    "generalized linear models", "multilevel models", "GEE", "survival analysis", "categorical data analysis",
    "small area estimation", "MRP", "Bayesian inference"),
  `causal-inference-and-machine-learning` = c("causal inference", "experimental design", "model selection and cross-validation",
    "trees and ensembles", "regularization", "clustering", "neural networks", "text analysis", "model evaluation metrics",
    "interpretable ML", "algorithmic fairness", "dimension reduction"))
CHECKS_SYSTEM <- paste(
  "You write the checklist a survey methodologist works through for one area of survey methodology, from course",
  "passages. Use only what the passages say. Give 6 to 8 checks, each one imperative sentence under 25 words that",
  "says what to verify and why, each with the id of the passage it comes from, copied exactly as given.",
  'Reply with JSON only: {"checks": [{"check": "...", "passage": "..."}]}.')
CHECKS_SCHEMA <- list(type = "object", additionalProperties = FALSE, required = list("checks"), properties = list(checks = list(
  type = "array", items = list(type = "object", additionalProperties = FALSE, required = list("check", "passage"),
                               properties = list(check = list(type = "string"), passage = list(type = "string"))))))

con <- store_con()                 # the searches, as the app makes them
db <- store_connect(STORE_PATH)    # the SQL below
# Public documents: manifest.csv lists the private ones too; their markdown file names start with private_.
man <- utils::read.csv("data/catalog/manifest.csv", colClasses = "character", encoding = "UTF-8")
pub <- man$id[!str_starts(basename(man$markdown), "private_")]
private_ids <- setdiff(man$id, pub)
vocab <- read_vocab() |> filter(facet == "topic")
stopifnot("an area names a topic the vocabulary does not have" = all(unlist(SKILL_AREAS) %in% vocab$value))
topic_of <- dbGetQuery(db, "SELECT passage_id, value FROM passage_tags WHERE facet = 'topic'")
Fm <- dbGetQuery(db, "SELECT formula_id, group_id, doc_id, passage_id, name, latex, symbols, role, general FROM formulas") |>
  filter(doc_id %in% pub)
best <- Fm |> group_by(group_id) |> mutate(docs = n_distinct(doc_id)) |> ungroup() |> arrange(formula_id) |>
  distinct(group_id, .keep_all = TRUE) |>
  filter(coalesce(general, FALSE), role != "other", nzchar(coalesce(name, "")), nzchar(coalesce(symbols, "")), docs >= SKILL_MIN_DOCS)
r_code <- dbGetQuery(db, "SELECT code_id FROM code WHERE language = 'r' AND usable AND runnable")$code_id
worker <- profile_model(MODEL_PROFILE, "worker")
key <- profile_key()
calls <- 0L
usd <- 0

write_skill <- function(name, description, body) {
  dir.create(file.path(SKILL_DIR, name), recursive = TRUE, showWarnings = FALSE)
  txt = unlist(str_split(c("---", paste0("name: ", name), sprintf('description: "%s"', str_replace_all(description, '"', "'")), "---", "", body), "\n"))
  writeLines(txt, file.path(SKILL_DIR, name, "SKILL.md"), useBytes = TRUE)
  tibble(skill = name, lines = length(txt))
}
fill <- function(template, values) reduce2(names(values), values, function(t, k, v) str_replace_all(t, fixed(paste0("{{", k, "}}")), v),
                                           .init = paste(readLines(template, encoding = "UTF-8"), collapse = "\n"))

# An area's formulas, most documents first (one per name), each with the first short public R block a
#   keyword search of its name finds.
area_formulas <- function(tp) {
  f = best |> filter(group_id %in% Fm$group_id[Fm$passage_id %in% topic_of$passage_id[topic_of$value %in% tp]]) |>
    arrange(desc(docs), formula_id) |> distinct(str_to_lower(name), .keep_all = TRUE) |> head(3L * SKILL_FORMULAS) |>
    filter(!is.na(map_chr(latex, kx))) |> head(SKILL_FORMULAS)
  f$code = map_chr(f$name, function(q) {
    k = search_library(con, q, k = c(passages = 0L, formulas = 0L, code = 20L), mode = "keyword", rerank = FALSE)$code
    k = k |> filter(doc_id %in% pub, code_id %in% r_code, str_count(code, "\n") < SKILL_CODE_LINES)
    if (nrow(k)) sprintf("R pattern (%s; [%s]):\n\n```r\n%s\n```", coalesce(k$task[1], ""), k$passage_id[1], k$code[1]) else NA_character_
  })
  f |> mutate(code = if_else(duplicated(code), NA_character_, code))
}

# The checks, from the area's public passages (one worker call; none when the call or its reply fails).
area_checks <- function(name, tp) {
  P = search_library(con, tp, k = c(passages = 3L * SKILL_PASSAGES, formulas = 0L, code = 0L), question = "", tags = list(kind = "guidance"),
                     mode = "keyword", rerank = FALSE)$passages |> filter(doc_id %in% pub) |> head(SKILL_PASSAGES)
  user = paste0("Area: ", name, "\nTopics: ", paste(tp, collapse = ", "), "\n\nPassages:\n\n",
                paste0("[", P$passage_id, "] ", P$heading_path, "\n", P$description, "\n", str_sub(P$text, 1L, 600L), collapse = "\n\n"))
  calls <<- calls + 1L
  r = tryCatch(call_model(worker, "skill", CHECKS_SYSTEM, user, key, CHECKS_SCHEMA), error = function(e) { message(name, ": ", conditionMessage(e)); NULL })
  usd <<- usd + (attr(r, "usage")$usd %||% 0)
  ck = tryCatch(bind_rows(parse_json_reply(r)$checks), error = function(e) tibble())
  if (!nrow(ck)) return(character())
  ck |> filter(passage %in% P$passage_id) |> transmute(line = sprintf("- %s [%s]", str_squish(check), passage)) |> pull(line)
}

topic_skill <- function(name, tp) {
  title = str_to_sentence(str_replace_all(name, "-", " "))
  def = vocab |> filter(value %in% tp)
  f = area_formulas(tp)
  blocks = pmap(list(f$name, f$latex, f$symbols, f$passage_id, f$docs, f$code), function(n, l, s, p, d, k)
    c(sprintf("### %s", n), "", "$$", l, "$$", "", paste0("Symbols: ", s, "."), sprintf("Source: [%s] (in %d documents).", p, d), "",
      if (!is.na(k)) c(k, "")) |> str_split("\n") |> unlist())
  checks = area_checks(title, tp)
  head = c(sprintf("# %s", title), "", "Generated by build/skills.R from the public catalog; do not edit by hand.", "",
           "## When to use", "", "Use this skill for questions and work on:", "",
           sprintf("- **%s**: %s", def$value, str_trunc(def$definition, 150)), "")
  tail = c("## Checks a methodologist makes", "", if (length(checks)) checks else "- (none written: the call failed; rerun build/skills.R)", "",
           "## Search for more", "", "Run from SurvAI_Expert/ (see the survey-library skill):", "", "```bash",
           sprintf('Rscript --no-init-file build/ask.R search "%s"', head(c(tp, f$name), 8L)), "```")
  tail = unlist(str_split(tail, "\n"))
  room = SKILL_MAX_LINES - 5L - length(head) - length(tail) - 2L
  fit = cumsum(lengths(blocks)) <= room
  write_skill(name, sprintf("Survey methodology, %s: %s. Key formulas with symbols, R patterns from the library, methodologist checks and searches.",
                            str_to_lower(title), paste(tp, collapse = ", ")),
              c(head, "## Key formulas", "", unlist(blocks[fit]), tail))
}

counts <- c(docs = length(pub), passages = sum(dbGetQuery(db, "SELECT doc_id FROM passages")$doc_id %in% pub),
            formulas = nrow(Fm), code = sum(dbGetQuery(db, "SELECT doc_id FROM code WHERE usable")$doc_id %in% pub))
made <- bind_rows(
  write_skill("survey-library", paste("Search the SurvAI survey methodology library from a shell (build/ask.R search or ask) and cite",
                                      "its passages. Use before answering any survey sampling, weighting, variance, nonresponse or",
                                      "questionnaire question, or writing survey R code."),
              fill("build/skills/survey-library.md", map_chr(counts, function(n) format(n, big.mark = ",")))),
  write_skill("survey-methodologist", paste("Answer and advise as a survey methodologist with the Total Survey Error lens: the rules",
                                            "SurvAI's adviser follows (citations, formulas, R code in survey/srvyr, advice headings)."),
              fill("build/skills/survey-methodologist.md", c(answer = read_reflex("answer.md"), advise = read_reflex("advise.md")))),
  imap(SKILL_AREAS, function(tp, name) topic_skill(name, tp)) |> list_rbind())
dbDisconnect(db, shutdown = TRUE)
leaks <- keep(list.files(SKILL_DIR, "SKILL[.]md$", recursive = TRUE, full.names = TRUE), function(f)
  any(str_detect(paste(readLines(f, encoding = "UTF-8"), collapse = "\n"), fixed(paste0(private_ids, "#")))))
if (length(leaks)) { unlink(leaks); stop("A private document reached these skills, now deleted: ", paste(leaks, collapse = ", "), call. = FALSE) }
print(as.data.frame(made))
message(sprintf("Skills written to %s: %d; worker calls: %d (%s), about %.4f USD.", SKILL_DIR, nrow(made), calls, worker$id, usd))
long <- made$skill[made$lines > SKILL_MAX_LINES & made$skill %in% names(SKILL_AREAS)]
if (length(long)) warning("Topic skills over ", SKILL_MAX_LINES, " lines: ", paste(long, collapse = ", "))
