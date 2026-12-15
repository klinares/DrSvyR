# chaRt: status

On the DrSvyR engine (phases T5 to T8, branch `template-engine`, 2026-12-13), after version 1.0 (tag
`chart-v1.0`, 2026-11-27). Not pushed. Built and tested at home on R 4.6.1 under Windows 11. No smoke
test makes a model call.

## What is true

chaRt turns one data file (CSV, TSV, or a sheet of an Excel workbook) into charts, a dashboard page
and a codebook. Three pages (Start here, Charts, Methodology) and one chat docked on the right. The
model proposes chart specs, headlines and summaries; R draws every chart, computes every number, and
checks every number and word the model writes against the chart's own facts. Every number R computed
before the move onto the engine is rebuilt identically at each run (`tests/reference.rds`, T5-2).

- **Four gated fields** (`R/fields_chart.R`): the file (set by the upload only; its value is the
  name and the start of the file's MD5), the values that mean missing, the text columns of a sheet
  read as numbers, and what one row is. The chat may propose a value; nothing is applied until the
  analyst presses Approve under R's summary in the chat (phase T8). The file stays gated and is
  confirmed by the analyst's own upload, in its box on the tab; the other fields' cards are behind
  Fill in by hand. The file is read with applied values only.
- **The interview** (phase T8): the chat interviews for the read options and what one row is; R's
  summary shows the file as read and what the values waiting would change. Approve makes the
  dictionary ready and opens the charts; the label editor can be used before it. Start over clears
  the fields and the approval; the charts already drawn stay, and "Use <file> again" chooses the same
  upload again.
- **Codes follow the file.** Values that mean missing confirmed for one file are out of date when
  another is read (a file of the same name counts), are not applied to it, and the tab offers
  "Apply them to this file", one press, which proposes them for Approve.
- **A saved data dictionary whose codes the field refuses** (one over 40 characters, say) is not
  applied, and the file is not read again; the card and the chat say why.
- **Survey data**: values that look like codes for missing are named until the analyst enters them
  as missing or keeps them as values. A weight or design column is named when the file is read;
  nothing applies them.
- **The report** ("Download the report" on the canvas's bar): the record of the session, on the
  shared `report_html()`. No row, no skill text; the key scrubbed. The export zip is the product.

**A proposal over a confirmed value** (phase T6, Kevin's ruling "Yes, keep it applied"): the
confirmed value stays applied until Confirm (since T8, Approve) replaces it. Read again, another sheet and another
upload during a pending proposal on the missing values, the numeric columns or the row unit use the
confirmed value (T6-1, T6-2); another file still puts the old missing values out of date until
"Apply them to this file". The reader's own wait for a pending proposal (T5's gap) is removed.

**The interviewer states only the analyst's values** (phase T7, Kevin's ruling "Yours, not R's
facts"): a number in an interviewer reply must be a field's value in use, a value waiting for
Confirm, or a number the analyst typed in the chat (`chart_chat_evidence()`, passed to the shared
chat as `mod_chat_server(evidence =)`). A figure only in FACTS ("order_id has 3000 distinct
values") is sent back once, then the reply is "No usable reply" (T7-1 to T7-4). R's offered codes
are in FACTS only, so the interviewer names one only once the analyst has typed or proposed it.
chaRt's own turn keeps its own checks.

## Test counts

- Phase T8 (this branch): `[fast] 701 of 701 checks passed.` `[heavy] 35 of 35 checks passed.`
  `tests/reference.rds` rebuilt identically. A first fast run after T8 step 7 was 700 of 701:
  the timing check 11C-6 saw compose take 51.6 s while other programs were loading the machine;
  the re-run passed with compose 1.9 s. The cause was not confirmed.
- Phase T7: `[fast] 695 of 695 checks passed.` `[heavy] 35 of 35 checks passed.`
- Phase T6: `[fast] 691 of 691 checks passed.` `[heavy] 35 of 35 checks passed.`
- Phase T5 Part C: `[fast] 689 of 689 checks passed.` `[heavy] 35 of 35 checks passed.`
- Part B (commit 129832d): `[fast] 685 of 685` `[heavy] 35 of 35`. Version 1.0: 678 and 35; its
  mutation scripts are in the history at commit 6e0122e (`git show 6e0122e:chaRt/STATUS.md`).

## What was seen, and by whom

- **Claude Code, T5 Part C**: a live run of the real server (`shiny::testServer` on the app, the
  home model, ten calls) on `tests/data/orders.csv`: the interview to a confirmed missing code and
  row, a chart asked for and changed in words, "How many orders were late?", "Apply the weights", a
  headline and one design with its review, and the report. The replies are word for word in
  `template/manager/phaseT5c_report.md`.
- **Claude Code, T5 Part B** (in-app browser, a stand-in model, nothing sent): the three pages at
  1400 px and 390 px, the missing-code and row confirmations, Suggest charts, and "Ask this" on
  Methodology (`template/manager/phaseT5b_report.md`). **The manager** ran Part B's fast test.
- Version 1.0's record of what was seen (Chrome and the in-app browser, the manager's look at the
  animated page and R's 39 headlines) is in the history: `git show dd9d277:chaRt/STATUS.md`.

## What nobody has seen

- **The pages since T5 by anyone but Claude**, and Part C's additions by eye: the "Apply them to
  this file" sentence and button, the refused-dictionary note, the report as a page.
- **The T8 interview by anyone**: R's summary, Approve, Fill in by hand, Start over and "Use <file>
  again" were driven only by the smoke test, with a stub model; no browser and no live model.
- **The work server**: the probe (`probe/`) and the app are not published there. Unknown: the
  graphics device, the fonts, ggiraph's system libraries, the time of an animated chart's frames.
- **Firefox and Safari**; **a real file of Kevin's**: every run used invented data.

## How to run the tests

From inside `chaRt/`, in PowerShell or the RStudio terminal, one run after the other, never together
(a second R process can leave an `Rplots.pdf` and fail 8A-1):

```
Rscript --no-init-file tests/smoke.R
$env:CHART_SMOKE = "heavy"; Rscript --no-init-file tests/smoke.R; Remove-Item Env:CHART_SMOKE
```

The fast run takes about 25 minutes here, the heavy run about 25 (Chrome, Node 22 or later, the
drawn frames). Two checks have time limits (11C-6, 9B-15): run them on a quiet machine.
`tests/llm_check.R` makes live calls and needs `ANTHROPIC_API_KEY` in R's environment.
