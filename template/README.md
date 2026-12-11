# The DrSvyR app template

A starting point for a new tool, not a tool. Copy the folder, rename it, and replace the
placeholders in `app.R` and `R/ui_pages.R`.

```r
shiny::runApp("template")
```

## What every tool built from it has

- **Classification banner** above every screen, from `APP_CLASSIFICATION` in `app.R`. The
  same marking is written at the top and bottom of every report.
- **One bar:** office logo (`APP_LOGO`, a file in `www/logo/`), the tool's name, its pages as
  horizontal tabs and a **Source code** button (`APP_SOURCE_URL`).
- **One theme,** Cobalt Next Minimal, with no light/dark switch.
- **A key box on Start here** (`R/llm_key.R`): paste a key, and the tool checks the
  connection at once and says whether you can proceed. The check lists the endpoint's
  models; it sends no prompt.
- **The chat docked on the right** of every page. It folds away and can be resized.
- **An Analysis page** in the middle (a placeholder for the tool's own). The cards on it,
  in order, are what the report holds. The report is one `report.html` download.
- **Figures are PNGs** that answer the pointer (`hover_plot()`, `hover_tip()`), capped in
  width so a chart never takes the screen.
- **Few pages.** Only the ones the tool needs, and **Methodology** always last: what the
  tool is, which source of error in the total survey error framework it addresses, and how
  it was tested (`method_ui()`). Each card's heading is an argument; the template passes
  placeholders, so a new tool writes its own.

## The shared files

| File | What it is |
|---|---|
| `R/ui_shell.R` | The shell: `app_shell()`, `app_theme()`, `office_logo()`, `method_ui()`, `status_line()`, `hover_plot()`, `hover_tip()`. The same file in every tool. |
| `R/llm_key.R` | The key box and `check_connection()`. Set `APP_LLM` to the tool's endpoint and model. |
| `www/drsvyr.css` | The styling, on top of the bslib theme. The same file in every tool. |
| `R/ui_pages.R` | Placeholders for the tool's own pages. Replace. |

Posit Connect uploads one app folder at a time, so the two shared files are copied into
each tool, not read from here. Change them here first, then copy them to the tools, so the
tools do not drift apart. `svysegment/` is the first tool to use them.

## Rules (from the repository's `CLAUDE.md`)

- Files in `R/` hold function definitions and constants only; no two define the same name.
- No `for` or `while`; use purrr.
- No new packages for the shell: it needs `shiny` and `bslib` only (the key box needs
  `ellmer`, which every tool with a chat already uses). System fonts, so nothing is fetched
  from the internet.
- Figures are PNGs. On screen they are drawn in the theme: add `app_plot_theme()` to a ggplot and
  render with `bg = APP_PLOT_BG`. For a report, draw the same plot on white.
