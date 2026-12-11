# Phase T5 Part B: chaRt on the engine

2026-12-11. Branch `template-engine`, not pushed. Two commits: `f2acae7` (the engine's change for the rulings of
`answers_T5a.md`, copied to every tool, with `answers_T5a.md` itself) and the chaRt commit this report goes with.

## Not done, or done differently

- **A value proposed over a confirmed one: the file is not read in between.** In the engine, a gated field whose
  confirmed value has a new proposal over it is not applied (`field_value()` is NULL until Confirm). Read literally,
  chaRt would then read the file with no missing codes while the proposal waits, and again on Confirm. The reader
  (`R/ui.R`, the observer under "The reader") waits while `missing_codes` or `as_numbers` is awaiting Confirm, so the
  data stays as read with the last confirmed values; the chat's own line says "nothing is changed until then". T5-4
  checks it. The same gap is open for the three reads the analyst starts while a proposal waits (Read again, a new
  sheet or table, a new upload): they use `field_value()`, so they read with no codes. **A ruling is wanted:** should
  the engine keep "the last confirmed value" for a gated field under a new proposal (one function in `fields.R`, for
  every tool), or is it right that a proposal suspends the old value?
- **Treat, Read as numbers and the row guess propose; they do not apply.** Each of these chat buttons now sets its field
  as the analyst's proposal and says "Press Confirm on The file card / the What one row is card". Before, a press read
  the file again or wrote the row. A press is the analyst's act (logged `analyst`), but the card's Confirm is still
  needed, as for any gated field.
- **The read options of a workbook are tool controls on the Data file card, not the `file` field.** The sheet, table and
  header row stay the controls they were (logged when changed); the field `file` is the upload's name, set and confirmed
  by the upload. Changing the sheet or table clears `as_numbers` and `row_unit`; a new header row clears `as_numbers`.
- **"not known" is written to the dictionary as the row sentence.** `row_unit` = "not known" is an answer, so the
  dictionary is ready with "not known" as its `row_is`. Charts then say "one row is not known" where they name the row.
- **Messages before the dictionary is ready go to the interviewer** except the setup buttons (Treat, Read as numbers,
  Label the columns, the row guess), which are chaRt's own turn throughout, as the stand-in run below shows.
- **A message of one say is a line, not a list.** chaRt's replies are handed to the shared chat as paragraphs; two or
  more says are a list, one is a plain line (6-C 32).
- **The read notes still say "enter it under 'Values that mean missing' and read the file again".** The sentences are
  in `R/data.R` (lines 132, 572, 594), which Part B may not change, and the read notes are part of the reference. The
  field on The file card has that label, so the sentence names the right place; "read the file again" is now Confirm.
- **Styles left in R:** `EXPLORE_CSS` and `SUMMARY_CSS` stay in `R/ui.R`, because about twenty checks (contrast in
  dark mode, the value boxes, the grid) read them as strings, and moving them would mean rewriting those checks;
  `DASH_VIDEO_CSS` stays because the export writes it into the dashboard. `METHOD_CSS` and the twelve `@font-face`
  rules moved to `www/chart.css`, every selector under `.app-tool-chart`. `font_face_css()` stays in `R/ui.R` as the
  source the faces were generated from; the export still uses it.
- **chaRt's own twelve reflex files moved to `www/chart_calls/`** (`git mv`, 100% renames), because the shared chat
  reads every file in `www/reflexes/`. `REFLEXES_DIR` in `R/reflexes.R` names the new folder; checksums unchanged.

## Shared files changed, and why

| File | Lines | What |
|---|---|---|
| `R/chat.R` | +24, −2 | `chat_send()` (ruling 1: a tool's R sends a text as an offered message, logged "suggestion"), `chat_placeholder()` (the smallest way to set the box's placeholder), `CHAT_NEEDS_KEY` (ruling 4), offered texts and messages trimmed before comparing (ruling 2) |
| `tests/contract.R` | +12, −4 | rule 9 lists `update_chat_user_input`; rule 12 covers trimming and `chat_send()` |
| `tests/smoke.R` (template) | +6 | breaks rule 9 with `update_chat_user_input`, rule 12 with an untrimmed offer and with a send that is not offered |

Copied to svysegment, QuestionR, SurvAI_Expert and chaRt; the eight shared files are the same bytes in all of them.
chaRt's `www/drsvyr.css` was an older copy and is now the template's. The four other tools' smoke tests passed after the
copy (template 116 ok; QuestionR; SurvAI_Expert with the contract under the public profile; svysegment, full search
120 s).

**Ruling 3 (the call count):** `state$chat_calls` counts the interviewer's calls only. chaRt's report of calls is the
canvas's footer, which now reads "Model calls this session: N+M, M of them the setup chat's" when the interviewer made
any (unchanged when it made none); the export's count line is unchanged, as the export must not change.

## The fields as built

| Field | Card | Type | Gated | Chat may set | Answers that are not values | Clears it |
|---|---|---|---|---|---|---|
| `file` | The file as read | text (the upload's name) | yes | never (`chat_check` refuses) | — | — |
| `missing_codes` | The file as read | text, one value per line | yes | only values R flagged (`chart_offers()$missing`) or the analyst typed | "keep as values" | nothing (kept across uploads, as the box was) |
| `as_numbers` | The file as read | columns, from R's offers and the applied | yes | only offered columns | — | an upload; a new sheet, table or header row |
| `row_unit` | What one row is | text, at most 200 characters | yes | only R's guess (offered after Label the columns) or the analyst's words | "not known" | an upload; a new sheet or table |

`as_numbers` applies only to a workbook. A saved `data_dictionary.yaml` is the analyst's act: its codes and row
sentence are set and confirmed on `missing_codes` and `row_unit`. The dictionary editor, Label the columns, the
palette, the Style dialog, the summary table and section cards, and the export dialog stay tool controls; Suggest
charts, Write headlines, Read again and the Excel options are logged in `state$controls` when pressed.

## Reads of something other than `field_value()`, by file and line

Every chart, table and fact reads `state$data` and `state$codebook`. Their only writer that reads the file is `take()`
in `mod_data_server` (`R/ui.R` 267–281), which every read goes through. What those reads are given:

- `R/ui.R` 255–256: `codes_now()` and `numbers_now()` are `applied_missing()` and `applied_numbers()`, both
  `field_value()`; the upload (323), Read again (335), the Excel options (293) and the reader (361) use them.
- `R/ui.R` 346–368: the reader waits while a value is awaiting Confirm (356), then compares the applied values with what the dictionary records it was read with
  (`missing_codes(cb)`, `state$excel$opts$numbers`); it reads again only when they differ.
- `R/ui.R` 378: **a saved dictionary is read with its own codes** (`missing_codes(up)`) and the sheet's options
  (`excel_opts()`), not `field_value()`. Its codes are set and confirmed on `missing_codes` just before (388), so the
  two agree unless the field refuses them (a value over 40 characters), in which case the data is read with the
  dictionary's codes and the field keeps its old value. This is the one place the data can differ from the field.
- `R/ui.R` 422–426: the row sentence is written from `field_value("row_unit")` only (emptied when it is not applied).
- `R/ui.R` 457, 534, 594, 1760: the dictionary editor and Label the columns write labels, types and roles (tool
  controls, not fields).
- `R/ui.R` 2590, 2898: "Keep as real values" on a chart or table writes `codes_real` (`codes_keep()`), a tool control
  that changes the cautions shown, not the data.
- `R/fields_chart.R` 94: `prepare` of `as_numbers`, for the contract test only; the app never calls it.

## Tests

| Run | Before (`5d84ba0`) | After |
|---|---|---|
| fast | 678 of 678 | `[fast] 685 of 685 checks passed.` (exit 0) |
| heavy | 35 of 35 | `[heavy] 35 of 35 checks passed.` (exit 0), run right after the fast run |

The fast run gained the T5 checks: T5-1 (the contract test on chaRt, twelve rules), T5-2 (`tests/reference.rds`
rebuilt identically), T5-3 (the gated fields: what the chat may set), T5-4 (the reader), T5-5 (chaRt's own turn),
T5-6 (the interviewer's facts), T5-7 (the reflex folders). The contract test passes on chaRt, all twelve rules, and the
reference rebuilds identically: no number and no request of the four calls changed.

**No check was removed.** One was replaced by a stronger one: the key check ("ANTHROPIC_API_KEY appears in app.R and
R/ only in a comment") now also checks that `APP_LLM$key_var` is empty and `key_in_force()` never returns the
environment's key.

Mechanical changes, in the setup code of about ninety checks (no condition changed): eighty `session$setInputs(
chat_user_input = …)` became `chart_says()` (chaRt's own turn, as the shared chat calls it); `app_ui(` became
`chart_page(` (seven), `start_ui()` became `chart_start_key()` (six), `data_page_ui()` became `chart_tab_ui()`;
`md_text()` was taken out of about thirty comparisons of the log, which now holds plain text (`$content`) beside
the markdown the chat is sent (`$shown`); the escaping checks read `$shown`; `www/reflexes/` became
`www/chart_calls/` where a check reads chaRt's own reflex files (11-0, 11E-16, 13C-4, 9C-7, 9C-9 and 9C-10; 9C-7 now also needs a file in `www/chart_calls/`).

Rewritten for the new screen or flow, one line each:

- 6-B 7: the reply text is read with `reply_plain()`, md_text being gone from it.
- 6-C 2: the Label button is checked in the message's suggestions, not its text.
- 6-C 3: Treat proposes, Confirm reads (was: Treat reads).
- 6-C 4, 6-C 5: the row guess proposes on `row_unit`, Confirm makes the dictionary ready (was: the press wrote it).
- 6-C 21, 6-C 18: Suggest charts and Write headlines are logged as the analyst's controls; compared on role and content.
- 6-C 26: with no key, chaRt's own turn says `CHAT_NEEDS_KEY`, the shared chat's words (ruling 4), with no call.
- 6-C 27: before the dictionary is ready, a question returns NULL from chaRt's turn (the interviewer answers it).
- 6-C 28, 29, 30: the canvas has no chat or sidebar and carries the action bar; three pages; the Charts tab's order.
- 6-C 32: one say is a line, two are a list.
- 6-D 3, 6-D 4, 6-D 6: Treat and the row guess propose, then Confirm; the reader is run beside the canvas.
- 6-D 8: the canvas line is read through the markdown's escaping.
- 6-D 18: no shinychat call in chaRt's own files; `say()` goes through `chat_tell()` and the shared escaping.
- 6b-2: the page pulse is in the shared shell (`R/shell.R`), not `R/ui.R`.
- 7B-1: the `@font-face` rules are read from `www/chart.css`, which the page links.
- 7b-12: what one row is after a second file, through the upload and `row_unit` (was: the Data page's row box).
- 8A-9, 8A-10: Treat '-99' proposes, Confirm reads.
- 8B-3: the ready message's markdown is read from `$shown`.
- 8B-4, 8B-5, 8B-6, 8B-11: the Methodology part is inside the tool's tab; "Ask this" sends through `chat_send()`
  (`state$chat_sends`), and the canvas holds no request observer of its own.
- 11D-11: Read 'n' as numbers proposes, Confirm reads.

## The three pages, with a stand-in model

The app was run with stand-ins for `check_connection()`, `llm_complete()` and `chart_llm_json()` (a scratch launcher,
not committed): no request left the machine.

- **1400 px.** Start here: chaRt's text and steps, the shared key box, and "What leaves this machine" with the
  privacy, device, fonts and theme sentences; the docked chat beside it. Charts: the Data file card, then "The file as
  read" (Confirmed after the upload) and "What one row is" (Open), the dictionary and summary statistics closed, then
  the canvas with Suggest charts and Write headlines on its bar. Pressing "Treat '-99' as missing" in the chat put
  the card in "Awaiting confirm" with R's evidence; Confirm read the file again ("read with '-99' as missing") and the
  chat said so. Label the columns, then the row guess, proposed "one order"; Confirm made the canvas ready. Suggest
  charts drew two charts. Methodology: the page, the question table; "Ask this" opened Charts and the question was
  answered on the canvas.
- **390 px (phone).** Each page fits the width (no page scrolls sideways); the column table on Charts scrolls inside
  its card; the canvas's bar and value boxes stack.

## BLOCKING

None. `tests/reference.rds` rebuilds identically (T5-2), so no number R computes and no request of the four calls
changed. The open question is the ruling asked for above (a proposal over a confirmed gated value).
