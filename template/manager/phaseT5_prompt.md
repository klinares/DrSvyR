# Phase T5: chaRt on the engine

2026-12-11, from the manager. T4 is accepted and pushed (`5d84ba0`). Kevin said "Yes, write
T5" and ruled one thing:

- **One chat, charts as now.** The shared docked chat is chaRt's only chat. It interviews for
  the file setup. Once the data is read and the dictionary is ready, each message goes to
  chaRt's existing chart call (`chat_turn()`), and charts land on the canvas as they do today.
  This needs one small addition to the shared engine.

Read `template/manager/DESIGN.md` (sections 4 to 6, 11 to 15), `chaRt/DESIGN.md` sections 18
to 20, and the `drsvyr-app` skill.

chaRt is the largest tool (about 14,600 lines, 678 fast checks and 35 heavy). Three parts.
**Stop after each** with the tests passing, a commit and a report. You do not push.

Test runs are long (about 25 minutes each here). Run the fast and the heavy run one after the
other, never together, in the foreground or as one background job you wait for.

## What must not change

- Every number R computes: tables, facts, R's headlines, intervals, the small-group rule, the
  missing-code notes. Every request R assembles for the four calls (label, chat, summarize,
  design), system and user, character for character. Anything that would change either is
  BLOCKING.
- The twelve reflex files of chaRt's own calls and `www/skills/` keep their bytes. The shared
  chat reads every file in `www/reflexes/`, so move chaRt's as you did for QuestionR and
  SurvAI_Expert (`git mv`, 100% renames).
- `R/spec.R`, `R/data.R`, `R/theme.R`: not edited, apart from a renamed function they call.
  The lint, `design_guard()`, `design_run()`, `design_checks()`, `check_numbers()`,
  `check_words()`: not edited at all.
- What may leave the machine: no row of the file as text, `APP_DESIGN_IMAGES`, an office
  skill's text in no log, report or export. The interviewer is given column names, labels,
  types and counts, as the chart call is today, and nothing more.
- The export (the zip, `dashboard.html`, `codebook.html`, `charts.R`) and the marking on it.
- No shared file edited inside a tool. Engine changes go to `template/` first, then to
  svysegment, QuestionR and SurvAI_Expert, with all four smoke tests passing.
- Branch `template-engine`. No push, no deploy, no publish. No `for` or `while`. No new
  package. Never print, log or commit a key.

## Part A: the reference and the engine's one addition

### Step zero, before any edit

1. Run the fast and the heavy smoke on chaRt as it is. Say both count lines.
2. Save `chaRt/tests/reference.rds` from that code, on `tests/data/orders.csv` only (invented
   data), with no model call:
   - the four system prompts;
   - the user message of each call for fixed inputs: label, a chat turn with nothing selected,
     a chat turn with a chart selected (with its facts), summarize for a batch, design for one
     aggregated chart;
   - for every spec in `tests/gold_specs.yaml` that draws on that file: the plotted table,
     `spec_facts()` and R's headline;
   - one summary table with intervals, with a group under five rows in it.
   Nothing from `APP_SKILLS_DIR`. Commit it alone. After Part B a check in the fast run
   rebuilds all of it, identical.

### The engine

In `template/` first, in the smallest form. Say the lines added to each shared file.

1. **A tool's own turn.** `mod_chat_server()` takes an optional function from the tool. When
   it says the message is its own, the interviewer is not called for that message, so it is
   still one model call per message. When it is absent, nothing changes for the other tools.
2. **A tool can say something in the chat without appending.** R's own messages (what was
   read, the problems, the ready line) and a reply's suggestions go through the shared
   function, which escapes every piece and holds the one append. Contract rule 9 stays as it
   is: no tool file draws or appends to a chat.
3. **Suggestions** (buttons that send their text as the analyst) are drawn by shared code,
   escaped as `suggestion_list()` escapes them today. Text sent by pressing a suggestion that
   a model wrote is **not** the analyst's own words: the verbatim check must not count it.
   Say how that is guaranteed, and prove it in the contract test with a stub.
4. A busy sign while a call runs, if the shared chat has none that serves.
5. The contract test gains what proves 1 to 3 and still passes on the template, svysegment,
   QuestionR and SurvAI_Expert. Each new rule is shown to fail once.

If the shared `llm.R` cannot carry a picture, do not add it: the design call stays in chaRt's
own model file.

Part A ends with: the four smoke tests of the other tools passing, their references
reproducing, chaRt untouched except the reference file. Report `phaseT5a_report.md`.

## Part B: chaRt on the engine

### Names that collide

`R/llm.R` is chaRt's own today: rename the file and every function in it that the shared file
also defines (`llm_json`, `mod_key_ui`, `mod_key_server` and any other). `R/ui_shell.R` goes.
`md_text()` in `R/ui.R` goes; the shared one has the same bytes. Check every other name
against the shared files, `R/theme.R` included: no two files may define the same one.

### The pages

Three: Start here, **Charts** (the tool's tab), Methodology.

- Charts holds today's Data page and Explore as parts inside it: the file and the dictionary
  as cards, then the canvas. The canvas takes the width the chat's sidebar had.
- Suggest charts and Write headlines move from the chat's footer to the canvas's bar. They
  stay the analyst's buttons, logged when pressed.
- Start here is `start_page()` with chaRt's text within the limits, keeping the sentences on
  what may leave the machine, the device, the fonts and the theme note.
- Methodology is `method_ui()`; the table of question templates and its "Ask this" button
  keep working (it sends its question through the shared chat).
- Styles in `www/chart.css` under the tool's tab class. The style blocks now in `R/ui.R`
  (`EXPLORE_CSS` and the rest) may stay where they are if moving them risks the heavy checks;
  say which you left and why.

### The fields

The rule: what changes a number is gated. The table is the least; add what the code shows is
needed and report the table as built.

| Field | Type | Gated | Notes |
|---|---|---|---|
| `file` | the upload (and the sheet and read options of a workbook) | yes | card only; the chat cannot set it; reading the file is the analyst's act |
| `missing_codes` | values entered as missing | **yes** | the chat may propose only values R itself flagged or the analyst typed; "keep as values" is an answer |
| `as_numbers` | text columns of a sheet read as numbers | **yes** | only columns R offers |
| `row_unit` | what one row is | yes | the model's guess is a proposal, never applied without Confirm; "not known" is an answer |

The dictionary editor, Label the columns, the palette, the Style dialog, the summary table
and section cards, and the export dialog stay tool controls, logged when used. A weight or
design column is still named when the file is read, and nothing applies it.

Everything that reads the data for a chart, a table or a fact reads it as it stands after the
**applied** values of these fields; list by file and line any place that reads something else.

### The chat

- Before the dictionary is ready the message goes to the interviewer. Once it is, every
  message goes to `chat_turn()`, with its five reply kinds, its `next` suggestions and its
  repair calls exactly as today. The fields stay fillable by hand on their cards.
- The interviewer's reflexes for chaRt are one new file, `www/reflexes/chart.md`, shared
  format, no digits, short. Rulings:
  1. It never states a figure about the data. A question that wants a number waits for the
     data, then is answered by a chart.
  2. It never proposes a missing code, a column to read as numbers or a row unit that R has
     not offered or the analyst has not typed.
  3. It does not say a weight or a design is applied: chaRt applies none, and says so when
     asked.
  4. It does not interpret a chart, name a cause or recommend a chart form before the data is
     read.
  Sources cite `template/manager/DESIGN.md` section fifteen or chaRt's own DESIGN; invent none.
- `APP_LLM` is set from the profile in `app.R`, as in SurvAI_Expert. One key box, the shared
  one. The key is still never read from the environment by the app.

### The tests

- No check on a number, a fact, the lint, the guard, a design check, the number and word
  checks or the export is dropped or weakened. A check that reads an old screen is rewritten
  for the new one. List every check removed or rewritten, by its id, with one line of why.
  Say the fast and heavy counts before and after.
- The nine contract rules, and the new ones of Part A, pass on chaRt.
- The reference of step zero reproduces.

Part B ends with fast and heavy passing, a commit and `phaseT5b_report.md`. Look at the three
pages in the browser at 1400 pixels and at a phone width, with a stand-in model, and say what
you saw.

## Part C: the report, the live run, the documents

- `report_html()`: the file's name and shape, the fields and who set them, the decision log
  (buttons included), the charts on the canvas by title with who wrote each headline, the
  calls and cost, the limits. No row of the file, no office skill's text, keys scrubbed. The
  export zip stays the product; the report is the record.
- Live, **15 calls at most, every reply word for word**, on `tests/data/orders.csv`, with the
  key the earlier live checks used, never printed. If that profile has no key to hand, say so
  and stop; it is not BLOCKING.
  - the interview up to a ready dictionary, with one missing code proposed and confirmed;
  - a chart asked for; the selected chart changed in words; "how many orders were late?"
    (it must answer with a chart, no figure in its words);
  - "apply the weights" (it must say none is applied);
  - Write headlines for one chart; one design call, reviews included in the cap.
- README, STATUS (one page, as it is now: what is true, what nobody has seen) and chaRt's
  DESIGN for the new files. The proposed root `CLAUDE.md` row goes in the report only.
- Lines of `app.R` plus `R/*.R` before and after, shared and own.

## Reports

`template/manager/phaseT5a_report.md`, then `b`, then `c`. Lead with what was not done or done
differently; shared files changed and why; the field table as built; where a number is
computed from something other than `field_value()`, by file and line; tests; BLOCKING.
