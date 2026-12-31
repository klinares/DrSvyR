# themes.R: the theme tree, its aliases and the theme tag rows. Definitions only.
# dir holds theme.csv (theme_id, parent_id, label, definition), theme_member.csv (facet, value,
#   theme_id) and theme_alias.csv (theme_id, alias). Themes are read from the passages' facet tags,
#   which a model made and nobody has audited: a wrong tag gives a wrong theme.

THEME_ROOT <- "total_survey_error"
NO_THEME <- "no_theme"                               # theme_id of a value that gives no theme
THEME_FACETS <- c("tse", "stage", "design", "topic") # kind and role stay attributes
THEME_DEPTH <- 3L                                    # levels allowed under the root

read_themes <- function(dir) {
  read_one = function(file) readr::read_csv(file.path(dir, file), col_types = readr::cols(.default = readr::col_character()), progress = FALSE)
  list(theme = read_one("theme.csv"), member = read_one("theme_member.csv"), alias = read_one("theme_alias.csv"))
}

# How labels and aliases are compared: case, hyphens, underscores and extra spaces do not count.
theme_key <- function(x) stringr::str_squish(stringr::str_replace_all(stringr::str_to_lower(x), "[-_]", " "))

# For each theme, itself then its ancestors, nearest first. A walk stops at a missing parent and
#   before repeating a theme, so a cycle cannot run for ever.
theme_chains <- function(theme) {
  parent = rlang::set_names(theme$parent_id, theme$theme_id)
  step = function(chain, i) {
    up = parent[[chain[length(chain)]]]
    if (is.na(up) || up %in% chain || !up %in% names(parent)) chain else c(chain, up)
  }
  purrr::map(rlang::set_names(names(parent)), function(id) purrr::reduce(seq_along(parent), step, .init = id))
}

# What is wrong with the files in dir, one line each; character(0) when nothing is.
theme_problems <- function(dir = "themes", vocabulary = file.path(dirname(dir), "catalog_v2", "vocabulary.csv")) {
  t = read_themes(dir)
  theme = t$theme
  member = t$member
  alias = t$alias
  say = function(what, x) if (length(x)) paste0(what, ": ", x) else character(0)
  blank = c(say("blank cell in theme.csv, row", which(is.na(theme$theme_id) | is.na(theme$label) | is.na(theme$definition))),
            say("blank cell in theme_member.csv, row", which(!stats::complete.cases(member))),
            say("blank cell in theme_alias.csv, row", which(!stats::complete.cases(alias))),
            say("theme id twice", unique(theme$theme_id[duplicated(theme$theme_id)])))
  if (length(blank)) return(blank)                   # the checks below need whole rows and unique ids

  ids = theme$theme_id
  roots = ids[is.na(theme$parent_id)]
  chains = theme_chains(theme)
  parent = rlang::set_names(theme$parent_id, ids)
  cyclic = ids[purrr::map_lgl(chains, function(x) isTRUE(parent[[x[length(x)]]] %in% x))]
  depth = lengths(chains) - 1L

  if (!file.exists(vocabulary)) return(paste("no vocabulary file at", vocabulary))
  vocab = readr::read_csv(vocabulary, col_types = readr::cols(.default = readr::col_character()), progress = FALSE) |>
    dplyr::filter(facet %in% THEME_FACETS)
  have = paste(member$facet, member$value, sep = " = ")
  want = paste(vocab$facet, vocab$value, sep = " = ")

  keys = dplyr::bind_rows(tibble::tibble(theme_id = ids, key = theme_key(theme$label)) |> dplyr::distinct(),
                          tibble::tibble(theme_id = alias$theme_id, key = theme_key(alias$alias)))
  shared = keys |> dplyr::distinct() |> dplyr::count(key) |> dplyr::filter(n > 1)
  twice = alias$alias[duplicated(theme_key(alias$alias))]
  leaves = setdiff(ids, theme$parent_id)
  thin = leaves[purrr::map_int(leaves, function(id) sum(alias$theme_id == id)) < 2L]

  c(say("theme id not lower snake case", ids[!stringr::str_detect(ids, "^[a-z0-9]+(_[a-z0-9]+)*$")]),
    say("theme id is the no-theme marker", intersect(ids, NO_THEME)),
    if (!identical(roots, THEME_ROOT)) paste("the only root must be", THEME_ROOT, "; themes with no parent:", toString(roots)),
    say("missing parent", setdiff(stats::na.omit(theme$parent_id), ids)),
    say("cycle through", cyclic),
    say("more than 3 levels under the root", ids[depth > THEME_DEPTH]),
    say("theme_member.csv names an unknown theme", setdiff(member$theme_id, c(ids, NO_THEME))),
    say("value assigned twice", unique(have[duplicated(have)])),
    say("value not assigned", setdiff(want, have)),
    say("value not in the vocabulary", setdiff(have, want)),
    say("theme_alias.csv names an unknown theme", setdiff(alias$theme_id, ids)),
    say("alias twice", twice),
    say("label or alias under two themes", shared$key),
    say("leaf with fewer than two aliases", thin))
}

# Theme rows for passage_tags: (passage_id, facet = "theme", value), the theme of each tag and every
#   ancestor of it, distinct. Rows of other facets and existing theme rows are not returned.
theme_tags <- function(passage_tags, dir = "themes") {
  bad = theme_problems(dir)
  if (length(bad)) stop("The theme files have problems:\n", paste(bad, collapse = "\n"), call. = FALSE)
  t = read_themes(dir)
  tags = passage_tags |> dplyr::filter(facet %in% THEME_FACETS)
  unknown = dplyr::anti_join(tags, t$member, by = c("facet", "value")) |> dplyr::distinct(facet, value)
  if (nrow(unknown)) stop("Tag values with no line in theme_member.csv: ",
                          toString(paste(unknown$facet, unknown$value, sep = " = ")), call. = FALSE)
  up = tibble::enframe(theme_chains(t$theme), name = "theme_id", value = "value") |> tidyr::unnest_longer(value)
  tags |>
    dplyr::inner_join(t$member, by = c("facet", "value")) |>
    dplyr::distinct(passage_id, theme_id) |>
    dplyr::inner_join(up, by = "theme_id", relationship = "many-to-many") |>
    dplyr::distinct(passage_id, value) |>
    dplyr::transmute(passage_id, facet = "theme", value) |>
    dplyr::arrange(passage_id, value)
}

# The ids of the themes whose id, label or alias is one of the terms in text (whole term, not a
#   word inside a sentence). character(0) when none is.
theme_lookup <- function(text, dir = "themes") {
  t = read_themes(dir)
  known = dplyr::bind_rows(tibble::tibble(theme_id = t$theme$theme_id, key = theme_key(t$theme$theme_id)),
                           tibble::tibble(theme_id = t$theme$theme_id, key = theme_key(t$theme$label)),
                           tibble::tibble(theme_id = t$alias$theme_id, key = theme_key(t$alias$alias)))
  unique(known$theme_id[known$key %in% theme_key(text)])
}
