# Phase T8 report: every tool interviews, one Approve confirms, start over

Claude Code, 2026-12-13, branch `template-engine`, not pushed. No live model call was made. The plan
is `phaseT8_plan.md`; the engine is written up in `DESIGN.md`, section 18.

## What you will see

In all five tools, the same flow:
- **The tab shows no field form.** It shows the results, the report, and the boxes for your own
  material: the template's data file, QuestionR's questionnaire, chaRt's file chooser, svysegment's
  survey file. Every other card is behind one **Fill in by hand** link.
- **The chat interviews you**, one field at a time, and fills the fields. R checks every value.
- **R posts one summary in the chat** when a stage is filled: each value, and who set it. It makes
  no model call and works with no key.
- **Approve**, on a strip under the conversation, confirms every proposal in the summary. The next
  step (Run, the answer, the charts, the search) needs that approval to still hold. **Change
  something** asks which value to change.
- **Any later change ends the approval.** R posts a new summary that says what changed.
- **Start over** is in the chat's header. Typing "start over", "restart", "go back to the
  beginning" and the like brings the same question. R asks first; on yes every field and approval
  is cleared and the chat forgets the conversation. Results already shown stay, marked stale.
- **With no key**, the tab says so first, above Fill in by hand. That route ends in the same summary
  and the same Approve.
- No model reply can approve, confirm or start over. Only your click.

## What was built, step by step

`git log --oneline 7d0c3d0..HEAD`, oldest first:

| Step | Commit | What |
|---|---|---|
| 1 | `4f3dbce` | The engine in `template/`: the field parts `own_box` and `stage`; the approval functions, `field_approve()`, `fields_restart()`, `hand_route()`; R's summary, the strip, Change something and Start over in the chat; contract rules 4, 6 and 13 changed and rules 14 to 17 new. The template moved onto the interview. |
| 2 | `b66fe95` | The shared files copied byte for byte into QuestionR, SurvAI_Expert, chaRt and svysegment, with the interview still off there. Every smoke test passed. |
| - | `25a7619` | Contract rule 14 changes a field no other field needs, so the stage stays ready. |
| 3 | `3ab0655` | QuestionR: the interview fills the brief; Approve confirms what the model is told and unlocks Run. |
| 4 | `be1a93b` | SurvAI_Expert: the interview sharpens the question; Approve asks it. The public profile moved to Llama 4 Maverick. The live check gained its public step, dry-run only. |
| 6 | `4e1f224` | svysegment: four stages (the survey and the search, the count, the items, the names and the comparison); the search starts on the survey stage's Approve. |
| 6 | `b335d4a` | svysegment: results from before a start over stay on their cards, marked stale, with an earlier report. |
| - | `b3a85b4` | Engine fixes: a waiting field is not asked again; a stage's own step keeps its approval; a tool's own no-key line; chaRt's own box in rules 6 and 13. |
| 5 | `f7ad97b` | chaRt: the interview fills the read options and what one row is; Approve opens the charts. |
| - | `bc496a4` | SurvAI_Expert: on the public copy with no server key, the hand route says the assistant is not available. |
| - | `db5201b` | svysegment: a comparison approved with its recode leaves the report available, with no second Approve. |
| 7 | `f0be2c0` | The interview is the only flow: the old Confirm button, the old `field_ui()` and the `interview` switch are gone. Shared files copied to all five. |

Step 8, this report, `DESIGN.md` section 18 and the READMEs, is the commits after these.

## Checks

As last run after step 7. Every run was seen to finish.

| Tool | Before T8 | After step 7 |
|---|---|---|
| template | 140 | 206 passed |
| QuestionR | 94 | 109 passed; every reference prompt reproduced |
| SurvAI_Expert | 103 | 117 passed. The contract also passes under `SURVAI_PROFILE=public`. `reference_requests.rds` is identical apart from the public cases' model id and routing preference |
| chaRt fast | 695 | 701 of 701. `reference.rds` rebuilt identically |
| chaRt heavy | 35 | 35 of 35 |
| svysegment | exit 0 | exit 0, with T8-1 to T8-9. The full search table is unchanged: K 2 to 10, loglik -8995.7 to -8752.8, all converged, 124.7 s |

- **One chaRt run failed once.** The first fast run after step 7 was 700 of 701. The timing check
  11C-6 saw compose take 51.6 s while other programs were loading the machine. The re-run passed,
  with compose at 1.9 s. The cause was not confirmed.
- **Step 8 changes only documentation.** No smoke test reads a README, a STATUS or `DESIGN.md`, so
  none was run again for it.

## Where the build differs from the plan

1. **svysegment's `k_range` needs only `data`.** The plan kept `needs = c("design", "battery")`.
   That locked up: the survey stage's Approve is what applies the design and the battery, and it
   needs `k_range` filled first. The `k_range` check never reads the design or the battery, and the
   configuration written is identical. It also moved to a card of its own, "The counts to fit".
2. **svysegment's results after a start over.** The tool's existing path empties its results when
   the fields are emptied. So at the restart, before that path runs, R stores what each card shows
   as display text. It is shown under each card, marked stale ("From before you started over…").
   No computing code reads it.
   - The report from then is a separate download, **Earlier report (before the restart)**. It is
     stored only when segments had been scored.
   - Only one is kept: a later start over with results replaces it.
   - It is not merged into the new report.
3. **svysegment's search does not always run on the survey's Approve.** If the search has already
   run on exactly these settings (`search_current()`), it is kept. An Approve after a change that
   does not touch the search (the notes, say) does not rerun three minutes of fitting.
4. **chaRt's `file` stays gated and is confirmed by your own upload**, as before T8, not by
   Approve. Every other field of the stage needs it, so Approve could never be what confirms it.
   Contract rules 6 and 13 skip a gated own-box field that another field of its stage needs; that
   is only chaRt's `file`.
5. **chaRt details.**
   - Approve makes the dictionary ready and opens the charts: what one row is reaches the
     dictionary only while the approval holds.
   - The label editor stays usable before Approve.
   - After a start over, the data, the dictionary and the charts drawn are set aside as they were,
     and a **"Use <file> again"** button chooses the same upload again.
   - "Apply them to this file" (codes confirmed for the file before) now proposes the codes; your
     Approve applies them. Before T8 it set and confirmed them in one press.
6. **SurvAI_Expert's `work` profile.** `key_env` is now the name `SURVAI_WORK_API_KEY`. Rule 17
   needs a variable's name there, and the placeholder was not one. `base_url` and the model ids are
   still placeholders, for you to fill in at work.
7. **SurvAI_Expert details.**
   - The survey and data cards are behind the hand route, with the question's card.
   - The summary lists every optional survey row, as "not given" when empty.
   - The survey fields are in the same stage as the question. So changing one after an answer, and
     approving, asks the question again.
   - "Show me how in R" on Formulas now proposes the question and waits for your Approve. Before,
     it asked at once.
   - The live check's uncovered question is a fixed one, because `tests/gold.csv` has none.
   - The public step is written and dry-run only. The dry run plans 26 of its 30 calls.
   - On the public copy with no server key, the hand route says the assistant is not available
     right now, in place of the shared line about pasting a key, since there is no key box.
8. **Engine additions beyond the plan.**
   - `approval_keep()`: after a stage's own step runs on an Approve, what it did to the values in
     use stays approved (svysegment's recode empties the next comparison's fields). It confirms
     nothing, and only `chat.R` may call it.
   - `field_next()` skips a field waiting for Approve, so the chat does not ask for it again.
   - `hand_route(no_key =)`: a tool's own no-key line.
   - `field_approve()` takes `summary_extra`, so it compares the rows you saw with the rows now.
   - Contract rule 14's change step picks a field no other field needs, so the stage stays ready.
   - Rule 16 gives the analyst's own material before it opens the hand route, and checks the closed
     tab again after it is given.
   - A refused Approve drops the summary, says why, and posts it again.
9. **Kept from the old path after the cleanup.**
   - `CHAT_NEEDS_KEY`: chaRt's own turn still says it ("…filled by hand on its card").
   - `CHAT_UNKNOWN_OWN` keeps its wording: "…confirmed or has waiting for Confirm".
   - The helper names: `field_confirm()`, `card_state()` and the "confirmed" status.
10. **svysegment's items stage.** With items dropped, the items Approve removes them, clears the
   search, the count and the cards after them, and R shows the survey again. Its Approve reruns the
   search on the items kept. That is the existing path; the plan said only "the refit".

## Not verified

- **No tool was driven by a person in a browser with a live model.** Every check used a stub model.
- **The interview's quality with a real model is untested**: how many turns it takes, whether it
  keeps to one field, whether it reads the APPROVAL and CHANGE lines.
- **No live call was made**, including SurvAI's public check.
- **Nothing was pushed, merged or deployed.**

## What you can try

From the repository root, in R:

```r
shiny::runApp("template")
shiny::runApp("QuestionR")
shiny::runApp("chaRt")
shiny::runApp("svysegment")
shiny::runApp("SurvAI_Expert")   # the work profile; for home: Sys.setenv(SURVAI_PROFILE = "test") first
```

SurvAI's public profile is `Sys.setenv(SURVAI_PROFILE = "public")`, with `OPENROUTER_API_KEY` set.

**With a key** (pasted on Start here; SurvAI's public copy uses the server's):
- The chat asks its first question. The tab shows only your own box and the Fill in by hand link.
- Answer it. When the stage is filled, R's summary appears in the chat, with Approve and Change
  something under it.
- Press Approve: the step runs. Change a value: the approval ends and a new summary says what
  changed.
- Press Start over: R asks first; on yes the fields go, the results stay marked stale, and the chat
  asks the first question again.

**With no key:** the tab says "The chat needs a key: paste one on Start here, or fill in by hand."
above the link. Fill in by hand, and the same summary and Approve appear in the chat.

**The tests**, from inside each tool's folder, one at a time:

```
Rscript --no-init-file tests/smoke.R
```

chaRt's heavy run: `$env:CHART_SMOKE = "heavy"; Rscript --no-init-file tests/smoke.R; Remove-Item Env:CHART_SMOKE`.
svysegment's takes about three minutes; chaRt's fast run about 25.

**SurvAI's live check**, from inside `SurvAI_Expert/`:

```
$env:SURVAI_PROFILE = "public"; $env:LIVE_DRY = "1"; Rscript --no-init-file tests/live_check.R
```

That is the dry run: no network, no cost. Without `LIVE_DRY`, and with your `OPENROUTER_API_KEY`
set, it is the live run: at most 30 calls, about **USD 0.15 to 0.25**. It waits for your yes.

## The reflex text for your Claude project

Nothing below is written into any file. The shared `interviewer.md` is the same in all five tools.

### New reflexes for `www/reflexes/interviewer.md` (plan section 7, exactly)

```
### interview_as_a_methodologist
- **When:** Always.
- **Say:** You interview the analyst as an expert survey methodologist: ask for what the work
  needs, one field at a time, explain what R found in plain words, and when it helps, say what a
  methodologist would weigh before choosing. Their answers fill the fields.
- **Never:** Ask them to fill a field by hand when they can answer you.
- **Source:** DrSvyR DESIGN, phase T8.

### propose_with_a_reason
- **When:** The analyst asks you to choose a value, or says they have no view.
- **Say:** Propose one value, with one reason resting only on FIELDS and FACTS, name the main
  alternative and what would favour it, and say the choice is theirs.
- **Never:** Set the value before the analyst agrees to it.
- **Source:** DrSvyR DESIGN, phase T8.

### the_summary_is_rs
- **When:** FIELDS has an APPROVAL line.
- **Say:** R has shown every value for approval; do not restate them. Answer questions about any
  of them, and offer your assessment of one if the analyst wants it.
- **Never:** Say that a value is approved, or that you approved or confirmed anything.
- **Source:** DrSvyR DESIGN, phase T8.

### change_one_field
- **When:** The analyst asks to change a value, or FIELDS has a CHANGE line.
- **Say:** If it is not clear which field, ask; then ask for its new value, or set it from what
  they said, and leave every other field as it is.
- **Never:** Empty or reset fields; only R starts over.
- **Source:** DrSvyR DESIGN, phase T8.

### own_material_in_its_box
- **When:** The NEXT FIELD is entered in a box on the page.
- **Say:** Say what to put there and where the box is, point to its card, and wait.
- **Never:** Ask the analyst to paste it into the chat.
- **Source:** DrSvyR DESIGN, phase T8.
```

Plan section 7's rewording of `confirm_is_the_analysts`: "presses Confirm on its card" becomes
"presses Approve under R's summary, in the chat".

One caution: FIELDS has an APPROVAL line every turn, one per stage, even before a summary. So
`the_summary_is_rs` as written applies always. Its When could read "FIELDS says R has shown its
summary".

### Lines that still say Confirm or Fit, with proposed wording

Shared, `www/reflexes/interviewer.md` (all five tools):

| Reflex | Line | Now | Proposed |
|---|---|---|---|
| `confirm_is_the_analysts` | When | "A gated field: one that needs Confirm." | "A gated field: one that needs the analyst's Approve." |
| `confirm_is_the_analysts` | Say | "…not applied until the analyst presses Confirm on its card, where R's own checks are shown beside it, and name one alternative…" | "…not applied until the analyst presses Approve under R's summary, in the chat, where R's own checks are shown with it, and name one alternative…" |
| `confirm_is_the_analysts` | Never | "Do not press, promise or urge Confirm, …" | "Do not press, promise or urge Approve, …" |
| Persona | | "…and the analyst confirms every decision that can change a result." | "…and the analyst approves every decision that can change a result." (optional) |
| `plain_words` | Say | "Use the words on the cards." | "Use the words of R's summary and the fields' labels." (not Confirm, but the cards are now behind Fill in by hand) |

`changes_after_results` says "a confirmed field". The field status is still "confirmed", so it can
stay.

`QuestionR/www/reflexes/questionr.md`:

| Reflex | Line | Now | Proposed |
|---|---|---|---|
| `run_does_the_work` | Say | "…once what the model is told is confirmed on its card." | "…once what the model is told is approved under R's summary, in the chat." |
| `the_cards_are_the_analysts` | Say | "Point to the card: the analyst pastes the questions there, and edits and confirms what the model is told there." | "Point to the questionnaire box on the Questions tab for the questions. What the model is told is shown last in R's summary, where the analyst approves it, and can be edited under Fill in by hand." |

`SurvAI_Expert/www/reflexes/survai.md`:

| Reflex | Line | Now | Proposed |
|---|---|---|---|
| `the_library_answers` | Say | "…say that pressing Confirm on the question's card asks it, …" | "…say that pressing Approve under R's summary, in the chat, asks it, …" |

`chaRt/www/reflexes/chart.md`:

| Reflex | Line | Now | Proposed |
|---|---|---|---|
| `only_offered_values` | Say | "…and say that pressing Confirm on the card applies it." | "…and say that pressing Approve under R's summary, in the chat, applies it." |
| `no_reading_of_charts_before_the_data` | Say | "…once the data is read and what one row is is confirmed, …" | "…once the data is read and what one row is is approved, …" |

`svysegment/www/reflexes/svysegment_chat.md`:

| Reflex | Line | Now | Proposed |
|---|---|---|---|
| `proposing_clears` | Say | "…clears the intervals until the analyst confirms it on its card." | "…clears the intervals until the analyst approves it under R's summary, in the chat." |
| `the_search_is_pressed` | Say | "The search runs only when the analyst presses Fit on the segments card. You may set the counts to fit when asked; then say that Fit runs the search." | "The search runs only when the analyst presses Approve under R's summary of the survey, in the chat. You may set the counts to fit when asked; then say that the survey's Approve runs the search." (The name could become `the_search_is_approved`.) |

`draft_targets` ("The analyst accepts or edits it on the card") can stay: the names draft box is
still on card 3.

There is no `www/ai_reflexes.md` in svysegment. Its reflexes for the report's writing model are
`www/reflexes/svysegment.md`, read by `R/ai_reflexes.R`. It has no Confirm or Fit button line; its
"does not fit latent variable models" is about the analyst. `template/www/reflexes/template.md` has
none either.

## Found in the code, not changed (this step changes no code)

- `template/R/tool_template.R`, line 127, R's evidence beside the weight: "check the codebook
  before you confirm."
- `svysegment/R/ui_workspace.R`, line 280: "Confirm the design and the battery above first; the four
  cards follow."
- `svysegment/README.md`: the "What is where" row names `R/ui_shell.R`, which no longer exists
  (now `R/shell.R`). "Settings" names `WISE_LLM_WORK` and `SVYSEGMENT_LLM`, which no code defines
  now (the endpoint is the shared `APP_LLM`). Both are older than T8 and were left alone.

## Questions waiting on you

1. **The live check on Llama 4 Maverick**: may it run? About USD 0.15 to 0.25, at most 30 calls.
2. **The call caps on the hosted SurvAI copy** (`CALLS_PER_WINDOW`, `CALLS_PER_DAY`): left as they
   were. The live check's turn count will say how much to raise them.
3. **The reflex text** above: the five new reflexes, the rewording, and the lines in the tools'
   own files.
4. **The work server's routes** (handoff section 5, question 5): does it offer both the Anthropic
   `/messages` route and the OpenAI `/chat/completions` route?
5. **Empty optional rows in a summary**: they are listed as "not given" (SurvAI shows every optional
   survey row). Should they be left out?
6. **chaRt's `file`**: should it stay gated and confirmed by the upload?
7. **svysegment's earlier report**: should it be merged into the new report, not kept as a separate
   download?
8. **CLAUDE.md**: may its out-of-date layout row (`ui_shell.R`) be updated? Every tool is on the
   shared `app_shell()`.
9. **The push of `template-engine`**: may it be pushed?

## What did not change

No estimate, no prompt to a reviewer or pipeline model, no reference file. No package. No key in any
file. Nothing pushed, merged or deployed.
