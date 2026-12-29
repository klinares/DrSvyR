# Step 2 of the 2026-12-28 brief: one blind packet an item for the adjudication. No model.
#   Writes verify/adj/item_NNN/: page.png (whole page), half1.png and half2.png (the two halves along the
#   long edge, overlapping, at a higher zoom), layer.txt (the PDF's own text layer) and A.md ... G.md, the
#   seven readings in an order shuffled for each item. Which letter is which reader is in
#   verify/adjudication_fable_key.csv and in no packet.
#   The readings are as cached. Only the figure description added to the existing reading is taken out.
# Run from store/:  Rscript --no-init-file build/verify_packets.R

suppressPackageStartupMessages(library(tidyverse))
source("build/verify_text.R")
source("build/verify_render.R")

DIRS <- c(local = "verify/qwen", gemma = "verify/or_gemma", qwen = "verify/or_qwen", haiku = "verify/haiku", sonnet = "verify/sonnet", sonnet_5_6 = "verify/sonnet_5_6")
OUT <- "verify/adj"
LONG <- 2000      # pixels along the long edge of the whole page
ZOOM <- 1.7       # the halves are this much larger

adj <- read_csv("verify/adjudication.csv", col_types = cols(.default = "c")) |> transmute(item = as.integer(item), key)
smp <- read_csv("verify/sample.csv", show_col_types = FALSE)
pick <- left_join(adj, select(smp, key, path, page, markdown, stratum), by = "key")
stopifnot(!anyNA(pick$path))

failed_of <- function(who, key) {
  if (who == "existing") return(FALSE)
  j = jsonlite::read_json(file.path(DIRS[[who]], paste0(key, ".json")))
  !is.null(j$error) || isTRUE(j$truncated) || isTRUE(j$empty)
}
images <- function(dir, path, page) {
  s = pdftools::pdf_pagesize(path)[page, ]
  long = max(s$width, s$height)
  magick::image_read_pdf(path, pages = page, density = LONG * 72 / long) |> magick::image_write(file.path(dir, "page.png"), format = "png")
  big = magick::image_read_pdf(path, pages = page, density = ZOOM * LONG * 72 / long)
  i = magick::image_info(big)
  geo = if (i$height >= i$width) sprintf("%dx%d+0+%d", i$width, round(.56 * i$height), c(0L, round(.44 * i$height)))
        else sprintf("%dx%d+%d+0", round(.56 * i$width), i$height, c(0L, round(.44 * i$width)))
  walk2(geo, c("half1.png", "half2.png"), function(g, f) magick::image_write(magick::image_crop(big, g), file.path(dir, f), format = "png"))
}
one <- function(item, key, path, page, markdown, ...) {
  dir = file.path(OUT, sprintf("item_%03d", item))
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  images(dir, path, page)
  write_file(layer_of(path)[page], file.path(dir, "layer.txt"))
  raw = c(list(existing = store_pages(markdown) |> filter(page == !!page) |> pull(text) |> str_remove(FIGURE_RX)),
          map(DIRS, function(d) { g = file.path(d, paste0(key, ".md")); if (file.exists(g)) read_utf8(g) else "" }))
  failed = map_lgl(set_names(names(raw)), failed_of, key = key)
  who = sample(names(raw))
  walk2(who, LETTERS[seq_along(who)], function(w, l) write_file(if (failed[[w]]) "" else raw[[w]], file.path(dir, paste0(l, ".md"))))
  tibble(item, key, letter = LETTERS[seq_along(who)], reader = who, failed = unname(failed[who]), chars = nchar(unlist(raw[who])))
}

set.seed(20261228)
key <- pmap(pick, one) |> list_rbind()
write_csv(key, "verify/adjudication_fable_key.csv")
cat(n_distinct(key$item), "packets;", sum(key$failed), "readings that failed and are left empty\n")
print(count(key, reader, failed))
