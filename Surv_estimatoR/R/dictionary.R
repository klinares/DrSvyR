# dictionary.R: reading a survey file, its identity, and its data dictionary
# (data-dict.yaml, the form commons reads).
#
# The dictionary holds column names, types, variable labels and haven value
# labels. It never holds an example or a range from the data, and no prose for a
# table, so commons does not build a context index. A dictionary that defines
# calculations is refused: commons would run them with no survey design.
#
# A LIMIT of csv reading: two stray quotes (a height typed as 5" in two rows)
# join the rows between them into one record, with the right number of fields
# and no warning. Comparing n with the documented number of cases is the backstop.

SURVEY_EXTENSIONS <- c("sas7bdat", "xpt", "sav", "dta", "csv")
DICTIONARY_BANNED <- c("definitions", "metrics", "measures")
DICTIONARY_DATA_KEYS <- c("examples", "range")

# An error here may quote the file, so callers wrap this in gate_try().
survey_read <- function(path) {
  extension <- tolower(tools::file_ext(path))
  if (!extension %in% SURVEY_EXTENSIONS) {
    stop("The data file must be sas7bdat, xpt, sav, dta or csv.", call. = FALSE)
  }
  switch(extension,
    sas7bdat = haven::read_sas(path),
    xpt = haven::read_xpt(path),
    sav = haven::read_sav(path),
    dta = haven::read_dta(path),
    csv = survey_read_csv(path))
}

# A code must not be read as a number: more than 15 digits lose the last ones,
# merging clusters, and a leading zero is dropped, merging '01' and '1'.
# NOT caught: codes that differ only as texts for one number ('1.1' and '1.10',
# '1E1' and '10E0') are merged. Keeping every such column as text would also turn
# a measured column written '1' and '1.0' into text. The check of the cluster
# count against the documented one is the backstop.
survey_csv_column <- function(x) {
  code <- grepl("^([+-]?[0-9]{16,}|0[0-9]+)$", trimws(x))
  if (any(code)) return(x)
  utils::type.convert(x, as.is = TRUE, na.strings = c("", "NA"))
}

# read.csv takes the first column as row names when every row has one field too
# many, and makes a new row out of a stray field further down, both silently. NA
# marks the inner lines of a quoted value that runs over several lines.
survey_csv_fields <- function(path) {
  fields <- utils::count.fields(path, sep = ",", quote = "\"", comment.char = "")
  fields <- fields[!is.na(fields)]
  if (any(fields != fields[1])) {
    stop("A line of the csv file has more or fewer fields than the header line.", call. = FALSE)
  }
}

# Every column is read as text first. A broken quote makes read.csv stop early
# with only a warning.
survey_read_csv <- function(path) {
  data <- withCallingHandlers(
    utils::read.csv(path, check.names = FALSE, colClasses = "character",
                    na.strings = c("", "NA"), fileEncoding = "UTF-8-BOM"),
    warning = function(w) {
      if (grepl("EOF within quoted string|invalid input", conditionMessage(w))) {
        stop("The csv file could not be read to its end.", call. = FALSE)
      }
    })
  survey_csv_fields(path)
  data[] <- purrr::map(data, survey_csv_column)
  data
}

data_id <- function(data) {
  paste0("f-", substr(digest::digest(data, serializeVersion = 2L), 1, 10))
}

dictionary_value_labels <- function(x) {
  labels <- attr(x, "labels", exact = TRUE)
  labels <- labels[!is.na(labels)]
  if (!length(labels)) return(NULL)
  codes <- unname(unclass(labels))
  if (is.numeric(codes) && all(codes == round(codes) & abs(codes) < .Machine$integer.max)) {
    codes <- as.integer(codes)
  }
  stats::setNames(as.list(codes), make.unique(gate_utf8(names(labels)), sep = " "))
}

dictionary_column <- function(x, name, identifier) {
  label <- attr(x, "label", exact = TRUE)
  values <- if (identifier) NULL else dictionary_value_labels(x)
  purrr::compact(list(
    name = name,
    type = gate_type(x),
    description = if (length(label) && nzchar(label[1])) gate_utf8(label)[1],
    values = values))
}

# Value labels of an identifier column can name schools or people, so they are
# left out. `identifiers` adds columns the caller declares (clusters, say).
dictionary_write <- function(data, path, table, identifiers = character()) {
  columns <- unname(purrr::imap(data, function(x, name) {
    dictionary_column(x, name, name %in% identifiers || gate_is_identifier(x))
  }))
  yaml::write_yaml(list(`$version` = "0.1.0",
                        tables = list(list(name = table, columns = columns))), path)
  invisible(path)
}

dictionary_keys <- function(x) {
  if (!is.list(x)) return(character())
  c(names(x), unlist(purrr::map(unname(x), dictionary_keys)))
}

# NULL when the file cannot be read; the parser's message may quote the file.
# Warnings are muffled and the value kept (a last line with no newline only
# warns), except when the file was not read to its end.
dictionary_load <- function(path) {
  cut_short <- FALSE
  raw <- tryCatch(
    withCallingHandlers(yaml::read_yaml(path), warning = function(w) {
      if (grepl("invalid input", conditionMessage(w))) cut_short <<- TRUE
      invokeRestart("muffleWarning")
    }),
    error = function(e) NULL)
  if (cut_short) NULL else raw
}

# A file that cannot be read counts as having definitions.
has_metric_definitions <- function(path) {
  raw <- dictionary_load(path)
  is.null(raw) || any(dictionary_keys(raw) %in% DICTIONARY_BANNED)
}

dictionary_column_keys <- function(tables) {
  unlist(purrr::map(unname(tables), function(table) {
    if (!is.list(table) || !is.list(table$columns)) return(character())
    unlist(purrr::map(unname(table$columns), names))
  }))
}

dictionary_problems <- function(path) {
  raw <- dictionary_load(path)
  if (is.null(raw)) return("The data dictionary could not be read as YAML.")
  if (!is.list(raw) || !is.list(raw$tables) || !length(raw$tables)) {
    return("The data dictionary has no top-level 'tables' entry.")
  }
  banned <- intersect(DICTIONARY_BANNED, dictionary_keys(raw))
  from_data <- intersect(DICTIONARY_DATA_KEYS, dictionary_column_keys(raw$tables))
  c(character(),
    if (length(banned)) {
      sprintf(paste("The data dictionary holds '%s'. A dictionary may not define calculations:",
                    "they would be run without the survey design."), banned)
    },
    if (length(from_data)) {
      sprintf(paste("The data dictionary holds '%s' for a column. These are shown to the model",
                    "and may hold respondents' values."), from_data)
    })
}
