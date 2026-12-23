# est_00_env.R - which packages are installed, and the help text the specification relies on. Read-only.
pk <- c("survey","srvyr","haven","readr","readxl","arrow","data.table","vroom","openxlsx","foreign","gt","svglite","ggiraph","ggplot2",
        "purrr","dplyr","htmltools","jsonlite","digest","openssl","shiny","bslib","shinychat","ellmer","xml2","yaml","rlang","labelled","pdftools")
lib <- installed.packages()[, "Version"]
cat("R", as.character(getRversion()), "\n")
cat(paste0(pk, ": ", ifelse(pk %in% names(lib), lib[pk], "NOT INSTALLED")), sep = "\n")
suppressMessages(library(survey))
show <- function(topic, pkg) tools::Rd2txt(utils:::.getHelpFile(help(topic, package = (pkg), help_type = "text")), options = list(underline_titles = FALSE))
show("svydesign", "survey"); show("svrepdesign", "survey"); show("surveyoptions", "survey"); show("degf", "survey"); show("subset.survey.design", "survey")
show("svycontrast", "survey"); show("svyby", "survey"); show("svyCprod", "survey")
