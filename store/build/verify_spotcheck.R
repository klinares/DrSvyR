# Step 3 of the 2026-12-28 brief: 20 verdicts of the adjudication on one page, for Kevin's spot-check. No model.
#   Drawn at random with a fixed seed from verify/adjudication_fable.csv, within groups: 8 verdicts of a
#   substantive error (4 on the existing reading or a Claude reader, 4 on another reader), 4 of a cosmetic one
#   (2 and 2), 8 of no error (4 on the existing reading, 2 on a Claude reader, 2 on another). Not a simple
#   random draw: four in five verdicts are "no error", and most errors are Gemma's. Writes verify/spotcheck_fable.html (self-contained) and
#   verify/spotcheck_fable.csv (the 20, with an empty column for his answer).
# Run from store/:  Rscript --no-init-file build/verify_spotcheck.R

suppressPackageStartupMessages({ library(tidyverse); library(htmltools) })

LABEL <- c(existing = "existing", haiku = "Haiku 5.5", sonnet_5_6 = "Sonnet 5.6", sonnet = "Sonnet 5.5", local = "local Qwen4", qwen = "Qwen4 35B-A3B", gemma = "Gemma 4 31B")
TAKE <- c(`substantive ours` = 4L, `substantive other` = 4L, `cosmetic ours` = 2L, `cosmetic other` = 2L, `ok existing` = 4L, `ok ours` = 2L, `ok other` = 2L)

adj <- read_csv("verify/adjudication_fable.csv", show_col_types = FALSE)
key <- read_csv("verify/adjudication_fable_key.csv", show_col_types = FALSE) |> select(item, reader, letter)
errs <- read_csv("verify/adj_out/errors_long.csv", show_col_types = FALSE) |> filter(src == "final")

set.seed(20261228)
pick <- adj |> filter(status != "failed") |>
  mutate(group = paste(status, case_when(status == "ok" & reader == "existing" ~ "existing", reader %in% c("existing", "haiku", "sonnet", "sonnet_5_6") ~ "ours", .default = "other"))) |>
  group_by(group) |> group_modify(function(d, g) slice_sample(d, n = TAKE[[g$group]])) |> ungroup() |>
  slice_sample(prop = 1) |> mutate(n = row_number()) |> left_join(key, by = c("item", "reader"))

one <- function(n, item, letter, reader, file, page, status, cause, reason, raised_by_cross_check, ...) {
  dir = file.path("verify/adj", sprintf("item_%03d", item))
  jpg = tempfile(fileext = ".jpg")
  magick::image_read(file.path(dir, "page.png")) |> magick::image_scale("1500") |> magick::image_write(jpg, format = "jpeg", quality = 82)
  e = filter(errs, item == !!item, letter == !!letter)
  found = if (nrow(e)) paste0("<ul>", paste0("<li><b>", e$severity, ", ", e$cause, "</b> (", htmlEscape(e$where), "): the reading has <code>", htmlEscape(e$reading_has), "</code>; the page has <code>", htmlEscape(e$page_has), "</code></li>", collapse = ""), "</ul>") else ""
  verdict = c(ok = "No error", cosmetic = "Cosmetic error only", substantive = "Substantive error")[[status]]
  paste0("<section><h2>", n, ". ", htmlEscape(file), ", page ", page, " &mdash; read by ", LABEL[[reader]], "</h2>",
         "<p class='v ", status, "'><b>Verdict: ", verdict, if (!is.na(cause)) paste0(" (", cause, ")") else "", ".</b> ", htmlEscape(reason), if (raised_by_cross_check) " <i>(found by the cross-check, not by the first judges)</i>" else "", "</p>", found,
         "<p class='ans'><label><input type='radio' name='q", n, "' value='agree'> I agree</label> <label><input type='radio' name='q", n, "' value='disagree'> I disagree</label> <label><input type='radio' name='q", n, "' value='unsure'> Not sure</label></p>",
         "<div class='row'><div><img loading='lazy' alt='Page image' src='data:image/jpeg;base64,", base64enc::base64encode(jpg), "'></div><div><h3>The reading, as typed</h3><pre>", htmlEscape(read_file(file.path(dir, paste0(letter, ".md")))), "</pre></div></div></section>")
}
css <- "body{font:15px/1.45 system-ui,sans-serif;margin:0 16px 60px;background:#fff;color:#1a1a1a}h2{font-size:1.05rem;border-top:2px solid #444;padding-top:12px}h3{margin:.3em 0;font-size:.95rem}
.row{display:grid;grid-template-columns:minmax(0,1.2fr) minmax(0,1fr);gap:14px;align-items:start}img{width:100%;border:1px solid #bbb}pre{white-space:pre-wrap;overflow-wrap:anywhere;font:13px/1.45 Consolas,monospace;background:#f6f6f6;padding:8px;margin:0}
.v{padding:6px 10px;margin:.4em 0}.ok{background:#e3f1e3}.cosmetic{background:#fff3cd}.substantive{background:#fbdcdc}.ans label{margin-right:18px}code{background:#eee;padding:0 3px}
#sum{position:fixed;bottom:0;left:0;right:0;background:#222;color:#fff;padding:8px 16px;font-weight:600}@media(max-width:900px){.row{grid-template-columns:1fr}}"
js <- "const f=()=>{const a=[...document.querySelectorAll('input:checked')];const g=v=>a.filter(x=>x.value==v).map(x=>x.name.slice(1)).join(', ')||'none';document.getElementById('sum').textContent='Answered '+a.length+' of 20. Disagree: '+g('disagree')+'. Not sure: '+g('unsure')+'.'};document.addEventListener('change',f);f();"
top <- paste0("<h1>Spot-check: 20 verdicts of the adjudication</h1><p>Each item is one page and one reading of it, with the verdict the adjudication gave. Check the verdict against the page image, not against your memory of the material. ",
  "For an error verdict, look at the place named. For a verdict of no error, read the reading against the page. Ignore running headers, footers, page numbers, figure descriptions and markdown style. ",
  "A reading that silently mends a slip on the page counts as an error. The bar at the bottom lists the numbers you disagree with: tell Claude those numbers. ",
  "The 20 are 8 verdicts of a substantive error, 4 of a cosmetic one and 8 of no error, drawn at random; half of each are on the existing reading or a Claude reader.</p>")
body <- pmap_chr(pick, one)
write_file(paste0("<!doctype html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width'><title>Spot-check of the adjudication</title><style>", css, "</style></head><body>",
                  top, paste(body, collapse = "\n"), "<div id='sum'></div><script>", js, "</script></body></html>"), "verify/spotcheck_fable.html")
write_csv(pick |> transmute(n, item, file, page, reader, status, cause, reason, kevin = ""), "verify/spotcheck_fable.csv")
cat(nrow(pick), "verdicts;", round(file.size("verify/spotcheck_fable.html") / 1e6, 1), "MB\n")
print(count(pick, reader, status))
