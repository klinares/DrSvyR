# eva_00: R, package versions, and candidate public data for page 20.
# Prints structure only; never a respondent row.
suppressPackageStartupMessages({library(dplyr); library(purrr); library(tibble); library(stringr)})
cat(R.version.string, "\n")
pk <- c("survey","haven","readr","psych","psychTools","lme4","irr","carData","MASS","gt","ggraph",
        "DBI","RSQLite","digest","openssl","jsonlite","mice","lavaan","NHANES","srvyr","forcats","ltm","mirt","likert","sjmisc","sjlabelled","questionr","anesrake","AER","faraway","openintro","gssr","PracTools","SDAResources")
walk(pk, \(p) cat(p, if (requireNamespace(p, quietly = TRUE)) as.character(packageVersion(p)) else "absent", "\n"))
data(package = "survey")$results[, "Item"] |> print()
data(nhanes, package = "survey"); str(nhanes, give.attr = FALSE, vec.len = 0)
