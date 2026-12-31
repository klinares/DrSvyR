# test_report_match.R: R's own comparison of a technical report with the file. No model and no network.
# Run from inside SurvAI/: Rscript --no-init-file tests/test_report_match.R

source("tests/load.R")

n <- 1600L
file <- data.frame(
  wt = rep(c(0.5, 1.5), n / 2),
  strata = rep(sprintf("ZQXSTRATUM%d", 1:4), each = n / 4),
  upm = rep(sprintf("ZQXUPM%03d", 1:80), each = n / 80),
  answer = rep(c("Yes", "No"), n / 2))
file$pais <- haven::labelled(rep(9, n), labels = c(Zqxland = 9, Qzxistan = 14, Other = 77), label = "Country")
name <- "ZQX_2023_Barometer_v1.0.sav"

# Every made-up report ends with a page that speaks of the sample, as a technical report does.
pages <- function(text) tibble::tibble(chunk_id = sprintf("c%d", seq_along(text)), heading = "", page = seq_along(text), text = text)
report <- function(...) pages(c(..., "The stratified sample of clusters carries weights for each stratum."))
right <- report("This report describes the 2023 round in Zqxland. Fieldwork in Zqxland ran in 2023.",
                "A stratified sample of clusters gave 1,600 interviews in Zqxland in 2023.")
other <- report("This report describes the 2026 round in Qzxistan. In 2026, Qzxistan was surveyed for the first time.",
                "The 2026 survey in Qzxistan used a non-probability panel; 1,008 people answered. Zqxland was last surveyed in 2023.",
                "Weights for Qzxistan in 2026 sum to the sample size. Qzxistan, 2026.")

ok("a report of the same survey raises nothing", !length(report_against_file(file, right, name)))
ok("no report, or no file, raises nothing",
   !length(report_against_file(file, NULL, name)) && !length(report_against_file(NULL, right, name)) &&
     !length(report_against_file(file, right[0, ], name)))

got <- report_against_file(file, other, name)
ok("a report of another year is flagged, with how often each year is mentioned",
   any(grepl("The file's name says 2023, which the report mentions once; it speaks of 2026 5 times.", got, fixed = TRUE)))
ok("a report that speaks of another answer of a one-answer column is flagged, by the column's name",
   any(grepl("The column pais holds one answer for every case, which the report mentions once", got, fixed = TRUE)) &&
     any(grepl("Qzxistan, 5 times", got, fixed = TRUE)))
ok("the answer the file holds is never written", !any(grepl("Zqxland|ZQXSTRATUM|ZQXUPM", got)))
ok("the number of cases is looked for, with or without a separator",
   any(grepl("The report nowhere gives 1,600, the number of cases in the file.", got, fixed = TRUE)) &&
     !length(report_against_file(file, report("In 2023, 1600 interviews.", "2023"), name)) &&
     !length(report_against_file(file, report("In 2023, 1.600 interviews.", "2023"), name)) &&
     length(report_against_file(file, report("In 2023, 11,600 interviews.", "2023"), name)) == 1L)
ok("a report of a sample that is not a probability sample is flagged with its page, when the file has design columns",
   any(grepl("not a probability sample (page 2); the file has stratum or cluster columns", got, fixed = TRUE)) &&
     !any(grepl("probability sample", report_against_file(file[c("wt", "answer", "pais")], other, name), fixed = TRUE)))
ok("the lines open by saying what to check", grepl("may describe another survey", got[1], fixed = TRUE) && all(grepl("^- ", got[-1])))

alone <- report_against_file(file, report("The 2023 round in Zqxland. In 2023, Zqxland.", "Some 1,550 adults answered in 2023."), name)
ok("a missing number of cases alone is said plainly, and not as a doubt about the survey",
   identical(alone, "The report nowhere gives 1,600, the number of cases in the file."))

passing <- report("The 2023 round in Zqxland gave 1,600 interviews. Earlier rounds: 2021, 2019. Qzxistan joined in 2023.",
                  "Zqxland 2023: comparison with the 2021 census and with Qzxistan.")
ok("a mention or two of another year or place is not a flag", !length(report_against_file(file, passing, name)))
ok("a file name with no year, and a column with short labels, raise nothing of their own",
   !length(report_against_file(transform(file, pais = NULL, yn = haven::labelled(rep(1, n), labels = c(Yes = 1, No = 2))),
                               report("No no no no no no. 1,600 cases."), "survey.sav")))

# A questionnaire uploaded as the report.
asked <- pages(c("Q1. In 2023, how satisfied are you with your life? Very, fairly, not very, not at all.",
                 "Q2. How old are you? Q3. Zqxland 2023: what is your main occupation?"))
got <- report_against_file(file, asked, name)
ok("a document with no word of the sample is said to be no technical report, and nothing else is compared",
   length(got) == 1L && grepl("says almost nothing of the sample", got, fixed = TRUE) && grepl("questionnaire or a codebook", got, fixed = TRUE))

# Where it is shown: the roles' context for a model.
ctx <- new.env()
ctx$data <- file; ctx$chunks <- other; ctx$about <- paste("File:", name)
told <- role_survey(ctx)
ok("the roles are told, after the candidate columns", any(grepl("may describe another survey", told, fixed = TRUE)) &&
     any(grepl("it speaks of 2026 5 times", told, fixed = TRUE)) && !any(grepl("Zqxland", told)))
ctx$chunks <- right
ok("and are told nothing of it for a report that fits", !any(grepl("another survey|nowhere gives", role_survey(ctx))))

cat("All checks passed.\n")
