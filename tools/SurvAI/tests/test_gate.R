# test_gate.R: shared files, data reading, the dictionary and the microdata gate.
# No model is called. From inside SurvAI/:
#   Rscript --no-init-file tests/test_gate.R

source("tests/load.R")

# --- shared files ---------------------------------------------------------
shared <- c("R/shell.R", "R/fields.R", "R/chat.R", "R/llm.R", "R/report.R",
            "www/drsvyr.css", "www/reflexes/interviewer.md", "tests/contract.R")
ok("the eight shared files have the template's md5",
   all(file.exists(shared)) &&
     identical(unname(tools::md5sum(shared)),
               unname(tools::md5sum(file.path("..", "..", "template", shared)))))

# --- errors ---------------------------------------------------------------
secret <- "SECRET123"
said <- gate_error(simpleError(paste("bad value", secret)), "read data")
ok("gate_error() drops the message and names the step",
   !grepl(secret, said) && grepl("read data", said))
refusal <- gate_try(stop("bad value ", secret), "estimate")
ok("gate_try() returns a refusal without the planted value",
   inherits(refusal, "est_refusal") && isTRUE(refusal$refused) &&
     !any(grepl(secret, unlist(refusal))))
ok("gate_try() returns the value when nothing fails", identical(gate_try(1 + 1, "add"), 2))
output <- textConnection("printed", "w")
sink(output)
sink(output, type = "message")
quiet <- gate_try({
  message("planted ", secret)
  warning("planted ", secret)
  stop(secret)
}, "s")
sink(type = "message")
sink()
close(output)
ok("gate_try() lets no planted message or warning through",
   inherits(quiet, "est_refusal") && !any(grepl(secret, printed)))
ok("error text from elsewhere is cleaned",
   !grepl(secret, gate_text(paste0("value '", secret, "' not found"),
                            data.frame(id = c(secret, "B222", "C333")), origin = "error")))

origins <- c("error", "user", "model", "store", "report_doc", "skill", "prompt", "table")

# --- NHANES ---------------------------------------------------------------
nhanes_file <- nhanes_path()
if (!is.null(nhanes_file)) {
  nhanes <- survey_read(nhanes_file)
  sentence <- "There are 2 PSUs in each of 15 strata, 9,544 cases"
  ok("NHANES: a design sentence passes unchanged for every origin",
     all(map_lgl(origins, \(o) identical(gate_text(sentence, nhanes, origin = o), sentence))))
  seqn <- sprintf("%.0f", nhanes$SEQN[1234])
  ok("NHANES: a respondent number is removed from user text",
     identical(gate_text(paste("case", seqn, "looks odd"), nhanes, origin = "user"),
               "case [removed] looks odd"))
  weight <- sprintf("%.7g", nhanes$WTMEC2YR[nhanes$WTMEC2YR > 0][1])
  ok("NHANES: a declared weight value is removed",
     !grepl(weight, gate_text(paste("weight", weight), nhanes, origin = "model",
                              identifiers = "WTMEC2YR"), fixed = TRUE))
  long <- rep(paste(sentence, "and case", seqn), 50)
  seconds <- system.time(gate_text(long, nhanes, origin = "model"))[["elapsed"]]
  ok(sprintf("NHANES: 50 sentences gated in %.1f seconds (under 15)", seconds), seconds < 15)
  columns <- gate_columns(nhanes)
  ok("NHANES: gate_columns() holds no respondent number and caps distinct at 100+",
     !any(grepl(seqn, unlist(columns), fixed = TRUE)) &&
       columns$n_distinct[columns$name == "SEQN"] == "100+")
}

# --- api ------------------------------------------------------------------
data(api, package = "survey")
sentence <- "Type E schools answered Yes and the others answered No."
ok("api: a sentence holding E, Yes and No is unchanged",
   all(map_lgl(origins, \(o) identical(gate_text(sentence, apistrat, origin = o), sentence))))

# --- planted values -------------------------------------------------------
n <- 40
planted <- data.frame(
  household = sprintf("HH-%05d-Q", seq_len(n)),
  full_name = sprintf("Zelda Quistgaard %02d", seq_len(n)),
  person = 7310000 + seq_len(n),
  school = factor(rep(c("Brackenfold Academy", "Vellumbridge"), n / 2)),
  region = rep(c("North", "South"), n / 2),
  age = rep(20:29, 4),
  wt = seq(101.25, by = 1.5, length.out = n))
attr(planted$age, "label") <- "Age in years"
code <- planted$household[7]
text <- paste0("Household ", code, " is large.")
ok("a household code is removed from user text",
   identical(gate_text(text, planted, origin = "user"), "Household [removed] is large."))
ok("a household code is removed from model text",
   identical(gate_text(text, planted, origin = "model"), "Household [removed] is large."))
ok("a household code is left alone in store text",
   identical(gate_text(text, planted, origin = "store"), text))
ok("a value of several words is removed",
   identical(gate_text("Ask zelda quistgaard 07, please", planted, origin = "user"),
             "Ask [removed], please"))
ok("a run of 7 digits is removed with no data",
   identical(gate_text("phone 30155501234 now", origin = "user"), "phone [removed] now"))
ok("a longer token that only contains a value is kept",
   identical(gate_text("Northern", planted, origin = "user"), "Northern"))
ok("keep labels and column names survive",
   identical(gate_text("household school: Brackenfold Academy, region North", planted,
                       origin = "model", keep = c("Brackenfold Academy", "North")),
             "household school: Brackenfold Academy, region North"))
ok("without keep the same labels are removed",
   identical(gate_text("Brackenfold Academy is North", planted, origin = "model"),
             "[removed] is [removed]"))
ok_error("gate_text() without origin stops", gate_text(text, planted), "origin")
ok("a code typed with non-breaking hyphens is removed",
   identical(gate_text(gsub("-", "\u2011", text), planted, origin = "user"),
             "Household [removed] is large."))
born <- data.frame(dob = rep(as.Date(c("1961-03-05", "1975-11-30")), 3))
ok("a date of birth is removed",
   identical(gate_text("born 1961-03-05.", born, origin = "user"), "born [removed]."))

# --- labelled types -------------------------------------------------------
ages <- haven::labelled(c(23, 41, 99, 99, 23, 41), c(Refused = 99))
sexes <- haven::labelled(c(1, 2, 1, 2, 1, 2), c(Male = 1, Female = 2))
typed <- tibble(age = ages, sex = sexes)
ok("a number with only a missing code labelled is a number",
   identical(gate_columns(typed)$type, c("number", "category")))
typed_file <- tempfile(fileext = ".yaml")
dictionary_write(typed, typed_file, "survey")
ok("its value labels are still written",
   identical(yaml::read_yaml(typed_file)$tables[[1]]$columns[[1]]$values, list(Refused = 99L)))

values <- c(planted$household, planted$full_name, as.character(planted$person),
            levels(planted$school), "North", "South", sprintf("%.15g", planted$wt))
holds_none <- function(x) !any(map_lgl(values, \(v) any(grepl(v, x, fixed = TRUE))))
ok("gate_columns() holds no planted value", holds_none(unlist(gate_columns(planted))))
dictionary <- tempfile(fileext = ".yaml")
dictionary_write(planted, dictionary, "survey")
ok("a written dictionary holds no planted value", holds_none(readLines(dictionary)))
ok("a written dictionary has no problems",
   identical(dictionary_problems(dictionary), character()) && !has_metric_definitions(dictionary))

# --- estimates ------------------------------------------------------------
estimates <- tibble(group = c("overall", "a", "b"), estimate = c(.5, .4, .9), se = .1,
                    ci_low = .3, ci_high = .6, moe = .2, df = 15, n = c(8, 7, 120),
                    n_missing = c(0, 25, 3), n_eff = c(8, 6, 100),
                    status = c("shown", "held", "review"))
gated <- gate_estimates(estimates)
ok("a held row loses its numbers",
   all(is.na(gated[2, c("estimate", "se", "ci_low", "ci_high", "moe", "df", "n", "n_missing", "n_eff")])))
ok("small counts read 'fewer than 10', the overall n excepted",
   identical(gated$n, c("8", NA, "120")) &&
     identical(gated$n_missing, c("fewer than 10", NA, "fewer than 10")) &&
     identical(gated$estimate, c(.5, NA, .9)))

domain <- tibble(request_id = c("r1", "r1", "r2"), group = "overall", n = c(4, 40, 4),
                 status = c("held", "shown", "shown"))
ok("an overall row of a domain request does not show a small n",
   identical(gate_estimates(domain, domain_ids = "r1")$n, c(NA, "40", "4")))
ok("a small domain's shown overall row reads 'fewer than 10'",
   identical(gate_estimates(domain, domain_ids = "r2")$n, c("4", "40", "fewer than 10")))

# --- csv codes ------------------------------------------------------------
coded <- tempfile(fileext = ".csv")
clusters <- sprintf("123456789012345%02d", 1:40)
writeLines(c("cluster,stratum,y,count",
             paste(clusters, rep(c("01", "1"), 20), "0.12345678901234567", seq_len(40), sep = ",")),
           coded)
read <- survey_read(coded)
ok("17-digit cluster codes keep their distinct count",
   is.character(read$cluster) && length(unique(read$cluster)) == 40)
ok("'01' and '1' stay distinct", identical(sort(unique(read$stratum)), c("01", "1")))
ok("a 17-significant-digit decimal column stays numeric",
   is.double(read$y) && is.integer(read$count))

# --- csv field counts -----------------------------------------------------
csv_of <- function(lines) {
  file <- tempfile(fileext = ".csv")
  writeLines(lines, file)
  file
}
header <- "id,stratum,psu,wt,y"
rows <- paste(1:8, rep(1:2, each = 4), rep(1:2, 4), 101:108, 1:8, sep = ",")
ok_error("a trailing comma on every row is refused",
         survey_read(csv_of(c(header, paste0(rows, ",")))), "fields")
ok_error("one stray comma after line 5 is refused",
         survey_read(csv_of(c(header, rows[1:6], "7,1,5,000,107,7", rows[8]))), "fields")
ok_error("a row with a field too few is refused",
         survey_read(csv_of(c(header, rows[1:7], "8,2,2,108"))), "fields")
quoted <- survey_read(csv_of(c("id,\"name, full\",note", "1,\"a, b\",\"first", "second, third\"",
                               "2,c,d")))
ok("a quoted comma and a quoted line break still read",
   identical(dim(quoted), c(2L, 3L)) && identical(quoted[["name, full"]], c("a, b", "c")) &&
     identical(quoted$note, c("first\nsecond, third", "d")))
marked <- csv_of(c("\ufeff\"a,b\",c", "1,2"))
ok("a byte order mark and an apostrophe or # in a value still read",
   identical(names(survey_read(marked)), c("a,b", "c")) &&
     identical(survey_read(csv_of(c("a,b", "O'Brien,# 4")))$b, "# 4"))

# --- data_id --------------------------------------------------------------
csv <- tempfile(fileext = ".csv")
utils::write.csv(planted, csv, row.names = FALSE)
first <- survey_read(csv)
ok("data_id() is equal for two reads", identical(data_id(first), data_id(survey_read(csv))))
ok("data_id() has the stated form", grepl("^f-[0-9a-f]{10}$", data_id(first)))
ok("data_id() differs after one row is removed", data_id(first) != data_id(first[-1, ]))
ok_error("survey_read() refuses another format", survey_read("x.xlsx"), "sas7bdat")

# --- definitions are refused ----------------------------------------------
head_lines <- c("$version: 0.1.0", "tables:")
listed <- tempfile(fileext = ".yaml")
writeLines(c(head_lines, "- name: survey", "  columns:", "  - name: age", "    type: number",
             "  definitions:", "  - name: mean_age", "    expr: avg(age)", "    description: mean"),
           listed)
keyed <- tempfile(fileext = ".yaml")
writeLines(c(head_lines, "  survey:", "    definitions:", "      mean_age:",
             "        expr: avg(age)"), keyed)
ok("definitions in list form are refused",
   has_metric_definitions(listed) && any(grepl("definitions", dictionary_problems(listed))))
ok("definitions in name-keyed form are refused",
   has_metric_definitions(keyed) && any(grepl("definitions", dictionary_problems(keyed))))
ok("metrics and measures are refused too", all(map_lgl(c("metrics", "measures"), \(key) {
  file <- tempfile(fileext = ".yaml")
  writeLines(c(head_lines, "- name: survey", "  columns:", "  - name: age", paste0(key, ": []")), file)
  has_metric_definitions(file) && length(dictionary_problems(file)) == 1
})))
examples <- tempfile(fileext = ".yaml")
writeLines(c(head_lines, "- name: survey", "  columns:", "  - name: age", "    examples: [41]"), examples)
ok("examples in a column are refused", any(grepl("examples", dictionary_problems(examples))))

unended <- tempfile(fileext = ".yaml")
cat(paste(c(head_lines, "- name: survey", "  columns:", "  - name: age", "    type: number"),
          collapse = "\n"), file = unended)
ok("a dictionary with no final newline is read",
   identical(dictionary_problems(unended), character()) && !has_metric_definitions(unended))
cat("\n  definitions:\n  - name: mean_age\n    expr: avg(age)", file = unended, append = TRUE)
ok("definitions in a file with no final newline are refused",
   has_metric_definitions(unended) && any(grepl("definitions", dictionary_problems(unended))))
broken <- tempfile(fileext = ".yaml")
writeBin(c(charToRaw(paste0(paste(head_lines, collapse = "\n"), "\n  survey: {}\n# ")),
           as.raw(0xff), charToRaw("\n")), broken)
ok("a dictionary that cannot be read to its end is refused",
   has_metric_definitions(broken) &&
     identical(dictionary_problems(broken), "The data dictionary could not be read as YAML."))

# --- commons loads the clean dictionary -----------------------------------
agent_tools <- function(file) {
  source <- commons::data_source(survey = data.frame(design_id = "none"), dictionary = file)
  client <- ellmer::chat_openai_compatible("http://127.0.0.1:9/v1", model = "m",
                                           credentials = function() "test")
  # Trusted only mode refuses to start without one registered calculation.
  layer <- commons::semantic_layer(commons::measure("design_id", "The design id.",
                                                    function() "none"))
  agent <- commons::agent(client, commons::commons(data_sources = list(survey = source),
                                                   semantic_layer = layer),
                          mode = "trusted only")
  names(agent$get_tools())
}
tools <- agent_tools(dictionary)
ok("the clean dictionary loads in commons with no call_metrics tool",
   length(tools) > 0 && !"call_metrics" %in% tools)
ok("control: a dictionary with definitions would add call_metrics",
   "call_metrics" %in% agent_tools(listed))

# --- haven read, write, read ----------------------------------------------
small <- tibble(
  sex = haven::labelled(c(1, 2, 1, 2, 1, 2), c(Male = 1, Female = 2), label = "Sex of respondent"),
  score = structure(c(3.5, 4, NA, 2, 5, 1), label = "Score"),
  school_no = haven::labelled(c(1, 2, 3, 4, 5, 6), c("Hollowmere School" = 1), label = "School"))
sav <- tempfile(fileext = ".sav")
haven::write_sav(small, sav)
once <- survey_read(sav)
again <- tempfile(fileext = ".sav")
haven::write_sav(once, again)
ok("haven read, write, read gives the same data_id", data_id(once) == data_id(survey_read(again)))
labelled <- tempfile(fileext = ".yaml")
dictionary_write(once, labelled, "survey")
columns <- yaml::read_yaml(labelled)$tables[[1]]$columns
ok("variable labels become descriptions",
   identical(map_chr(columns, "description"), c("Sex of respondent", "Score", "School")))
ok("value labels are written only where haven has them",
   identical(columns[[1]]$values, list(Male = 1L, Female = 2L)) && is.null(columns[[2]]$values))
ok("an identifier column's value labels are left out",
   is.null(columns[[3]]$values) && !any(grepl("Hollowmere", readLines(labelled))))
ok("the labelled dictionary is clean and loads",
   identical(dictionary_problems(labelled), character()) &&
     !"call_metrics" %in% agent_tools(labelled))

# --- the memo of a file's values ---------------------------------------------
kept <- data.frame(who = c("ZQXALPHA", "ZQXBETA"), code = c("ZQ-001", "ZQ-002"), y = 1:2)
other <- data.frame(who = c("ZQXGAMMA", "ZQXDELTA"), code = c("ZQ-003", "ZQ-004"), y = 1:2)
memo <- new.env(parent = emptyenv())
said <- "ZQXALPHA and ZQXGAMMA answered; the code column holds ZQ-001."
ok("with a memo the gate cleans as it does without one",
   identical(gate_text(said, kept, "user", memo = memo), gate_text(said, kept, "user")) &&
     identical(gate_text(said, kept, "user", memo = memo), gate_text(said, kept, "user")) &&
     !grepl("ZQXALPHA|ZQ-001", gate_text(said, kept, "user", memo = memo)))
ok("another file is never cleaned with the values the memo holds",
   identical(gate_text(said, other, "user", memo = memo), gate_text(said, other, "user")) &&
     !grepl("ZQXGAMMA", gate_text(said, other, "user", memo = memo)) &&
     identical(gate_text(said, kept, "user", memo = memo), gate_text(said, kept, "user")))
ok("nor with those of another set of identifier columns",
   identical(gate_text("y is 1 or 2, 2 or 1", kept, "user", identifiers = "y", memo = memo),
             gate_text("y is 1 or 2, 2 or 1", kept, "user", identifiers = "y")) &&
     identical(gate_text(said, kept, "user", memo = memo), gate_text(said, kept, "user")))

cat("All checks passed.\n")
