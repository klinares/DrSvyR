# svysegment: phone surveys and the one-page workspace

Version 0.1, 2026-12-08. Written in the Claude project (the manager); built by Claude Code, one
phase at a time. Each phase ends with a report in `svysegment/manager/` that the manager reviews
before the next phase starts.

The phase prompts, answers and reports, HANDOVER.md and QUEUE.md were removed on 2026-12-14. Read
any of them with `git show 8858cee:svysegment/manager/<file>`.

## 1. What changes and what does not

svysegment is a working app. This is not a rebuild. Three things change:

1. It accepts phone surveys that carry an interviewer ID and a weight, with no strata or sampling
   units in the file.
2. Everything after the configuration is approved happens on one page: a chat on the left and
   four cards on the right, in place of six tabs.
3. Domains and their recodes are chosen after the segments are named. The app no longer writes a
   scored survey file.

What does not change: `R/engine.R` (it stays in step with WISE `source_code.R`), the weighted
EM, the BCH correction, the replicate variance, the rule that R computes every number and the
model only writes prose about conclusions R reached, the rule that no respondent record reaches
a model, and the standalone HTML report built in R.

## 2. Rulings (Kevin, 2026-12-08)

| Topic | Ruling |
|---|---|
| Scope | Keep the working tool. No API, no library search in the chat, no factor arm, no database, no skills route for now |
| Phone surveys | Interviewer ID (the interviewer who completed the interview) is the PSU. Region and urban/rural are not used as strata |
| Variance | Replication stays. Weighted pseudo-likelihood with no replication was considered and dropped, because it gives no intervals |
| Layout | One page after the fit: chat plus four cards (how many segments, items, names, compare groups) |
| Diagnostics | Discrimination and bivariate residuals are computed and summarised; the plots sit behind "Show the evidence" and stay in the report |
| Visuals | Each card shows one chart, with 95% intervals |
| Segment count | The analyst chooses the range to fit and the count to use |
| Domains | Chosen and recoded on card 4, after the model is fitted and named, because the names prompt the hypotheses |
| Recode maps | The model may propose a map; R must prove it correct before it is offered; the analyst approves |
| Scored file | Not written. Scoring stays internal, because BCH needs it |
| Report | Downloadable standalone HTML. Numbers from R, prose drafted by the model and checked |
| Coding | Claude Code does all of it and reports to the manager |
| Maintenance | Fewer lines, not more. Sections the tool can live without are removed |
| Test model | Llama 4 through OpenRouter at home; Opus 5 at work |

## 3. The design kinds

The Design screen asks how the sample was drawn. The answer is frozen at Review and printed in
the report.

| Kind | In the file | PSU | Strata | Variance | Said in the report |
|---|---|---|---|---|---|
| `documented` | Strata, sampling units, weight | As named | As named | Stratified jackknife (today's behaviour) | Design-based |
| `interviewer` | Interviewer ID, weight | Interviewer | One constant stratum | Delete-one-interviewer jackknife | Reflects interviewer workload and the weights; not sample clustering |
| `groups` | Weight only | 50 groups, assigned from a hash of the respondent id | One constant stratum | Delete-one-group jackknife | Reflects the weights only |

A stratified jackknife with one stratum is the delete-one jackknife, so all three kinds go
through `build_rep_design()` unchanged.

A separate tick box, "Respondents were selected by quota, not at random", changes wording only:
intervals are described as model-based (they hold if selection is unrelated to the answers once
the weighting variables are accounted for) and the phrase "margin of error" is not used.

What the analyst is told for `interviewer` and `groups`:

- Degrees of freedom are the number of PSUs minus one. Few interviewers means wide intervals.
- Raking or post-stratification in the weights is not re-done inside the replicates, so the
  weights are treated as fixed. Intervals are somewhat conservative for anything related to the
  weighting variables.
- The checks print the workload: interviewers, and the fewest, median and most interviews.

## 4. The workspace page

Setup tabs stay: Start here, Project, Design, Items, Review. The Recode tab goes (see card 4).
After Review is approved the analyst lands on the workspace.

- **Status strip** across the top, always visible: file, respondents, design kind and PSU count,
  model calls used, Export.
- **Chat** in a fixed column on the left (about 360 px), collapsible. Suggested questions change
  with the open card.
- **Four cards** on the right. One is open at a time. A closed card is one line stating the
  decision made. A card is locked until the one before it is decided, and goes stale when an
  earlier decision changes.

| Card | Chart | The analyst decides |
|---|---|---|
| 1. How many segments | Segment sizes at each count, with intervals | The range to fit, then the count to use |
| 2. Items | One row per item showing how answers differ across segments, in rank order | Which items to keep. Dropping one reruns the search and asks for a reason, which is logged |
| 3. Names | A profile per segment: the answers that set it apart | The name and description of each segment |
| 4. Compare groups | Dots with intervals by group, separated pairs marked | Which variables to compare, the hypothesis for each, and the recode |

Rankings stay rankings. Discrimination, bivariate residuals and the level-to-pattern ratio have
no reference distribution under a pseudo-likelihood, so no threshold or verdict is attached to
them: "ranks last of 11", never "weak item".

## 5. The chat

One model call per message. The reply is exactly one of:

| Type | What it does |
|---|---|
| `explain` | A few sentences about the open card, from the facts R supplied |
| `point` | Opens a card or marks a row |
| `draft` | A segment name, a description or a reading, for the analyst to accept or edit |
| `recode` | A proposed map for a domain (section 6) |
| `ask` | One question back to the analyst |
| `cannot` | Says what it cannot do and why |

The chat never presses a decision button. Each turn is given the open card's facts as R wrote
them, the decisions so far and one exchange back; it has no long memory. Every number in a reply
is checked against the facts (`validate_numbers()`); a reply that fails is tried once more, then
shown flagged. The model still never sees a standard error or a respondent record, and R still
decides which groups differ.

## 6. Recode maps

The model sees the variable's label, its value labels and the count per value, and returns old
value to new category. R offers the map only if:

1. every value present in the data is mapped exactly once, and no value is invented;
2. declared nonresponse codes stay missing;
3. for an ordered variable, only neighbouring values are merged;
4. new labels are non-empty and distinct;
5. weighted and unweighted totals are the same before and after;
6. every new level clears a minimum interview count and is non-empty in every replicate.

A failed map goes back once with the reason, then is shown as "could not recode this". The
analyst sees a before-and-after table and approves it. Meaning (whether two categories belong
together) is the analyst's call; R cannot check it.

For each domain the analyst writes a one-line hypothesis. The report prints it beside the
result, lists every recode with who proposed it, and states how many domains were examined.

## 7. What is removed

| Removed | Why |
|---|---|
| Six tab modules (Search, Model, Names, Scoring, Domains, Outputs) | One workspace module replaces them |
| The Scoring tab and the scored survey file | Ruled out; `predict_segments()` stays for BCH |
| The Recode tab | Moves into card 4 |
| The search, configuration and diagnostics narration prompts | One chat call replaces them |
| The prompt and reflex cards on Start here | The chat explains itself |
| The work folder guard and scaffolding | Only if downloads no longer need a work folder; Claude Code confirms |

Not removed: comments that record a fixed bug, `R/engine.R`, the decision log, the error log.

## 8. Rules for every phase

1. Work on a branch; do not push. Small commits.
2. No `for` or `while`; purrr. Tidyverse style, `=` inside functions, `<-` at top level.
3. Files in `R/` hold only function definitions and constants. No new file unless one is deleted.
4. No new packages, except `shinychat` in Phase 3 (and a plain fallback if it is not on the work
   mirror).
5. `R/engine.R` is not edited. If a change seems to need it, stop and report.
6. Keep line endings as they are in each file.
7. Report lines per file before and after. Only Phase 3 may increase the total.
8. Do not invent package functions or arguments; check the installed help.
9. End each phase with `Rscript --no-init-file tests/smoke.R` passing and a report in
   `manager/phaseN_report.md`, then stop.

## 9. Phases

| Phase | Builds | Model calls |
|---|---|---|
| 1 | Design kinds, the checks, the wording. Demo results unchanged | None |
| 2 | The workspace page with four cards and no chat. Scoring tab, scored file and Recode tab removed; domains and recodes on card 4 | The existing ones only |
| 3 | The chat, the facts per card, the number check on replies. Narration prompts removed | Yes |
| 4 | Report additions (hypotheses, domains examined, recode log, item-drop log) and a shorter Start here | No new ones |

## 10. Open

1. Is `shinychat` on the work mirror?
2. How many interviewers do the phone surveys have? Phase 1's workload table answers this on the
   first real file.
3. Does `llm_complete()` need a second request format for OpenRouter, or only new settings?

## 11. Changes after Phase 1 (2026-12-09)

Where this section and an earlier one disagree, this section holds.

1. **Phase 1 is accepted.** The three design kinds, the checks and `design_words()` are built on
   branch `phone-workspace`; the demo's documented design is identical to the saved reference.
   The code grew by 229 lines (8,712 to 8,941). That is accepted, and Phase 2 must finish below
   8,712.
2. **The search key hashes the items and the weight only.** The fit does not use strata or PSUs,
   so a change of design must not force a new search. It must still clear the intervals and
   everything after them (Phase 1 already does this).
3. **Under a quota, nothing is called "design-based".** `design_words()` gains the word for the
   estimator ("design-based" or "model-based"), and every label, caption and column that names
   it reads from there.
4. **Intervals on card 1 are for the chosen count only.** Intervals need one refit per replicate,
   so computing them at every count would multiply the wait. Card 1 compares the counts on point
   estimates (sizes, fit, convergence) and says so; intervals appear once a count is chosen.
5. **Domains are not part of the frozen configuration.** Review freezes the design and the
   battery. Domains are added afterwards on card 4 and never invalidate the model.
6. **One download.** The report is the only output. Its tables can already be saved as CSV from
   inside it.
7. **The chat column arrives in Phase 3.** Phase 2 builds the page so that a left column can be
   added without moving the cards.

## The report as a dashboard (27 December 2026)

Kevin, on svymeasurement's dashboard report: "let's standardize it and adapt it to svysegment so
that the output generally follows a similar dashboard feel." The dashboard's parts moved to the
shared `R/report.R` (template/manager/DESIGN.md, 4.7) and this tool's report uses them. It is
still one self-contained HTML file with every section in order.

- The first page (`report_first_page()`): six tiles (`report_tiles()`), what was found, a brief
  on each part with a link into its detail, and the segments' positions as a figure. No tile
  says good or poor.
- The narrative, which was one long Summary section, is now a section for each of its headings
  (`seg_report_sections()`), and each sits under a tab with the tables that belong to it
  (`REPORT_TABS`). The section of tables called Segments is now Segment sizes and positions, so
  it is not confused with the narrative's The segments. `tests/smoke.R` fails if a section has
  no tab.
- The adviser writes the first page's words: the summary, what it does not answer, and a brief
  on the design, the segments, how far to trust them and the groups (`REPORT_BRIEFS`,
  `prompt_report_summary()`), in one request with a higher length ceiling. They are checked
  number by number, reviewed in the Download step and marked until reviewed. With a key the
  summary is now written when no groups were compared too, and again when the segments' names
  change. With no key, or for a part left empty, the tool's own sentences stand
  (`report_briefs_default()`).
- No estimate changed: the report only arranges what was already computed.

Not done: the adviser does not choose which tiles or tabs there are; those are fixed.
