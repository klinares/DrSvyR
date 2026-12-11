# The DrSvyR app template

The starting point for a new tool, and a small tool itself: a weighted count. The chat asks
for three fields (a data file, the survey's context, the weight column), R checks each
value, the weight waits for the analyst's **Confirm**, and R computes the result. Read
`manager/DESIGN.md` for the design; this file says how to use the folder.

```r
shiny::runApp("template")
```

From inside `template/`:

```
Rscript --no-init-file tests/smoke.R        # no model call
Rscript --no-init-file tests/live_check.R   # real calls, at most 12; needs ANTHROPIC_API_KEY
```

## Making a new tool

1. Copy the folder and rename it. Delete `manager/`.
2. Rename `R/fields_template.R` and `R/tool_template.R` to `R/fields_<tool>.R` and
   `R/tool_<tool>.R`, `www/template.css` to `www/<tool>.css` and `www/reflexes/template.md`
   to `www/reflexes/<tool>.md`. Set `APP_TOOL` to `<tool>`.
3. Declare the fields in `APP_FIELDS`, write the tool's facts (`tool_facts()`), its cards,
   its result and its Methodology page. A text field is `verbatim` (the analyst's own words) unless
   it says otherwise; give a field `unknown = "Not known"` (or its own words) when the work can
   go on without an answer. Call `results_shown(state)` where the tool first draws a result.
4. Do not edit the shared files. Run `tests/smoke.R`, which runs the contract test.

## Shared and own files

The shared files are the same bytes in every tool; the contract test (rule 1) compares them
with `template/`. Change them here first, then copy them to the tools. Connect uploads one
app folder, so each tool holds its own copy.

| File | Shared | What it is |
|---|---|---|
| `R/shell.R` | yes | `app_shell()`, the theme, `start_page()`, `tool_tab()`, `app_card()`, `method_ui()`, `status_line()`, `hover_plot()` |
| `R/fields.R` | yes | Field declarations, `field_set()`, `field_confirm()`, `field_value()`, stale values, the decision log, `field_ui()`, the only Confirm button |
| `R/chat.R` | yes | The interviewer: reflexes, the prompt, the reply types (ask, set, explain, point, draft, cannot), R's check of each reply, one send-back; drawn by shinychat, every message escaped by `md_text()` |
| `R/llm.R` | yes | `APP_LLM`, the key box, `check_connection()`, `llm_complete()`, `llm_json()`, JSON repair, the number check |
| `R/report.R` | yes | `report_html()`: classification above and below, sections, decision log, limits |
| `www/drsvyr.css` | yes | The styling on top of the bslib theme |
| `www/reflexes/interviewer.md` | yes | How the chat behaves. A draft for review |
| `tests/contract.R` | yes | The contract test |
| `app.R` | own | Settings, `new_state()`, the three pages, the server |
| `R/fields_<tool>.R` | own | `APP_TOOL`, the Start here text, `APP_FIELDS`, the tool's checks |
| `R/tool_<tool>.R` | own | The tool's facts, cards, result, report and Methodology |
| `www/<tool>.css` | own | Styles for the tool's tab only, every selector under `.app-tool-<tool>` |
| `www/reflexes/<tool>.md` | own | Reflexes for the tool's own subject |

## What the contract test checks

1. The shared files are the template's, byte for byte.
2. The page is `app_shell()` with three pages: Start here, the tool's own tab, Methodology.
3. Start here is `start_page()`, with the tool's text within its limits.
4. No `page_navbar()` and no Confirm button outside the shared files.
5. The tool's own styles are one file, `www/<tool>.css`, scoped to its tab.
6. Every field has ask, check and gated; a gated field is not applied without Confirm.
7. A chat `set` whose value fails its check is not applied.
8. Methodology is the last page and is `method_ui()`.
9. The chat is `mod_chat_ui()` from the shared file (shinychat), with one append behind `md_text()`; no tool file draws a chat or appends to one.

`tests/smoke.R` also breaks each rule in a temporary copy and confirms the test fails.

## Rules (from the repository's `CLAUDE.md`)

- Files in `R/` hold function definitions and constants only; no two define the same name.
- No `for` or `while`; use purrr.
- R checks every value and computes every number; the chat proposes, the analyst confirms.
- Figures are PNGs. On screen: add `app_plot_theme()` and render with `bg = APP_PLOT_BG`.
  For a report, draw the same plot on white.
