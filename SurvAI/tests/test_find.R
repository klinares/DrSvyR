# test_find.R: R's candidate design columns. No model and no network.
# Run from inside SurvAI/: Rscript --no-init-file tests/test_find.R

source("tests/load.R")

# A file shaped like a LAPOP one: a constant weight, strata, two nested cluster columns, and planted
# values that may never appear in R's text.
n <- 1600L
lapop <- data.frame(
  idnum = sprintf("ZQXID%05d", seq_len(n)),
  wt = 1,
  strata = rep(sprintf("ZQXSTRATUM%d", 1:4), each = n / 4),
  upm = rep(sprintf("ZQXUPM%03d", 1:80), each = n / 80),
  cluster = rep(sprintf("ZQXCLU%03d", 1:400), each = n / 400),
  answer = rep(c("Yes", "No"), n / 2))

clean <- function(text) !any(grepl("ZQX|standard error", text))
found <- design_find(lapop)
text <- design_find_text(lapop, found)
first <- found$tried[[1]]
ok("the weight, stratum and cluster columns are found by name",
   identical(found$weight, "wt") && identical(found$strata, "strata") && setequal(found$cluster, c("upm", "cluster")))
ok("the coarser cluster is the first stage",
   identical(first$cluster, "upm") && identical(first$strata, "strata") && !first$nest && first$stops == 0)
ok("R says which cluster column lies inside the other",
   any(grepl("Every cluster unit lies inside one upm unit", text, fixed = TRUE)) &&
     !any(grepl("Every upm unit lies", text, fixed = TRUE)))
ok("a constant weight is called self-weighting", any(grepl("self-weighting", text, fixed = TRUE)) &&
     any(grepl("W6:", text, fixed = TRUE)))
ok("the counts are the file's, and said not to be documented ones",
   any(grepl("Counted in the file, not documented: 1600 cases, 4 strata, 80 first-stage units, 76 degrees", text,
             fixed = TRUE)))
ok("the text holds no code, no value and no standard error", clean(text))

labelled <- lapop[c("wt", "answer")]
labelled$area <- lapop$strata
attr(labelled$area, "label") <- "Estrato de muestreo"
ok("a label finds a column its name does not", identical(design_find(labelled)$strata, "area") &&
     any(grepl("area (its label says so)", design_find_text(labelled), fixed = TRUE)))

two <- lapop
two$estratopri <- rep(sprintf("ZQXREGION%d", 1:2), each = n / 2)
got <- design_find(two)
ok("two stratum candidates that both pass are reported as a conflict",
   setequal(got$conflict, c("strata", "estratopri")) &&
     any(grepl("Conflict: more than one stratum candidate", design_find_text(two, got), fixed = TRUE)) &&
     clean(design_find_text(two, got)))

# A file as one arrives: the column named strata carries a weight's label, holds labelled codes, and
# divides the cases as estratopri does; estratosec divides them otherwise.
mislaid <- lapop
mislaid$strata <- haven::labelled(rep(1:4, each = n / 4), labels = c(ZQXA = 1, ZQXB = 2, ZQXC = 3, ZQXD = 4), label = "Peso estandarizado")
mislaid$estratopri <- rep(sprintf("ZQXREGION%d", 1:4), each = n / 4)
got <- design_find(mislaid)
text <- design_find_text(mislaid, got)
ok("a column named strata is a stratum candidate and not a weight, whatever its label says",
   identical(got$weight, "wt") && setequal(got$strata, c("strata", "estratopri")))
ok("two stratum candidates that divide the cases the same way are one choice, said in words, and no conflict",
   !length(got$conflict) && nrow(got$same) == 1L &&
     any(grepl("divide the cases the same way: either gives the same strata", text, fixed = TRUE)) &&
     !any(grepl("Conflict", text, fixed = TRUE)) && clean(text))
mislaid$estratosec <- rep(sprintf("ZQXSIZE%d", 1:2), times = n / 2)
got <- design_find(mislaid)
ok("a third candidate that divides them otherwise is still a conflict, named once for each way",
   length(got$conflict) == 2L && "estratosec" %in% got$conflict && nrow(got$same) == 1L)
coded <- lapop
coded$grupo <- haven::labelled(rep(1:4, each = n / 4), labels = c(ZQXA = 1, ZQXB = 2, ZQXC = 3, ZQXD = 4), label = "Peso de la muestra")
ok("a column of labelled codes is not a weight candidate, even when its label speaks of a weight",
   identical(design_find(coded)$weight, "wt"))
coded$wt <- haven::labelled(rep(c(0.5, 1.5), n / 2), labels = c(ZQXMISSING = 999), label = "Peso de la muestra")
ok("a weight that carries a label for one code only is still a weight candidate",
   identical(design_find(coded)$weight, "wt"))

# A cluster code that starts again in each stratum.
repeated <- lapop
repeated$upm <- rep(rep(sprintf("ZQXUPM%d", 1:20), each = n / 80), 4)
repeated$cluster <- NULL
got <- design_find(repeated)
ok("codes that start again in each stratum are nested",
   got$tried[[1]]$nest && identical(got$tried[[1]]$strata, "strata") && got$tried[[1]]$counts$n_clusters == 80 &&
     clean(design_find_text(repeated, got)))

# A stratum with one cluster: its STOP is said, and never a code.
lonely <- lapop[c("wt", "strata", "upm")]
lonely$strata[lonely$upm == "ZQXUPM001"] <- "ZQXALONE"
got <- design_find(lonely)
ok("a stratum candidate left out says why",
   any(grepl("With strata as strata: S3:", design_find_text(lonely, got), fixed = TRUE)) &&
     clean(design_find_text(lonely, got)))

data(api, package = "survey")
got <- design_find(apistrat)
ok("apistrat: the weight is found, and no stratum is invented",
   identical(got$weight, "pw") && !length(got$strata) && !length(got$cluster) &&
     any(grepl("A1:", design_find_text(apistrat, got), fixed = TRUE)))

plain <- data.frame(x = 1:50, y = rep(c("a", "b"), 25))
got <- design_find(plain)
ok("a file with no design columns says so",
   !length(got$tried) && sum(grepl("no column's name or label says so", design_find_text(plain, got))) == 3L)

path <- nhanes_path()
if (!is.null(path)) {
  nhanes <- survey_read(path)
  got <- design_find(nhanes)
  first <- got$tried[[1]]
  ok("NHANES: the masked stratum and PSU columns, nested",
     "WTMEC2YR" %in% got$weight && identical(first$strata, "SDMVSTRA") && identical(first$cluster, "SDMVPSU") &&
       first$nest && first$stops == 0)
}

# A file that pools countries, as a regional barometer does: a country column, a weight that averages
# one inside each country, and sampling points whose codes start again in each country.
pooled <- data.frame(
  IDENPA = haven::labelled(rep(c(32, 68, 76), each = 400), labels = c(ZQXA = 32, ZQXB = 68, ZQXC = 76), label = "Pa\u00eds"),
  COMDIST = rep(rep(1:40, each = 10), 3),
  WT = rep(c(0.8, 1.2), 600),
  answer = rep(c("Yes", "No"), 600))
attr(pooled$COMDIST, "label") <- "Denominaci\u00f3n muestral: Sector/Municipio"
got <- design_find(pooled)
text <- design_find_text(pooled, got)
first <- got$tried[[1]]
ok("a column of countries is a stratum candidate and a sampling point is a cluster candidate by its label",
   identical(got$strata, "IDENPA") && identical(got$cluster, "COMDIST") && identical(got$pooled, "IDENPA") &&
     identical(first$strata, "IDENPA") && identical(first$cluster, "COMDIST") && first$nest && first$stops == 0)
ok("the file is said to pool countries, and a weight that averages the same in each is said not to scale them",
   any(grepl("The file pools 3 countries (IDENPA): each is a sample of its own", text, fixed = TRUE)) &&
     any(grepl("WT averages the same in every country", text, fixed = TRUE)) &&
     any(grepl("counts each by its number of cases", text, fixed = TRUE)) && clean(text))
scaled <- transform(pooled, WT = WT * rep(c(1, 5, 20), each = 400))
ok("a weight that differs between countries is not said to", !length(design_find(scaled)$balanced) &&
     !any(grepl("averages the same", design_find_text(scaled), fixed = TRUE)))
ok("a file of one country is not said to pool any", is.null(design_find(lapop)$pooled) &&
     !any(grepl("pools", design_find_text(lapop), fixed = TRUE)))
one <- lapop
one$pais <- haven::labelled(rep(9, n), labels = c(ZQXA = 9, ZQXB = 10), label = "Pa\u00eds")
ok("a country column with one country is no stratum candidate", !"pais" %in% design_find(one)$strata)

# How a column is listed in a box on the page: its name and its own label, never a value.
listed <- data.frame(q2 = 1:3, ur = 1:3, plain = 1:3, long = 1:3, same = c("ZQXA", "ZQXB", "ZQXC"))
attr(listed$q2, "label") <- "Edad"
attr(listed$ur, "label") <- "  Urbanización\n del lugar "
attr(listed$long, "label") <- strrep("palabra ", 30)
attr(listed$same, "label") <- "SAME"
words <- fld_column_words(listed)
ok("a column is listed by its name and its label, the value stays the name",
   identical(names(words), names(listed)) && identical(words[["q2"]], "q2: Edad") &&
     identical(words[["ur"]], "ur: Urbanización del lugar") && identical(words[["plain"]], "plain") &&
     identical(words[["same"]], "same") && nchar(words[["long"]]) <= nchar("long: ") + FLD_WORDS_CHARS + 3L &&
     !any(grepl("ZQX", words)) && is.null(fld_column_words(NULL)))

card <- shiny::div(shiny::selectInput("x", "Columns", choices = c("", names(listed), "(none)"), selected = "ur"))
html <- as.character(tl_show_words(card, words))
ok("the page lists a column by its words and keeps its name as the value, the choice and the other options as they were",
   grepl('<option value="q2">q2: Edad</option>', html, fixed = TRUE) &&
     grepl('<option value="ur" selected>ur: Urbanización del lugar</option>', html, fixed = TRUE) &&
     grepl('<option value="(none)">(none)</option>', html, fixed = TRUE) &&
     grepl('<option value="plain">plain</option>', html, fixed = TRUE) &&
     identical(as.character(tl_show_words(card, NULL)), as.character(card)))

ok("a box filled by hand says what it is for, in the interview's own question",
   grepl("Which answers count as yes?", as.character(tl_hand_hint(fld_field("event"))), fixed = TRUE) &&
     grepl("Choose the columns to estimate", as.character(tl_hand_hint(fld_field("variable"))), fixed = TRUE) &&
     is.null(tl_hand_hint(fld_field("data"))))

memo <- new.env(parent = emptyenv())
shown <- tl_found_lines(pooled, memo)
ok("a design filled by hand is shown what the file suggests, without the lines of checks, and another file is found afresh",
   any(grepl("Weight candidates: WT", shown, fixed = TRUE)) && any(grepl("pools", shown, fixed = TRUE)) &&
     !any(grepl("^(- |With )", shown)) && identical(tl_found_lines(pooled, memo), tl_found_lines(pooled)) &&
     identical(tl_found_lines(listed, memo), tl_found_lines(listed)) && !length(tl_found_lines(NULL, memo)))

ok("a file's id is worked out once for a memo, and another file gets its own",
   identical(data_id_kept(pooled, memo), data_id(pooled)) && identical(data_id_kept(pooled, memo), data_id(pooled)) &&
     identical(data_id_kept(listed, memo), data_id(listed)) && identical(data_id_kept(pooled), data_id(pooled)) &&
     identical(data_id_kept(transform(pooled, WT = WT * 2), memo), data_id(transform(pooled, WT = WT * 2))))

# new_state() as app.R defines it.
purrr::walk(purrr::keep(as.list(parse("app.R")), function(e) {
  is.call(e) && identical(e[[1]], as.name("<-")) && identical(deparse(e[[2]]), "new_state")
}), eval, envir = globalenv())
flagged <- shiny::isolate({
  state <- new_state()
  state$files[["pooled.sav"]] <- pooled
  field_set(state, APP_FIELDS, "data", "pooled.sav")
  purrr::walk2(c("weight", "strata"), c("WT", "IDENPA"), function(id, value) field_set(state, APP_FIELDS, id, value))
  all_together <- est_flag_pooled(state, pooled)
  field_set(state, APP_FIELDS, "by", "IDENPA")
  list(all = all_together, by = est_flag_pooled(state, pooled))
})
ok("before Approve a figure for all countries together is said to count each by its cases; one per country is not flagged",
   length(flagged$all) == 1L && grepl("counts each by its number of cases", flagged$all, fixed = TRUE) &&
     grepl("IDENPA", flagged$all, fixed = TRUE) && is.null(flagged$by))

rated <- pooled
rated$RATING <- haven::labelled(rep(c(96, 0:10, 96, 5), length.out = nrow(pooled)), c(Worst = 0, Best = 10, "Never heard of them" = 96))
checked <- shiny::isolate({
  state <- new_state()
  state$files[["rated.sav"]] <- rated
  field_set(state, APP_FIELDS, "data", "rated.sav")
  purrr::walk2(c("weight", "strata", "variable", "stat"), c("WT", "IDENPA", "RATING", "mean"), function(id, value) field_set(state, APP_FIELDS, id, value))
  flags <- function() est_flags(state, rated, list(check = character()), list(conflict = character()))
  whole <- flags()
  field_set(state, APP_FIELDS, "domain", list(first = "RATING <= 10"))
  list(whole = whole, limited = flags())
})
ok("before Approve a mean that would count a code for no answer names the code, its cases and where to leave it out",
   any(grepl("Check RATING: its mean would count 96 (Never heard of them)", checked$whole, fixed = TRUE)) &&
     any(grepl("Who the estimate is about", checked$whole, fixed = TRUE)))
ok("once the estimate is limited to the scale the code is no longer named",
   !any(grepl("would count", checked$limited, fixed = TRUE)))

cat("All checks passed.\n")
