# neutral.R: takes the names of where the library material comes from (institutions, course codes,
# exam and file names, the owner) out of any text a user reads or a model is told. It changes only
# what leaves the store: the store, its ids and the search are untouched. The user's own report and
# the models' replies are not cleaned. Also the short neutral references by which passages are named.
# Definitions only.

PRIVATE_PATH_PART <- "(?:UMD|jpsm|SURV(?:Meth)?[ _-]?[0-9]{3}|Linares|(?:homework|midterm)[A-Za-z0-9_./\\\\-]*\\.[A-Za-z0-9])"
NEUTRAL_RULES <- c(
  # Institutions first, so that the rules below do not see them; places (the state) are kept.
  "(?i)[A-Za-z0-9._%+-]+@(?:[A-Za-z0-9-]+\\.)*(?:umd|umich)\\.edu" = "[email]",
  "(?i)(?:https?://)?[A-Za-z0-9.-]*(?<![A-Za-z])(?:umich|umd)\\.(?=[A-Za-z])[^\\s\"'()<>\\[\\]]*" = "a web page",
  "(?i)https?://[^\\s\"'()<>\\[\\]]*%s[^\\s\"'()<>\\[\\]]*" = "a web page",
  "(?i)(?<![A-Za-z])(?:the\\s+)?U(?:niversity|niv\\.?|\\.)?\\s+of\\s+(?:[0-9]+\\s+)*(?:Maryland|Michigan)(?:(?:,?\\s+(?:at\\s+)?|-)(?:College Park|Ann Arbor))?(?![A-Za-z])" = "the university",
  "(?<![A-Za-z.])U(?:\\. ?| |-)(?:Maryland|Mich(?:igan)?)(?![A-Za-z])" = "the university",
  "(?<![A-Za-z])Michigan(?= (?:Program in|Institute for|SRC|Surveys of Consumers|Daily Data))" = "the university",
  "(?<=Academia: )At Michigan" = "At a University",
  "(?<![A-Za-z])U-M(?![A-Za-z])|(?<![A-Za-z])(?i:umich)(?![A-Za-z])" = "the university",
  "(?i)(?<![A-Za-z])(?:MPSDS|IPSDS)(?:[ _-]?[0-9]{3})?(?![A-Za-z0-9])" = "survey",
  "(?i)(?<![A-Za-z])(?:coursework|course materials?)(?![A-Za-z])" = "study material",
  # Two course codes with a slash between them are not a path.
  "(?i)(?<![A-Za-z])SURV(?:METH)?(?:[ _-]?[0-9]{3})?[\\\\ ]*/ ?SURV(?:METH)?[ _-]?[0-9]{3}(?![0-9])" = "survey",
  "(?i)(?<![A-Za-z0-9])([\"'])(?=[^\"'\n]*[/\\\\])(?=[^\"'\n]*%s)[^\"'\n]*?\\.([A-Za-z0-9]{1,8})\\1" = "\\1my_data.\\2\\1",
  "(?i)(?<![A-Za-z0-9])([\"'])(?=[^\"'\n]*[/\\\\])(?=[^\"'\n]*%s)[^\"'\n]*\\1" = "\\1my_folder\\1",
  "(?i)(?:[A-Za-z]:|~)?(?:[A-Za-z0-9_.-]*[/\\\\])+(?=[A-Za-z0-9_./\\\\-]*%s)[A-Za-z0-9_./\\\\-]+" = "my_folder",
  "(?<![A-Za-z0-9])([\"'])(?:[A-Za-z]:|~)[/\\\\]+(?:Users|repos|OneDrive)[^\"'\n]*?\\.([A-Za-z0-9]{1,8})\\1" = "\\1my_data.\\2\\1",
  "(?<![A-Za-z])(?:[A-Za-z]:|~)[/\\\\]+(?:Users|repos|OneDrive)[^\\s\"')]*" = "my_folder",
  "(?i)(?:Kevin[ _]+)?Linares(?:,? +(?:MA|MS|PhD)\\b)*|\\bKevin\\b" = "the analyst",
  "(?i)Joint Program in Survey Method(?:ology|s)" = "the university",
  "(?<![A-Za-z])(?:UMD|(?i:jpsm))(?![A-Za-z])|(?i:jpsm)(?=[_/])" = "the university",
  "(?i)(?<![A-Za-z])SURV(?:Meth)?[ _-]?[0-9]{3}(?![0-9])|(?<![A-Za-z])SurvMeth(?![A-Za-z])" = "survey",
  # Exams, class web sites and class work by name.
  "(?i)(?<![A-Za-z])(?:(?:mid-?term|final|practice|take-home)\\s+)*exams?[ _#-]*[0-9]{1,2}(?![0-9])(?!\\s*(?:%|percent|minutes?|hours?|days?|weeks?|months?|years?|times?))" = "exercise",
  "(?i)(?<![A-Za-z])(?:mid-?term|final|practice|take-home)\\s+exams?(?![A-Za-z])" = "exercise",
  "(?i:(?<![A-Za-z])the\\s+)?(?<![A-Za-z])(?:ELMS|Canvas(?!\\s+(?:the|each|every|all)\\s+(?:area|block|segment|neighbo|housing|street)))(?:\\s+(?:site|page))?(?![A-Za-z])" = "the web site",
  "(?i)(?<![A-Za-z])turn in (?:this|your) (?:assignment|homework)(?![A-Za-z])" = "Save your work",
  "(?i)(?<![A-Za-z])final projects?(?![A-Za-z])(?!\\s+(?:data|report|budget))" = "project",
  "(?i)(?<![A-Za-z])(?:course\\s+)?syllab(?:us|uses|i)(?![A-Za-z])" = "outline",
  "(?<![A-Za-z])(?:[Hh]omework|HOMEWORK|HW|hw)[ _#-]*(?=[0-9])|(?<![A-Za-z])(?i:homework )?(?i:(?<!random )(?<!treatment )(?<!group )(?<!condition )(?<!cluster )(?<!interviewer )assignment)[ _#-]*(?=[1-9])" = "exercise_",
  "(?i)(?<![A-Za-z])homeworks?(?![A-Za-z])" = "assigned work",
  "(?i)(?<![A-Za-z])mid[ -]?terms?(?![A-Za-z])(?![ -](?:and presidential|presidential|congress|election|electorate|vote|voting|turnout|campaign|cycle|poll|house|senate))" = "exercise",
  # Who taught it.
  "(?i:(?<![A-Za-z])instructors?):[* ]*[A-Z][A-Za-z'-]+(?: (?!Email|Office|Phone)[A-Z][A-Za-z.'-]*){1,3}" = "",
  "(?<![A-Za-z])Instructors?\\s+\\*\\*[^*\n]+\\*\\*[^\n]*" = "",
  "(?<![A-Za-z])Office: [0-9]+ ISR(?: \\([0-9-]+\\))?" = "",
  "(?:\\*\\*)?(?<![A-Za-z])[A-Z][a-z]+(?: [A-Z]\\.)? (?!(?:Study|Survey|Panel|Center|Institute|Program|Department|School|Consumers|Library|Data|Research|Press)\\b)[A-Z][A-Za-z'-]+(?:, Ph\\.D\\.)?(?:\\*\\*)? \\(the university\\)(?:\\*\\*)?" = "the author",
  "(?i)(?<![A-Za-z])(the)\\s+the university" = "\\1 university")

neutral_text <- function(x) {
  if (!length(x)) return(x)
  rules <- purrr::set_names(unname(NEUTRAL_RULES),
                            str_replace_all(names(NEUTRAL_RULES), fixed("%s"), PRIVATE_PATH_PART))
  purrr::reduce(seq_along(rules), function(t, i) str_replace_all(t, names(rules)[i], rules[[i]]),
                .init = x)
}

# A passage id names a file, so a model and a user see this instead: letters only, so that no number
# check reads it, and the same for a passage in every run.
library_ref <- function(ids) {
  hex <- purrr::map_chr(as.character(ids), digest::digest, algo = "md5", serialize = FALSE)
  sprintf("lib-%s", chartr("0123456789", "ghijklmnop", substr(hex, 1, 8)))
}

LIBRARY_KINDS <- c(lecture = "Notes", assignment = "Worked example", lab = "Worked example",
                   reading = "Reading", slides = "Notes", book = "Book", textbook = "Textbook")
LIBRARY_KIND_OTHER <- "Library passage"

# One line per passage (columns ref, kind, pages, show_text): no title and no heading. Pages are
# printed as stored, "p. 2" or "pp. 2-3".
library_line <- function(passages) {
  pages <- as.character(passages$pages)
  sprintf("%s: %s%s%s", as.character(passages$ref), as.character(passages$kind),
          ifelse(!is.na(pages) & nzchar(pages), paste0(", ", pages), ""),
          ifelse(passages$show_text %in% FALSE, " (reference only)", ""))
}

# The kinds of document that come from a course: shown by kind, never by title.
COURSE_DOC_TYPES <- c("lecture", "assignment", "lab")

# A source's document as the user sees it. A file named for a course (STORE_FILE_RX, R/store_read.R) is
# shown by its kind only, in the words of LIBRARY_KINDS, never by its title or path, which name the
# course, the assignment or its author. A library whose files are named by short ids says the same
# through doc_type: notes and worked examples are shown by kind, books and papers by title.
# Display only: ids, citations and the search are untouched.
source_title <- function(markdown, title, doc_type = NA_character_) {
  kind <- str_match(basename(markdown), STORE_FILE_RX)[, 2]
  kind <- dplyr::coalesce(kind, dplyr::if_else(doc_type %in% COURSE_DOC_TYPES, as.character(doc_type), NA_character_))
  dplyr::if_else(is.na(kind), title, dplyr::coalesce(unname(LIBRARY_KINDS[kind]), LIBRARY_KIND_OTHER))
}
