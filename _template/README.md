# The DrSvyR app template

A starting point for a new tool, not a tool. Copy the folder, rename it, and replace the
placeholders in `app.R` and `R/ui_pages.R`.

```r
shiny::runApp("_template")
```

## What every tool built from it has

- **Classification banner** above every screen, from `APP_CLASSIFICATION` in `app.R`. The
  same marking is written at the top and bottom of every report.
- **One bar:** office logo (`APP_LOGO`, a file in `www/logo/`), the tool's name, its pages as
  horizontal tabs, a **Source code** button (`APP_SOURCE_URL`) and the light/dark switch.
- **The chat docked on the right** of every page. It folds away and can be resized.
- **A playground** in the middle. What is on it, in order, is what the report holds. The
  report is one `report.html` download.
- **Few pages.** Only the ones the tool needs, and **Methodology** always last: what the
  tool is, which source of error in the total survey error framework it addresses, and how
  it was tested (`method_ui()`).

## The shared files

| File | What it is |
|---|---|
| `R/ui_shell.R` | The shell: `app_shell()`, `app_theme()`, `office_logo()`, `method_ui()`. The same file in every tool. |
| `www/drsvyr.css` | The styling, on top of the bslib theme. The same file in every tool. |
| `R/ui_pages.R` | Placeholders for the tool's own pages. Replace. |

Posit Connect uploads one app folder at a time, so the two shared files are copied into
each tool, not read from here. Change them here first, then copy them to the tools, so the
tools do not drift apart. `svysegment/` is the first tool to use them.

## Rules (from the repository's `CLAUDE.md`)

- Files in `R/` hold function definitions and constants only; no two define the same name.
- No `for` or `while`; use purrr.
- No new packages for the shell: it needs `shiny` and `bslib` only. System fonts, so nothing
  is fetched from the internet.
- Figures are PNGs drawn on white, in light and dark mode alike.
