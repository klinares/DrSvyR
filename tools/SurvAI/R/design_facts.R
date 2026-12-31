# design_facts.R: what a user says about the survey design, turned into theme tags and search phrases.
#   themes/design_facts.csv (fact, value, theme_ids with ";" between them, phrase) holds every fact and
#   value; "unknown" rows are blank and add nothing. The theme ids and phrases are a judgement, not tested.
# Function definitions and constants only. Needs dplyr, purrr, stringr and tibble attached.

DESIGN_FACTS_FILE <- "themes/design_facts.csv"

read_design_facts <- function(file = DESIGN_FACTS_FILE)
  readr::read_csv(file, col_types = readr::cols(.default = readr::col_character()), na = character(), progress = FALSE)

# facts: a named list (or named character vector), one value per fact. Returns
#   list(tags = list(theme = <theme ids>), phrases = <search phrases>), in the order of the file.
#   An unknown fact name or value stops. The file is read only when there are facts.
design_fact_terms <- function(facts = list(), map = read_design_facts()) {
  none = list(tags = list(theme = character()), phrases = character())
  if (!length(facts)) return(none)
  facts = as.list(facts)
  name = names(facts)
  if (is.null(name) || any(is.na(name) | !nzchar(name))) stop("Every design fact needs a name.", call. = FALSE)
  if (anyDuplicated(name)) stop("A design fact is given twice: ", name[duplicated(name)][1], ".", call. = FALSE)
  unknown = setdiff(name, map$fact)
  if (length(unknown)) stop("Unknown design fact: ", unknown[1], ". The facts are ", toString(unique(map$fact)), ".", call. = FALSE)
  iwalk(facts, function(value, fact) {
    allowed = map$value[map$fact == fact]
    if (!is.character(value) || length(value) != 1L || !value %in% allowed)
      stop("Unknown value for design fact ", fact, ": ", toString(value), ". Use one of ", toString(allowed), ".", call. = FALSE)
  })
  chosen = map |> semi_join(tibble(fact = name, value = unname(unlist(facts))), by = c("fact", "value"))
  ids = unlist(str_split(chosen$theme_ids, ";"))
  list(tags = list(theme = unique(str_trim(ids[nzchar(str_trim(ids))]))),
       phrases = unique(chosen$phrase[nzchar(chosen$phrase)]))
}
