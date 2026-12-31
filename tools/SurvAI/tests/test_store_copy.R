# test_store_copy.R: the app's copy of the library (data/store), the check at start and the one
# opener. Run from inside SurvAI/:
#   Rscript --no-init-file tests/test_store_copy.R
# No model and no network. Run build/copy_store.R first.

Sys.unsetenv(c("EST_STORE_DIR", "SURVAI_PROFILE", "SURVAI_EMBED_API_KEY"))
source("tests/load.R")

# ---- the copy --------------------------------------------------------------------------------------

copy <- "data/store"
listed <- utils::read.csv(file.path(copy, "files.csv"), colClasses = c(md5 = "character"))
held <- setdiff(list.files(copy, all.files = TRUE, no.. = TRUE), "files.csv")
ok("files.csv lists every file of data/store and not itself", setequal(listed$file, held) &&
     !anyDuplicated(listed$file) && !"files.csv" %in% listed$file)
ok("the md5 of every file equals files.csv",
   identical(unname(tools::md5sum(file.path(copy, listed$file))), listed$md5))
if (dir.exists("../../store")) {
  originals <- c(list.files("../../store/export_e5/full", full.names = TRUE), "../../store/catalog/vocabulary.csv")
  ok("data/store holds the full export and the vocabulary, no more and no less",
     setequal(listed$file, basename(originals)))
  ok("and each file has the md5 of its original",
     identical(unname(tools::md5sum(originals)), listed$md5[match(basename(originals), listed$file)]))
} else cat("SKIPPED: no ../../store folder, the copy is not compared with its originals\n")
ok("store_check() passes on data/store", isTRUE(store_check()))

# ---- made-up folders that must stop ----------------------------------------------------------------

needed <- c(paste0(MEMORY_TABLES, ".rds"), "meta.rds", STORE_SECTION_FILES, "theme_alias.rds",
            STORE_VOCAB, paste0(MEMORY_VECTORS, ".f32"), paste0(MEMORY_VECTORS, "_ids.rds"))
made_up <- function(version = STORE_VERSION) {
  dir <- tempfile("made_up_store")
  dir.create(dir)
  walk(needed, function(f) writeLines(paste("made up", f), file.path(dir, f)))
  saveRDS(list(version = version), file.path(dir, "meta.rds"))
  utils::write.csv(data.frame(file = needed, bytes = file.size(file.path(dir, needed)), md5 = ""),
                   file.path(dir, "files.csv"), row.names = FALSE)
  dir
}
sentence <- function(problem) {
  paste0("The library in data/store cannot be used (", problem,
         "): run build/copy_store.R from the SurvAI folder and start again.")
}
said <- function(dir, version = STORE_VERSION) {
  tryCatch({
    store_check(dir, version)
    "passed"
  }, error = conditionMessage)
}

ok("a whole made-up folder passes", said(made_up()) == "passed")
no_folder <- file.path(tempdir(), "no_such_store")
no_list <- made_up()
unlink(file.path(no_list, "files.csv"))
gone <- made_up()
unlink(file.path(gone, "passages.rds"))
grown <- made_up()
cat("more\n", file = file.path(grown, "sections.rds"), append = TRUE)
old <- made_up("an earlier version")
short <- made_up()
utils::write.csv(utils::read.csv(file.path(short, "files.csv")) |> filter(file != STORE_VOCAB),
                 file.path(short, "files.csv"), row.names = FALSE)
bad <- list(
  "a missing folder" = list(no_folder, "the folder is missing"),
  "a folder with no files.csv" = list(no_list, "files.csv is missing"),
  "a list without a needed file" = list(short, "vocabulary.csv is not in files.csv"),
  "a missing file" = list(gone, "passages.rds is missing"),
  "a file of the wrong size" = list(grown, "sections.rds has the wrong size"),
  "a wrong version" = list(old, "it is another version of the library"))
messages <- map(bad, function(b) said(b[[1]]))
iwalk(bad, function(b, label) {
  ok(paste("store_check() stops on", label, "with the one sentence"),
     identical(messages[[label]], sentence(b[[2]])))
})
ok("no message holds a drive letter or a folder of this machine",
   !any(str_detect(unlist(messages), "[A-Za-z]:[\\\\/]")) &&
     !any(str_detect(unlist(messages), fixed(basename(tempdir())))))

# ---- the app does not start ------------------------------------------------------------------------

starter <- tempfile(fileext = ".R")
writeLines(c('.libPaths(c("C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix", .libPaths()))',
             'app <- shiny::shinyAppDir(".")',
             'cat("STARTED\\n")'), starter)
start <- function(dir) {
  Sys.setenv(EST_STORE_DIR = dir)
  on.exit(Sys.unsetenv("EST_STORE_DIR"))
  out <- suppressWarnings(system2(file.path(R.home("bin"), "Rscript"), c("--no-init-file", shQuote(starter)),
                                  stdout = TRUE, stderr = TRUE))
  list(status = attr(out, "status") %||% 0L, said = str_squish(paste(out, collapse = " ")))
}
empty <- tempfile("empty_store")
dir.create(empty)
starts <- list(
  "an empty folder" = list(empty, "files.csv is missing"),
  "a missing file" = bad[["a missing file"]],
  "a file of the wrong size" = bad[["a file of the wrong size"]],
  "a wrong version" = bad[["a wrong version"]])
iwalk(starts, function(b, label) {
  r <- start(b[[1]])
  ok(paste("the app does not start on", label, "and prints the sentence"),
     r$status != 0 && str_detect(r$said, fixed(sentence(b[[2]]))) && !str_detect(r$said, "STARTED"))
})
r <- start(made_up())
ok("and it does start on a whole made-up folder, which is not read at start",
   r$status == 0 && str_detect(r$said, "STARTED"))
unlink(c(no_list, gone, grown, old, short, empty), recursive = TRUE)

# ---- the one opener --------------------------------------------------------------------------------

reads <- 0L
read_store <- memory_store
memory_store <- function(dir) {
  reads <<- reads + 1L
  read_store(dir)
}
ok("nothing has read a store yet", length(ls(STORE_CACHE)) == 0)
store <- store_open()
ok("store_open() twice reads the folder once and keeps one entry",
   identical(store, store_open()) && identical(store, store_open("data/store")) && reads == 1L &&
     length(ls(STORE_CACHE)) == 1)
Sys.unsetenv("SURVAI_EMBED_API_KEY")
ok("with no embedding key the vectors are not wanted",
   identical(MODEL_PROFILES[[MODEL_PROFILE]]$embed$key_env, "SURVAI_EMBED_API_KEY") && !vectors_wanted() &&
     !vectors_wanted(mode = "hybrid"))
ok("and the store holds none", is.null(store$vec) && is.null(mem_vectors_meta(store)))
ok("it is still searched by words", nrow(store_search(store, "finite population correction")) > 0)

# A made-up embed role and a dummy key: nothing is sent.
MODEL_PROFILES$with_embed <- utils::modifyList(MODEL_PROFILES$home, list(embed = list(
  id = "openai/text-embedding-3-large", base_url = "https://openrouter.ai/api/v1",
  key_env = "SURVAI_EMBED_API_KEY", dimensions = 1536L)))
ok("an embed role with no key of its own set wants no vectors", !vectors_wanted("with_embed", "hybrid"))
Sys.setenv(SURVAI_EMBED_API_KEY = "dummy-not-a-key")
ok("with the key it wants them, except for a keyword search",
   vectors_wanted("with_embed", "hybrid") && !vectors_wanted("with_embed", "keyword"))
MODEL_PROFILES$pasted <- MODEL_PROFILES$with_embed
MODEL_PROFILES$pasted$embed$key_env <- NULL
ok("an embed role that takes the pasted key wants them", vectors_wanted("pasted", "hybrid"))
rm(list = ls(STORE_CACHE), envir = STORE_CACHE)
MODEL_PROFILE <- "with_embed"
RETRIEVAL_MODE <- "hybrid"
with_vectors <- store_open()
ok("opened then, the store keeps all its vectors",
   identical(names(with_vectors$vec), MEMORY_VECTORS) &&
     identical(mem_vectors_meta(with_vectors)$dimensions, with_vectors$meta$dimensions) &&
     !is.null(with_vectors$meta$dimensions) && reads == 2L)
Sys.unsetenv("SURVAI_EMBED_API_KEY")

cat("All checks passed.\n")
