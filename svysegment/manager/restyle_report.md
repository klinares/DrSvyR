# svysegment: the new shell, the chart polish and the app template

2026-12-09, Claude Code, on Kevin's instructions given directly in the worker's session (not
from the queue). `R/engine.R` was not edited. Nothing has been pushed. No estimate changed:
the changes are to layout, styling and how figures are drawn.

## 1. What Kevin asked for

A more modern look inside Shiny (no JavaScript front end), polished figures saved as PNG, and
a template other DrSvyR tools can start from: classification banner, office logo, Source code
button, light/dark switch, horizontal tabs, the chat docked on the right, few pages, and a
Methodology page always last (what the tool is, the source of error it addresses in the total
survey error framework, how it was tested).

## 2. What changed in svysegment

- **The shell** is `R/ui_shell.R` (new) and `www/drsvyr.css` (new): `app_shell()`,
  `app_theme()`, `office_logo()` (moved from `ui_help.R`) and `method_ui()`. `app.R` calls
  `app_shell()`. The theme is bslib's `shiny` preset with system fonts, so nothing is fetched
  from the internet. `APP_SOURCE_URL` is a new setting in `app.R`.
- **Pages** are now four across one bar: Start here, Setup, Workspace, Methodology.
  Setup holds the four numbered steps as pills. `WISE_TABS` is unchanged, so `state$goto`
  works as before; `WISE_PAGES` (in `core.R`) names the bar's pages. The observer in `app.R`
  uses `bslib::nav_select()` on the bar and, for a numbered step, on the pills.
- **The chat** is `mod_workspace_chat_ui()`, the same module as the cards, docked on the
  right of every page in a bslib sidebar that folds and resizes. The old fold button, the
  rail and the fixed 360px column are gone. The chat still answers about the open Workspace
  card only; on other pages it has nothing computed to speak about.
- **Methodology** is `method_page()` in `ui_help.R`. **Its text on the source of error is my
  draft and needs Kevin's reading**: sampling error (design-based replicate intervals) and
  measurement error in the answers (placement certainty, the corrected estimator), and a
  line on what the tool does not address.
- **Figures** (`R/plots.R` and the plot functions): base size 11, dark ink on white, lighter
  grid, legend above the panel at the left, captions aligned to the figure. On screen they
  are drawn at 96 dpi (was 120), which is what stopped the y title being clipped and the
  legend taking half the height. All figures were already PNG and still are. The comment
  that said figures are transparent and theme-neutral is replaced: they are always on white,
  and the page frames them as white panels in dark mode.

## 3. The template

`_template/` at the repository root: `app.R`, `R/ui_shell.R`, `www/drsvyr.css` (both identical
to svysegment's copies), `R/ui_pages.R` with placeholder pages, and a README. Its playground
shows the contract: a chat message becomes a card, and the cards in order are what
`report.html` holds, with the classification above and below. It calls no model.

## 4. Checks

- Every figure rendered to PNG before and after and looked at.
- The app opened in a browser, light and dark: the bar, Setup with the demonstration survey
  loaded, the Design step, the Workspace before configuration, Methodology. No console
  errors. **Not driven in the browser:** a fit, the cards with results, a chat message.
- The template opened in a browser; a chat message made a card. `report_html()` checked from
  R: one file, the classification twice.
- The smoke test: see the commit message.

## 5. Open

- `HANDOVER.md` still describes the chat "on the left" with a fold button in two places
  (sections 5 and 6); left for the manager to reword.
- A free playground for svysegment's results (ask, get a card, keep it in the report) is not
  built. The Workspace's four cards and the report download are as they were.
- The legend-width constants in `plots.R` were measured at the old text size. They now
  over-estimate, so a legend may wrap to two rows when one would fit. Nothing is clipped.
