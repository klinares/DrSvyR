# Phase T2: svysegment on the engine

2026-12-10, from the manager. Kevin said "Yes, write T2". Read `template/manager/DESIGN.md`
(sections 4 to 6 and 11) and the `drsvyr-app` skill first.

Three parts. **Stop after each one** with the tests passing, a commit, and a report. Do not
start the next part until the manager answers.

## What must not change

- No estimate. `tests/reference_phase1.rds` and `reference_phase2.rds` reproduce exactly, and
  the smoke test says so. Anything that would change a number is BLOCKING: stop and ask.
- `svysegment/R/engine.R` is not edited.
- No new decision is asked of the analyst that the tool does not ask today, and none is
  removed. Every input that exists today survives as a field or as a tool control.
- No shared file is edited inside `svysegment/`. If the engine lacks something, change it in
  `template/` first, with the template's smoke test passing, and list it in the report.
- Branch `template-engine`. No push. No new packages. No `for` or `while`.

## The pages

Three: Start here, **Segments** (the tool's own tab), Methodology. Project, Design, Items,
Review and Workspace become cards on Segments, drawn with `app_card()`, in this order:

| Card | Holds |
|---|---|
| data | the file, the survey context, the research question |
| design | the sample design |
| battery | the items, the nonresponse codes, complete cases |
| segments | the search and the number of segments (today's card 1) |
| items | which items to keep (card 2) |
| names | the segment names (card 3) |
| groups | the domains, their recodes and readings (card 4) |

The layout inside Segments is yours. Its styles go in `www/svysegment.css` under
`.app-tool-svysegment`.

## The fields

A field is gated when its value changes an estimate. Where several inputs make one decision
that R checks jointly, they are **one field of type `map`** with one Confirm; the tool keeps
its own selectors and hands the map to `field_set()`. The evidence beside Confirm is the table
R already draws.

| Field | Type | Gated | Check | Notes |
|---|---|---|---|---|
| `data` | choice | no | the file reads | upload or the demo |
| `context` | text | no | today's | the analyst's words; one field or today's several, your call |
| `question` | text | no | none | optional; `unknown = "No research question set"` |
| `design` | map: kind, the columns for that kind, quota | **yes** | `build_design_frame()` runs and `design_checks()` has no STOP | replaces "Check design" and the Review screen's `assert_design_ok()`; evidence is the checks table with its warnings |
| `battery` | map: items, nonresponse codes, complete cases | **yes** | `build_item_frame()` runs; at least three items | evidence is the item table |
| `k_range` | map or two numbers | no | today's limits | the search stays a button; it is an action, not a field |
| `k` | number | **yes** | a K the search fitted | today's "Use" |
| `keep_items` | columns | **yes** | today's rules | today's "Keep" and refit |
| `names` | map | no | one name per segment, English | the chat drafts with a `draft` reply; the analyst accepts or edits, as today |
| `domain` | column | no | today's | the domain being added |
| `hypothesis` | text | no | none | always the analyst's own words; keep it required or optional as it is today |
| `recode` | map | **yes** | `check_map()`, all six rules | the old `recode` reply becomes a `set` on this field |

If the Review screen holds a setting of its own (a seed, a number of replicates), it becomes a
field with today's default already applied; say which in the report. If it holds none, it goes,
and the configuration is written when `design` and `battery` are both applied.

A domain is added several times. The three domain fields describe the one being added; "Add"
moves it into the list and clears them. That needs a shared `field_clear()`, logged, in
`template/R/fields.R`.

A change to `design` still clears the intervals and not the search, as it does today. Express
it through `needs` and staleness where that gives the same result; where it does not, keep
today's clearing code and say so.

## Rulings on the chat

1. The chat never offers a design, a battery, a K or a recode unasked. It sets one only from
   what the analyst said, and R checks it. Asked for a view on K, it answers as
   `my_assessment`, from the facts on the card, and still does not set it.
2. Ranking diagnostics stay rankings. No reply turns a rank into a verdict.
3. The chat is never given a respondent row, a standard error, or the replicates.
4. `hypotheses_come_first` holds: the reading of a domain is not shown, and not in FACTS,
   until the hypothesis field is applied or, if optional, passed over by the analyst.
5. `www/ai_reflexes.md` becomes `www/reflexes/svysegment.md` in the shared format, with no
   digits. Drop any reflex the interviewer file already covers; list what you dropped.
6. svysegment's own `R/llm.R` cannot keep its name. The key, connection and JSON code is the
   shared file's. What is left (drafting names, readings, the summary) moves to one own file.

## Part A: the shell and the setup

The three pages; cards data, design and battery as fields; the shared chat docked, able to
interview through those three cards; cards segments to groups still working as they do today,
inside `app_card()`, fed by `field_value()`. The old chat may stay on those four cards for this
part only.

Ends with: contract rules 1 to 5 and 8 pass; both references reproduce; smoke test passes.
Rules 6 and 7 may fail on the four later cards; say exactly where.

## Part B: the four working cards

Fields `k_range` to `recode`; the shared chat everywhere; the old chat module and its reply
types removed; the reflex file moved.

Ends with: all eight contract rules pass; both references reproduce; one live run on the demo,
**15 calls at most, every reply in the report word for word**. The run must show: the design
proposed and not applied until Confirm; a hypothesis set in the analyst's exact words; and a
recode the chat sends that **R refuses and sends back** (the check uses the replicates, which
the chat does not see, so choose a recode that fails rule by rule on those). If the model will
not send one, say so and do not spend more calls on it.

## Part C: the report and the count

The HTML report goes through `report_html()`: today's content as its sections, the decision
log with "After results", the Methodology limits. `HANDOVER.md` and the root `CLAUDE.md` row
for svysegment updated to the new file names. Lines of `app.R` plus `R/*.R` before (8,324 at
Phase 4g) and after, shared and own counted separately.

## The report for each part

`template/manager/phaseT2a_report.md`, then `b`, then `c`. Lead with what was not done or done
differently. Then: every shared file changed and why; the field table as built; where a
computing function still reads something other than `field_value()`, by file and line (the
manager will read these); test results; anything BLOCKING.
