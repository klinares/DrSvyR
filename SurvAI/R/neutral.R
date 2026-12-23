# neutral.R: takes the names of where the library material comes from (institutions, course codes,
# exam and file names, the owner) out of any text a user reads or a model is told. It changes only
# what leaves the store: the store, its ids and the search are untouched. The user's own report and
# the models' replies are not cleaned. Also the short neutral references by which passages are named.
# Definitions only.

PRIVATE_PATH_PART <- "(?:UMD|jpsm|SURV(?:Meth)?[ _-]?[0-9]{3}|Linares|homework|midterm)"
NEUTRAL_RULES <- c(
  # Institutions first, so that the rules below do not see them; places (the state) are kept.
  "(?i)(?:https?://)?[A-Za-z0-9.-]*(?<![A-Za-z])(?:umich|umd)\\.[^\\s\"'()<>\\[\\]]*" = "a web page",
  "(?i)(?<![A-Za-z])(?:the )?U(?:niversity|niv\\.?|\\.)? of (?:[0-9]+ )*(?:Maryland|Michigan)(?:(?:,? |-)(?:College Park|Ann Arbor))?(?![A-Za-z])" = "the university",
  "(?<![A-Za-z])(?:U\\. ?)?Michigan(?= (?:Program in|Institute for|SRC|Surveys of Consumers|Daily Data))" = "the university",
  "(?<=Academia: )At Michigan" = "At a University",
  "(?<![A-Za-z])U-M(?![A-Za-z])|(?<![A-Za-z])(?i:umich)(?![A-Za-z])" = "the university",
  "(?i)(?<![A-Za-z])(?:MPSDS|IPSDS)(?:[ _-]?[0-9]{3})?(?![A-Za-z0-9])" = "survey",
  "(?i)(?<![A-Za-z])(?:coursework|course materials?)(?![A-Za-z])" = "study material",
  "(?i)([\"'])(?=[^\"'\n]*[/\\\\])(?=[^\"'\n]*%s)[^\"'\n]*?\\.([A-Za-z0-9]{1,8})\\1" = "\\1my_data.\\2\\1",
  "(?i)([\"'])(?=[^\"'\n]*[/\\\\])(?=[^\"'\n]*%s)[^\"'\n]*\\1" = "\\1my_folder\\1",
  "(?i)(?:[A-Za-z]:|~)?(?:[A-Za-z0-9_.-]*[/\\\\])+(?=[A-Za-z0-9_./\\\\-]*%s)[A-Za-z0-9_./\\\\-]+" = "my_folder",
  "([\"'])(?:[A-Za-z]:|~)[/\\\\]+(?:Users|repos|OneDrive)[^\"'\n]*?\\.([A-Za-z0-9]{1,8})\\1" = "\\1my_data.\\2\\1",
  "(?<![A-Za-z])(?:[A-Za-z]:|~)[/\\\\]+(?:Users|repos|OneDrive)[^\\s\"')]*" = "my_folder",
  "(?i)(?:Kevin[ _]+)?Linares(?:,? +(?:MA|MS|PhD)\\b)*|\\bKevin\\b" = "the analyst",
  "(?i)University of Maryland|Joint Program in Survey Methodology" = "the university",
  "(?<![A-Za-z])(?:UMD|JPSM)(?![A-Za-z])|(?i:jpsm)(?=[_/])" = "the university",
  "(?i)(?<![A-Za-z])SURV(?:Meth)?[ _-]?[0-9]{3}(?![0-9])" = "survey",
  "(?<![A-Za-z])(?:[Hh]omework|HOMEWORK|HW|hw)[ _#-]*(?=[0-9])|(?<![A-Za-z])(?:[Aa]ssignment|ASSIGNMENT)[ _#-]*(?=[0-9])" = "exercise_",
  "(?i)(?<![A-Za-z])(?:homeworks?|(?:midterms?|mid-terms?)(?! election))(?![A-Za-z])|(?<![A-Za-z])final exam(?![A-Za-z])" = "exercise")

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

LIBRARY_KINDS <- c(lecture = "Lecture notes", assignment = "Exercise", lab = "Lab exercise",
                   reading = "Reading", slides = "Slides", book = "Book", textbook = "Textbook")
LIBRARY_KIND_OTHER <- "Library passage"

# One line per passage (columns ref, kind, pages, show_text): no title and no heading. Pages are
# printed as stored, "p. 2" or "pp. 2-3".
library_line <- function(passages) {
  pages <- as.character(passages$pages)
  sprintf("%s: %s%s%s", as.character(passages$ref), as.character(passages$kind),
          ifelse(!is.na(pages) & nzchar(pages), paste0(", ", pages), ""),
          ifelse(passages$show_text %in% FALSE, " (reference only)", ""))
}
