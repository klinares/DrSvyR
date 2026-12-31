# copy_store.R: makes data/store, the one copy of the library the app and the tests read, from the
# store's full export and its vocabulary file, with files.csv (file, bytes, md5). Run from inside
# SurvAI/:
#   Rscript --no-init-file build/copy_store.R
# It reads ../../store and changes nothing there, and it does not edit app.R.

local({
  from <- "../../store/export_e5/full"
  vocabulary <- "../../store/catalog/vocabulary.csv"
  if (!file.exists("app.R")) stop("Run this from inside the SurvAI folder.", call. = FALSE)
  if (!file.exists(file.path(from, "meta.rds"))) {
    stop("There is no export in ../../store/export_e5/full: build it in store/ first.", call. = FALSE)
  }
  if (!file.exists(vocabulary)) stop("There is no ../../store/catalog/vocabulary.csv.", call. = FALSE)

  names_in_app <- new.env()
  sys.source("R/store_read.R", envir = names_in_app)
  to <- names_in_app$STORE_EXPORT_IN_APP
  new <- paste0(to, "_new")

  sources <- c(list.files(from, full.names = TRUE), vocabulary)
  files <- basename(sources)
  unlink(new, recursive = TRUE)
  dir.create(new, recursive = TRUE)
  copies <- file.path(new, files)
  copied <- file.copy(sources, copies)
  md5 <- unname(tools::md5sum(copies))
  if (!all(copied) || !identical(md5, unname(tools::md5sum(sources)))) {
    stop("A copy differs from its original: data/store was not changed.", call. = FALSE)
  }
  at <- order(files, method = "radix")
  listed <- data.frame(file = files[at], bytes = file.size(copies[at]), md5 = md5[at])
  utils::write.csv(listed, file.path(new, names_in_app$STORE_FILE_LIST), row.names = FALSE)

  unlink(to, recursive = TRUE)
  if (dir.exists(to) || !file.rename(new, to)) {
    stop("data/store could not be replaced: close every R process that reads it and run this again.",
         call. = FALSE)
  }

  version <- readRDS(file.path(to, "meta.rds"))$version
  cat("Copied", nrow(listed), "files,", round(sum(listed$bytes) / 1024^2, 1), "MB, to data/store.\n")
  cat("Version:", version, "\n")
  in_app <- new.env()
  invisible(lapply(Filter(function(e) is.call(e) && identical(e[[1]], as.name("<-")) &&
                            identical(e[[2]], as.name("STORE_VERSION")),
                          as.list(parse("app.R"))), eval, envir = in_app))
  if (!identical(in_app$STORE_VERSION, version)) {
    cat("app.R names another version. Put this line there:\n")
    cat("STORE_VERSION <- \"", version, "\"\n", sep = "")
  }
})
