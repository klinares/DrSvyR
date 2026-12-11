# Phase T2, Part A: report

2026-12-10. Branch `template-engine`, not pushed. No live model calls were made by any test.
Part B has not been started.

## Not done, or done differently

1. **A proposed design clears the intervals at once, not at Confirm.** The engine's
   `field_value()` returns nothing for a field whose confirmed value has been replaced by a
   proposal. So proposing a new design withdraws the old one: the configuration, the
   intervals and the domains are cleared, and the search is kept. Today's "Check design"
   cleared them at the same moment. The new design is used only after Confirm, which writes the
   configuration again. The Workspace cards show their "Cleared" note, as today. A new battery
   proposal also withdraws the battery and clears the configuration until Confirm. Today a
   re-Summarise left the configuration in place until Approve. No estimate is affected either
   way. If the manager would rather keep the old value in use until Confirm, that is a change to
   `field_value()` in the shared engine.
2. **Review is gone.** It held no setting of its own: no seed, no replicate count. Once
   `design` and `battery` are both applied, the configuration is written
   (`R/ui_data.R:397`, `write_config()`). Its two log entries, "Analysis configured" and
   "Design confirmed", are written as Approve wrote them. `assert_design_ok()` still runs
   there, so a design with a STOP can never reach the configuration, although the check
   already refuses it.
3. **`battery` needs `data` only, not `design`.** Today the Items screen did not wait for the
   design. Making the battery need the design would make a design change ask for the battery
   again, which today's tool does not do.
4. **The survey context is five fields**, today's boxes: `survey`, `population`, `topic`,
   `notes`, `question`. `notes` and `question` are optional. The other three are required with
   `unknown = "Not given"`, so the interview asks for them and "not known" passes. "Not given"
   and "No research question set" are stored as `""` in `state$survey` / `state$context` /
   `state$question`, which is exactly what an empty box gave today.
5. **The old Workspace chat stays on the four later cards** for Part A, as allowed. It sits in
   a column beside them on Segments. The shared chat is docked on the right of every page and
   interviews through the data, design and battery cards. The card the old chat answers about
   was the open accordion panel. It is now the card last clicked (`input$cards`, set by a click
   on the card), falling back to the first undecided card. Its `point` reply scrolls to the card
   and opens its "Show" details (message `ws-open`), and still marks the row (`ws-mark`).
6. **The four working cards are inside `app_card()`, unchanged inside.** Each card's body is
   today's outputs. The card's state is computed by svysegment:
   - waiting, until the configuration exists and the card before is decided;
   - confirmed, once decided (card 4 stays open);
   - stale, when cleared.
   A card is redrawn only when its state or summary line changes, so the inputs inside it keep
   their values. The accordion's lock is gone, because a waiting card has no body.
7. **Best practices moved to Methodology**, as `method_ui(more = ...)`, because Start here is
   now the shared `start_page()`. One phrase changed with it: "On Items" became "On the survey
   card".
8. **`WISE_LLM` is kept as svysegment's own settings block** in `R/llm_svysegment.R:62`,
   beside the shared `APP_LLM` (`R/llm.R:11`). The four later cards' drafting still reads it.
   Both name Claude Sonnet 5.5. Part B should fold it into `APP_LLM`.
9. **Ruling 6, done early:** `R/llm.R` is now the shared file. svysegment's own model code
   moved to `R/llm_svysegment.R` (git sees a rename). The key, connection and JSON code there
   is deleted in favour of the shared copies, which were byte-identical apart from
   `parse_json_block`'s error wording. `llm_json` and `llm_complete` became `seg_llm_json` and
   `seg_llm_complete`, and the old chat's functions gained a `ws_` prefix. Other renames to
   avoid two definitions of one name:
   - svysegment's markdown `log_table` became `md_table`;
   - its `report_html` became `seg_report_html`;
   - `root_cause` was dropped from `core.R` (identical to the shared one);
   - `R/ui_shell.R` was deleted (the shared `shell.R` replaces it).
   `engine.R` mentions `llm_json` in two comments only and was not edited.
10. **Found and not fixed (pre-existing):**
    - `survey_context_text()` (`R/core.R:189`) returns `": "`, not `""`, when every box is
      empty: `paste0()` with zero-length vectors and a literal. Today's tool sends that to the
      writing model too. The field path reproduces it exactly, and the smoke test says so. It
      is a one-line fix, but it changes a prompt, so I left it for the manager.
    - Today a new file did not clear `item_frame`. With fields, the battery goes stale instead.
11. **No `www/svysegment.css`:** nothing on Segments needed a style of its own. The `ws-*`
    styles are already in the shared `drsvyr.css`.
12. **The key box checks a server key when the app starts** (shared `mod_key_server`). It asks
    the endpoint for its list of models; no prompt is sent. My browser check showed
    "Connected" from the `.Renviron` key. No test does this.

## Shared files changed (in `template/` first; template smoke test passes, 83 checks)

| File | Change | Why |
|---|---|---|
| `R/fields.R` | `format_value()` shows a map entry with several values as `a, b` | the battery's items and codes were run together by `unlist()` |
| `R/fields.R` | `field_ui(..., control = NULL)`: the tool's own selectors replace the default input and its button; the who-line and the proposal's Confirm stay | design and battery keep today's selectors and hand a map to `field_set()` |
| `R/fields.R` | optional field part `example = function(state)`, checked by `fields_problems()` | the contract test cannot guess a passing map |
| `tests/contract.R` | `passing_value()` uses `f$example(state)` first, only if it passes the check | as above |
| `tests/contract.R` | `call_name()` no longer fails on a call whose function is itself a call (`f(x)(y)`) | rules 4 and 5 stopped on svysegment's code |
| `tests/smoke.R` (template's) | four checks for the above | |

## The fields as built (`R/fields_svysegment.R`)

| Field | Card | Type | Gated | Needs | Required | Check | Unknown |
|---|---|---|---|---|---|---|---|
| `data` | data | choice (uploads, then the demo) | no | | yes | the file reads | |
| `survey` | data | text | no | data | yes | none (verbatim) | Not given |
| `population` | data | text | no | data | yes | none (verbatim) | Not given |
| `topic` | data | text | no | data | yes | none (verbatim) | Not given |
| `notes` | data | text | no | data | no | none (verbatim) | Not given |
| `question` | data | text | no | data | no | none (verbatim) | No research question set |
| `design` | design | map: kind, quota, the kind's roles | **yes** | data | yes | kind known; every role given and a column; `build_design_frame()` runs; `design_checks()` has no STOP | |
| `battery` | battery | map: items, na_codes, complete | **yes** | data | yes | at least three items, each a candidate item; codes numeric; `build_item_frame()` runs | |

Evidence beside Confirm:
- design: the checks table with its warnings and the replicate sentence, as the Design screen
  drew them;
- battery: the item plot and table, as Items drew them.

A refused design shows R's checks on what was tried.

`tool_facts()` gives the chat:
- the files, rows and columns;
- the design kinds and roles;
- the nominated columns;
- R's checks on a proposed design;
- the candidate items with labels;
- the nonresponse codes with counts.

No respondent row, no standard error.

## Where computing code reads something other than `field_value()`

Only the setup module reads the fields. The single observer at `R/ui_data.R:425` reads
`field_value()` for every setup field. It then copies the applied values into today's state
slots, in today's order:
- `apply_data()` (`:316`);
- `apply_context()` (`:330`);
- `apply_design()` (`:357`);
- `apply_battery()` (`:382`);
- `write_config()` (`:397`).

When a field is withdrawn or stale, its copy is removed. Everything downstream still reads
those copies, unchanged from today:

- `R/model.R` `build_cfg()` 70–84: `state$item_frame`, `design_kind`, `design_quota`,
  `na_codes`, `context`, `question`. `config_summary()` 106–125: `item_frame`, `design_dat`.
  Also 599 (`item_frame$dictionary`) and 628 (`context`, `question`).
- `R/results.R`:
  - `item_frame` 28, 579, 602, 776;
  - `design_dat` 30, 904, 905, 910;
  - `context` 753, 838;
  - `question` 822, 882, 884;
  - `raw` 879.
- `R/report_bundle.R`: `design_checks` 78, `raw` 471.
- `R/ui_workspace.R`:
  - `item_frame` 150, 508, 514, 630, 643, 645, 684, 771, 787;
  - `design_dat` 506, 516;
  - `raw` 773, 967, 1017, 1028, 1096, 1104;
  - `na_codes` 774, 943;
  - `context` 180, 1039; `question` 181;
  - `codebook` 947; `cfg` 159, 944.

The four later cards also keep their own decisions in state (`dimension`, `items_decided`,
`labels`, `domains`), as today. Those become fields in Part B.

## Tests

- **svysegment smoke test** (`Rscript --no-init-file tests/smoke.R`): passes (exit 0), ending with the full search: 200 starts, K 2 to 10, 165 s.
- **Both references reproduce:**
  - "1. documented: design frame, checks, degf, scales and intervals identical to the
    reference";
  - "P2-2. reference reproduced: search, fit, intervals, evidence, coverage; domains identical
    jointly and equal to 1e-10 one at a time" (as before T2).
- **New checks:**
  - T2a-1 to T2a-6, which include a configuration built through the fields that is identical
    to the old Review path's (except `out_dir`);
  - P4-4, rewritten for `start_page()`;
  - P4c-2, rewritten through the field.
- **Contract test on svysegment:** all eight rules pass. Rules 6 and 7 pass on the setup
  fields only, because the four later cards are not fields yet, so the rules do not see
  them.
- **Template smoke test:** all checks pass.
- **Browser:**
  - The three pages appear, and Best practices is on Methodology.
  - Demo file → design proposed with its checks → Confirm → battery proposed with its table
    → Confirm → card 1 opens with the file, 1,516 respondents, stratified jackknife, 84 PSUs
    and 81 degrees of freedom in the strip.
  - No console or server errors.

## BLOCKING

None. No estimate moved. `engine.R` is unchanged.
