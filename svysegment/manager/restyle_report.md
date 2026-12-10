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

`template/` (first named `template/`) at the repository root: `app.R`, `R/ui_shell.R`, `www/drsvyr.css` (both identical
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

## 4b. Later the same day: one theme, the key check, charts that answer the pointer

On Kevin's further instructions:

- **One theme.** Cobalt Next Minimal (colours from its theme file; one muted text colour is
  derived, not from the file). The light/dark switch is gone. Figures were first left on white
  panels; Kevin then chose cobalt on screen. `screen_figure()` (`R/plots.R`) redraws a plot in
  the theme for the screen (`app_plot_theme()` and `APP_PLOT_COLOURS` in `R/ui_shell.R`), and
  the report still draws the same plot on white. Smallest CIELAB distance between two group
  colours, worst of normal, deutan, protan and tritan: screen palette 66.8, 36.8, 34.1, 22.9,
  22.0, 18.7, 18.4 for two to eight groups, against 25.4 to 9.7 for the report's palette; at
  nine and ten it is 6.3 and 5.1, below the report's 9.6 and 8.2.
- **The key box checks the connection.** `llm_check_connection()` in `R/llm.R` asks the
  endpoint for its model list (no prompt, no tokens) and says whether the models in
  `WISE_LLM` are listed. It runs when a key is pasted and, for a key set on the machine,
  once when the session opens. Run from R: the configured key gave "Connected.
  claude-opus-5 is available."; a made-up key gave the endpoint's 401 with no key in the
  message. **If the work server does not offer a model list, the status will say the
  endpoint did not answer although drafting may work; untested there.**
- **Charts answer the pointer.** `hover_plot()` and `hover_tip()` in `R/ui_shell.R`: the six
  `renderPlot()` charts on the Workspace show a small label for the nearest point (the same
  figures R already printed, rounded). They are still PNGs. Card 4's domain chart is an
  embedded image and has no hover. Charts are capped at 780px wide. Hover was seen working
  in a browser on the template's sample chart only, not on the Workspace's charts.
- **The template** has the same shell, a key box (`R/llm_key.R`) and an Analysis page in
  place of "Playground".

## 5. Open

- `HANDOVER.md` still describes the chat "on the left" with a fold button in two places
  (sections 5 and 6); left for the manager to reword.
- A free playground for svysegment's results (ask, get a card, keep it in the report) is not
  built. The Workspace's four cards and the report download are as they were.
- The legend-width constants in `plots.R` were measured at the old text size. They now
  over-estimate, so a legend may wrap to two rows when one would fit. Nothing is clipped.
