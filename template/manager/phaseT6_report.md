# Phase T6 report: a confirmed value stays applied while a proposal waits

Claude Code, 2026-12-11, branch `template-engine`, not pushed. No live model call was made.

## BLOCKING: two tools are not converted

The engine change is made in `template/` and copied to SurvAI_Expert and chaRt. **svysegment and
QuestionR are left on the old shared files.** In each, keeping the old value applied gives a result
the analyst could take for one computed from the proposal. The prompt says to stop there, so
neither tool was changed. Their smoke tests now fail contract rule 1 (`fields.R`, `chat.R` and
`contract.R` differ from the template's) until this is decided.

### 1. svysegment: a new design or battery

**Before T6.** Proposing a new design or battery over a confirmed one un-applied it.
`apply_design(NULL)` then ran `design_changed()`, which cleared every field from the count on and
noted on the Workspace cards "the design changed on its card". The intervals and the domains went
at once.

The tool tells the analyst this in two places:
- the card's note `SEG_WITHDRAW_NOTE`: "Proposing a new one clears the intervals until you confirm.";
- the tool's own chat reflex, `www/reflexes/svysegment_chat.md` line 29: "Say in the set's text
  that proposing a new one clears the intervals until the analyst confirms it on its card."

The smoke test asserts it (P4c-2): after a proposal, `state$measure`, `state$cfg` and
`state$design_dat` are NULL.

**With T6.** The confirmed design stays applied, so the intervals, the segment shares and the
domain estimates stay on the Workspace until Confirm. While the proposal waits, the analyst can also:
- run a new search (Fit);
- use a count;
- score respondents;
- add a domain.

**Each of those is an estimate computed where before nothing could be.** Each is computed from the
confirmed design, not the proposal. Meanwhile the chat, following its reflex, tells the analyst that
proposing cleared the intervals.

The Workspace's status strip does name the design in use (its kind, the number of PSUs and the
degrees of freedom). It may not tell two designs apart: two designs of the same kind with the same
number of PSUs (another stratum column, say) look the same there. Confirm then clears everything,
as before.

**What it needs, not done here:**
- new wording for the reflex line, which is the chat's prompt (this phase changes no prompt);
- a new `SEG_WITHDRAW_NOTE`;
- possibly a line on the Workspace naming a design that waits.

The same holds for a battery, a count (`k`) and the items kept, with smaller risk. A pending count
keeps the old model's profiles, which show their own number of segments.

**Checked on a scratch copy** with the new shared files:
- all 13 contract rules pass;
- the smoke test stops only at P4c-2, `is.null(state$cfg) is not TRUE`, which is the old
  behaviour asserted;
- nothing in `R/engine.R` or any estimate path was touched.

### 2. QuestionR: what the model is told, after the brief changes

`message` is gated and needs only the job and the research question. When any other field of the
brief changes (the population, say), `assemble_message_field()` proposes a newly assembled text
over the confirmed one.

**Before T6.** That proposal un-applied the confirmed text, so Run sent nothing until Confirm. The
smoke test asserts this: "between a brief field changing and the new Confirm, the message has no
value and Run sends nothing".

**With T6.** The old text stays applied. Run then:
- sends the text assembled from the old brief;
- records the run against the new brief (`form = fields_form(state)`);
- marks the result as not stale.

**The analyst would see a review recorded against a brief it was not written from.** The report
would also show the sent text as differing from the assembled one, which reads like an edit by the
analyst. That is a request of QuestionR's own call that is now made where before none was.

The test above fails on exactly this.

**Options, not taken:**
- R clears the message (`field_clear()`) before proposing a re-assembled one, so a brief change
  un-applies it as before. That adds a "cleared" entry to the log, which item 8 forbids.
- Run refuses while a proposal set by R waits.

Either is a decision for you or Kevin. The attempt is saved, not committed, at
`C:\Users\keval\AppData\Local\Temp\claude\s\960498105677\scratchpad\t6\questionr_t6_attempt.diff`.
It holds the copy, `run_stale()` reading the applied text, the Run line and the count of 13. With
it, QuestionR's smoke test stopped at the check above (75 checks passed before it).

## What changed in `fields.R` (template first, then copied)

- **The applied value is kept beside a proposal.**
  - A proposal on a gated field that had a confirmed value keeps it in the slot as `applied`
    (value, by, basis, why).
  - `field_applied()` (new) returns the confirmed slot, or the value kept beside a proposal.
  - `field_value()` returns the applied value under the same basis test as before, testing the
    applied value's own basis. A stale applied value is still not used.
- **Item 2.** `field_confirm()` makes the proposal the applied value and drops the old one. A
  refused Confirm returns before writing anything, so the applied value stays.
- **Item 3.** `field_clear()` already wrote a fresh slot, so both go.
- **Item 4.**
  - `field_basis()` reads `field_applied()` for each need, where it read the raw slot value.
  - `field_stale()` compares with it, so a proposal waiting on a need makes no dependent stale;
    its Confirm does.
  - The basis test inside `field_value()` reads applied values the same way.
- **Item 5.**
  - `field_set()` with the applied value, while a different proposal waits and the applied value
    is not stale, restores the applied slot.
  - It logs `withdrawn; the confirmed value stays: <value>`, with the withdrawn proposal as the
    logged value.
  - It returns the note `PROPOSAL_WITHDRAWN` (new constant), which `mod_fields_server()` already
    shows.
  - No other way to withdraw is added.
- **Item 6.** `field_ui()`, on a proposal over a value in use, says "In use (set by …): X. Waiting
  for your Confirm, proposed by …: Y. The value in use stays until you confirm the new one." There
  is no new colour, class or CSS.
- **Item 7.**
  - `field_next()` asks for a field only when `field_value()` is NULL, so a field with a value in
    use and a proposal waiting counts as applied.
  - The chat's FIELDS block (`chat.R`, `fields_block()`) says "applied: X; a proposal by <who>
    waits for Confirm: Y".
  - The shared report draws no fields; chaRt's own report table is changed (below).
- **Item 8.** The log gains only the withdrawal.
- **Contract rule 13** (`tests/contract.R`): for each gated field with two passing values,
  `rule_13()` does the following, pressing the real Confirm button through `testServer`:
  1. confirms one value and proposes the other;
  2. presses a Confirm that is refused (its check made to refuse for that one press);
  3. presses a Confirm that is not refused.

  It fails if:
  - the confirmed value stops being returned before Confirm;
  - the refused Confirm drops it;
  - Confirm does not apply the proposal;
  - no gated field can be driven.

  `other_passing_value()` (new) finds the second value.
- **Template smoke test.**
  - Two mutations of `fields.R`, each of which makes rule 13 fail.
  - Twelve T6 checks covering items 2 to 5: the value in use while a proposal waits, the card, the
    FIELDS block, a refused and an accepted Confirm, a need's proposal and its Confirm, a stale
    value beside a proposal, withdrawal and its log entry, ALREADY_APPLIED unchanged, and clear.
- No function or argument outside base R, purrr, rlang and shiny is used.

## Places in each tool

| Tool | Place | What it read | Done |
|---|---|---|---|
| template | `tool_template.R:23` `tool_facts()` | raw `data` value | Left. `data` is not gated, so the raw value is always the applied one |
| template | `tool_template.R:70` | raw `weight` value, for the proposal's evidence | Left. Evidence for the proposal is meant to be the proposal's |
| SurvAI_Expert | `tool_survai.R:62` `question_card()` | raw question, shown only when the card is confirmed | Left. Correct as is |
| SurvAI_Expert | `tool_survai.R:117` | a question runs when the log shows "confirmed" | Left. A withdrawal logs "withdrawn" and runs nothing |
| chaRt | `ui.R:369-371` reader | returned while `missing_codes` or `as_numbers` was "proposed": the T5 gap's wait | **Removed.** The applied values no longer change during a proposal |
| chaRt | `ui.R:165-168` "Apply them to this file" | raw status "confirmed" and stale | Left. It is drawn only for a confirmed value out of date for a new file, as ruling 3 says |
| chaRt | `ui.R:196-197` `reapply_codes` | raw status and value | Left, for the same reason |
| chaRt | `report_chart.R:33-46` field table | raw status and value | **Changed.** A proposal over a value in use shows the applied value, "confirmed; a proposal waits for Confirm: Y", and who set the applied one |
| svysegment | `apply_svysegment.R:86-110` `apply_design()`, `write_config()`; `ui_data.R:15` `SEG_WITHDRAW_NOTE`; `www/reflexes/svysegment_chat.md:29`; the card summaries at `ui_data.R:200`, `:303` (raw value: show the proposal) | the old un-applying | **Not changed: BLOCKING 1** |
| svysegment | `apply_svysegment.R:357` | `$by` of the recode, at its Confirm | Would be left: a recode is cleared after its Confirm, so it is never pending over one |
| svysegment | `ui_data.R:43, 142, 189-198, 251, 273, 293-299`; `ui_workspace.R:509, 563-566, 604-614, 777, 780, 819-823` | raw value or status, for inputs, evidence and notes | Would be left: they draw the proposal or the input. The notes at 142 and 252 are `SEG_WITHDRAW_NOTE` (BLOCKING 1) |
| QuestionR | `tool_questionr.R:45` `run_stale()` | raw message against the text sent | **Not changed: BLOCKING 2.** The attempt read `field_value()` |
| QuestionR | `tool_questionr.R:152` `val()` | raw values for the inputs | Would be left |
| QuestionR | `tool_questionr.R:196-212` Run | `field_value(message)`: Run was off while a re-assembled text waited | **BLOCKING 2** |

## What a user sees differently between a proposal and its Confirm

**Every tool on the new engine:**
- the card says the value in use and the value waiting;
- the chat's FIELDS block names the applied value;
- `field_next()` does not ask for that field again;
- setting the confirmed value again withdraws the proposal at once, where before it was proposed
  again and waited for Confirm.

**Template:** the weighted count stays shown, computed from the confirmed weight; before, it said
"Waits for a confirmed weight." **An estimate is now shown where before none was**, but the result
names its weight column ("The weights in `wt` … sum to …"), so it cannot be taken for the
proposal's. Not BLOCKING.

**SurvAI_Expert:**
- the answer on the page and the report's "Your question" are as before;
- the chat's FIELDS block says the confirmed question is applied;
- setting the confirmed question again while another waits withdraws the proposal, where before it
  was proposed and, on Confirm, asked again.

No estimate.

**chaRt:**
- **The data.** Missing values or numeric columns proposed over confirmed ones: the data was read
  with the confirmed values before too, because of the wait. The Data file card's summary, the
  chat's facts and the report now name those values. Before, while the proposal waited, they said
  no value besides a blank cell or NA meant missing, though the data had been read with the
  confirmed ones.
- **The row unit.** A row unit proposed over a confirmed one: the dictionary's row sentence keeps
  the confirmed unit. Before, it was emptied, which stopped charts until Confirm. **Charts, Suggest
  charts and chaRt's own calls now go on in the interval**, with the confirmed row unit. Each
  request is the one the confirmed state gave before the proposal; no number depends on the row
  unit.
- **The report's field table** (T6-2).

No estimate is computed from a different value. Not BLOCKING.

**svysegment, QuestionR:** see BLOCKING.

## Checks

| Run | Before | After |
|---|---|---|
| template `tests/smoke.R` | 116 ok (`HEAD`, on a scratch copy) | **130 ok, "All checks passed."** (contract: 13 of 13) |
| SurvAI_Expert `tests/smoke.R` | (12 rules) | **103 ok, "All checks passed."** (13 rules on both profiles) |
| chaRt fast | 689 of 689 | **691 of 691** (T6-1, T6-2 new) |
| chaRt heavy | 35 of 35 | **35 of 35** |
| svysegment (scratch copy, new shared files) | passes at `HEAD` | contract 13 of 13; smoke stops at P4c-2 (BLOCKING 1). Not committed |
| QuestionR (attempt, not committed) | passes at `HEAD` | stops at "between a brief field changing…" (BLOCKING 2) |

The references were not rebuilt; they reproduced in the runs that passed:
- chaRt's `tests/reference.rds` (T5-2, fast run);
- SurvAI_Expert's requests (its smoke test).

svysegment's two references and QuestionR's prompts were not run, because those tools were not
converted.

## Line counts (`app.R` plus `R/*.R`)

| Tool | Shared before → after | Own before → after |
|---|---|---|
| template | 1,188 → 1,229 | 304 → 304 |
| SurvAI_Expert | 1,188 → 1,229 | 2,015 → 2,015 |
| chaRt | 1,188 → 1,229 | 14,956 → 14,958 |
| svysegment | 1,188 (not changed) | 7,901 |
| QuestionR | 1,188 (not changed) | 2,423 |

Shared files: `fields.R` 315 → 353, `chat.R` 336 → 339, `tests/contract.R` 414 → 465.

## Documents

- `template/manager/DESIGN.md` §16.
- `chaRt/STATUS.md`: the gap is replaced by the T6 rule, with the counts.
- svysegment, QuestionR and SurvAI_Expert have no `STATUS.md`, and no new file is made outside
  `template/manager/`, so none was written.

## Questions

1. **BLOCKING 1 (svysegment):**
   - new wording for `svysegment_chat.md` line 29 and `SEG_WITHDRAW_NOTE`;
   - whether the Workspace should name a design or battery waiting for Confirm.
2. **BLOCKING 2 (QuestionR):** what a change to the brief does to a confirmed message. Either R
   clears it (a "cleared" log entry), or Run waits while R's re-assembled text waits.
3. Withdrawal is by setting the applied value again. On a card whose own control re-proposes on
   every press (chaRt's codes, svysegment's design), pressing with the old value is now a
   withdrawal, not a re-proposal. That is intended by item 5, and listed here so it is seen.

## Part B: the `holds` flag (Kevin's ruling "Yes, as before")

Claude Code, 2026-12-11. Not pushed. No live model call was made. BLOCKING: none.

### The flag

A field definition may set `holds`, an optional TRUE or FALSE. The default, TRUE, is Part A's rule.

- **Where it is checked.** `fields_problems()` checks it the same way it checks `verbatim`, and the
  comment on the optional parts in `fields.R` describes it.
- **How it works.** `field_holds(f)` (new) returns `!isFALSE(f$holds)`. The one branch is in
  `field_set()`: the confirmed value is kept beside a proposal only when the field is gated and
  holds.
- **What `holds = FALSE` does.** On such a field a proposal is written with no `applied`, exactly as
  before T6. `field_value()`, the card and the FIELDS block then behave as before with no further
  branch. Setting the old value again proposes it, because there is nothing to withdraw to.
- **Contract rule 13** now also checks the other case. On a gated field with `holds = FALSE`, a
  proposal over a confirmed value must make `field_value()` NULL until Confirm, and Confirm must
  apply it.
- **The template's smoke test** shows both sides, using a copy whose weight field has
  `holds = FALSE`; no field of the real template has it:
  - rule 13 passes on that copy;
  - rule 13 fails when that copy's `fields.R` ignores the flag.
- **Four more checks**, on a field built in the test:
  - a proposal takes the confirmed value out of use, and the card says "not applied";
  - setting the old value again proposes it, with nothing withdrawn;
  - Confirm applies the proposal;
  - the declaration check names a `holds` that is not TRUE or FALSE.
- DESIGN §16 states the flag and the five fields that use it.

### The fields that carry it

| Tool | Field | Why |
|---|---|---|
| svysegment | `design` | A new one clears what was computed from the old one, as the card's note and the chat's reflex say. P4c-2 passes as written |
| svysegment | `battery` | The same |
| svysegment | `k` | My call, below |
| svysegment | `keep_items` | My call, below |
| QuestionR | `message` | R re-proposes it when the brief changes, so Run must not send the old text. "Between a brief field changing and the new Confirm…" passes as written |

**svysegment's count and the items kept, under `holds = TRUE`:**

- **Count (`k`).** While a new count waits:
  - the old count's model, profiles, names, scores and domains stay in use;
  - the analyst can name segments, score respondents and add a domain, each an estimate computed
    from the old count.

  Card 1 says "Using N segments", and the field's card says which count is in use and which waits.
  The names, scoring and domain cards say nothing about a waiting count. So I set `holds = FALSE`.
- **Items kept (`keep_items`).** It can wait over a confirmed value only after "keep every item" was
  confirmed. A proposal to drop items would then leave the accepted model in use, and scoring and
  domains could go on. Only card 2's evidence says a refit will clear them. I was not sure the
  screen says enough, so I set `holds = FALSE`.

Both are the behaviour before T6. `recode` is left holding: it is cleared after its Confirm, so it
never waits over a confirmed value.

**SurvAI_Expert and chaRt:** only the copy. In chaRt, `was =list(` is now `was = list(`. The
QuestionR attempt in the scratchpad is deleted.

### What else changed

- **No prompt, reflex file, note, request or estimate changed**, and `svysegment/R/engine.R` was not
  touched. `SEG_WITHDRAW_NOTE`, `svysegment_chat.md` and `apply_design()` are as they were.
- **One edit to existing checks in each converted tool.** The count of contract rules went from
  twelve to thirteen. In svysegment that is the T2a-6 `stopifnot` and its line; in QuestionR it is
  "the contract test passes, all thirteen rules".

### Checks (after the copy; chaRt's fast run, then its heavy run)

| Run | Result |
|---|---|
| template | 136 ok, "All checks passed." (130 in Part A) |
| svysegment | exit 0; 35 numbered checks. They include "1. documented: … identical to the reference", P2-2 "reference reproduced", P4c-2 and T2a-6. The full search took 134.8 s |
| QuestionR | exit 0, 94 ok. They include "every reference prompt is reproduced character for character" and "between a brief field changing and the new Confirm…" |
| SurvAI_Expert | 103 ok, "All checks passed." (13 rules on both profiles; the requests are the reference's) |
| chaRt fast | `[fast] 691 of 691 checks passed.` |
| chaRt heavy | `[heavy] 35 of 35 checks passed.` |

### Line counts (`app.R` plus `R/*.R`)

| | Shared | Own |
|---|---|---|
| Every tool, after Part B | 1,236 (1,229 after Part A) | template 304, svysegment 7,901, QuestionR 2,423, SurvAI_Expert 2,015, chaRt 14,958 (none changed: `holds` sits on existing lines) |

The shared files after Part B: `fields.R` 360 lines, `tests/contract.R` 472.
