# Checks 18_flag_to_data_crosswalk.md against QuestionR's rule files (read-only).
# Run from the SurvAI_brainstorm folder. Stops if a review label has no row, or a row no label.
page  <- readLines("18_flag_to_data_crosswalk.md", encoding = "UTF-8", warn = FALSE)
files <- setdiff(list.files("D:/repos/DrSvyR/QuestionR/www/reviewer", "[.]md$", full.names = TRUE),
                 "D:/repos/DrSvyR/QuestionR/www/reviewer/README.md")
labels_in <- function(f) {
  x <- grep("^- \\*\\*Label:\\*\\*", readLines(f, encoding = "UTF-8", warn = FALSE), value = TRUE)
  trimws(sub("^- \\*\\*Label:\\*\\*", "", x))
}
by_file <- lapply(setNames(files, basename(files)), labels_in)
print(lengths(by_file))
review <- unlist(by_file[names(by_file) != "generate.md"], use.names = FALSE)

from  <- which(page == "## The crosswalk"); to <- which(page == "## Counts")
rows  <- grep("^\\|", page[from:to], value = TRUE)
cells <- lapply(strsplit(rows, "|", fixed = TRUE), trimws)
flag  <- vapply(cells, `[`, "", 2)
keep  <- !flag %in% c("Flag", "---")
needs <- vapply(cells[keep], `[`, "", 5)
group <- sub("^\\*\\*([^*]+?)\\.?\\*\\*.*$", "\\1", needs, perl = TRUE)
support <- sub("^\\*\\*([^*]+?)\\.?\\*\\*.*$", "\\1", vapply(cells[keep], `[`, "", 6), perl = TRUE)
stopifnot(all(lengths(cells) == 6), !anyDuplicated(flag[keep]), setequal(flag[keep], review))
cat("labels in files:", length(unlist(by_file)), " review labels:", length(review), " rows:", sum(keep), "\n")
print(table(group)); print(table(support)); print(table(group, support))

# First-version marker: a row counts if any check it names is marked "Yes" in the page's checks table
from2  <- which(page == "## Checks the crosswalk uses")
checks <- lapply(strsplit(grep("^\\| [A-Z]+ \\|", page[from2:from], value = TRUE), "|", fixed = TRUE), trimws)
checks <- checks[lengths(checks) == 5]  # drops the shorter warnings table
stopifnot(length(checks) == 15)
code   <- vapply(checks, `[`, "", 2)
in_v0  <- code[grepl("^\\*\\*Yes\\*\\*", vapply(checks, `[`, "", 5))]
named  <- regmatches(vapply(cells[keep], `[`, "", 4), gregexpr("[A-Z]{3,}", vapply(cells[keep], `[`, "", 4)))
stopifnot(all(unlist(named) %in% code))
first  <- vapply(named, function(x) any(x %in% in_v0), logical(1))
cat("codes in first version:", in_v0, "\n")
print(addmargins(table(group, first)))
cat("any file + named condition, first version:",
    sum(first & group %in% c("Any file", "Named condition")), "\n")
cat("named condition, not in first version:", flag[keep][group == "Named condition" & !first], sep = "\n  ")
cat("\n")

# Sample size per half for the split-ballot example in the page (simple random sample, 80% power, 5% two-sided)
print(ceiling(power.prop.test(p1 = .08, p2 = .05, power = .8)$n))
print(ceiling(power.prop.test(p1 = .08, p2 = .04, power = .8)$n))
print(ceiling(power.prop.test(p1 = .30, p2 = .20, power = .8)$n))
