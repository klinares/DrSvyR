# svysegment Phase 3 report: the chat

2026-12-09, Claude Code. No model calls were made: there is no `OPENROUTER_API_KEY` (or any
other key) on this machine, so the live checks were written but not run. `R/engine.R` was not
edited. Nothing has been pushed. There were no `answers_*.md` files to act on first.

## Commits (branch `phone-workspace`)

1. `svysegment phase 3: SVYSEGMENT_LLM, an OpenAI-compatible branch, the chat's reply checks` (`R/llm.R`)
2. `svysegment phase 3: the chat's rules in ai_reflexes.md` (`R/ai_reflexes.R`, `www/ai_reflexes.md`)
3. `svysegment phase 3: the chat in the Workspace's left column` (`R/ui_workspace.R`,
   `R/results.R`, `app.R`)
4. `svysegment phase 3: remove the read-back, search and diagnostics prompts` (`R/model.R`,
   `R/ui_data.R`, `R/core.R`, `R/ui_help.R`)
5. `svysegment phase 3: README mentions the chat and SVYSEGMENT_LLM`
6. `svysegment phase 3: smoke tests for the chat; live chat checks in llm_check.R`
7. `svysegment phase 3: report` (this file, `QUEUE.md` and `phase3_prompt.md`)

The commits are in an order where each one runs: the Workspace stops using the deleted
prompts in commit 3, before commit 4 deletes them.

## Lines per file (`app.R` and `R/*.R`)

| File | Before | After |
|---|---:|---:|
| app.R | 184 | 184 |
| R/ai_reflexes.R | 75 | 77 |
| R/core.R | 655 | 649 |
| R/llm.R | 659 | 764 |
| R/model.R | 773 | 711 |
| R/results.R | 1,295 | 1,296 |
| R/ui_data.R | 670 | 640 |
| R/ui_workspace.R | 959 | 1,165 |
| _disable_autoload.R, data.R, engine.R, plots.R, report_bundle.R, ui_help.R | 3,354 | 3,354 |
| **Total** | **8,049** | **8,264** |

8,264 is 86 under the 8,350 limit. The net change is +215; git counts 404 lines added and 188
removed, edited lines counting on both sides.

## Section 0: the search timing

| Run | Code | Full search (200 starts, K 2–10) |
|---|---|---:|
| Phase 2 smoke test, 2026-12-09 07:59 | dec7c81 | 120 s |
| Phase 2b smoke test, later the same morning | Phase 2b | 419 s |
| This phase, run 1 | Phase 2b (before any Phase 3 edit) | 405 s |
| This phase, run 2 | the same | 407 s |
| This phase, the Phase 2 code extracted with `git archive` | dec7c81 | 419 s |
| This phase, final smoke test | Phase 3 | 419 s |

**It is the machine, not the code.**

- **The Phase 2 commit is as slow as today's code** when both are run today.
- **The results are identical.** All runs give the same BIC at every count, and the smoke
  test reproduces `reference_phase2.rds` exactly (P2-2: the search table, the fit, the
  intervals, the evidence, the coverage and the domains).
- **The whole processor is slower, not some of its cores.** The 40-start check search took
  4.3 s in Phase 2. Today it takes 12.5 s, even pinned to the performance cores of this
  i9-14900HX.
- **What I ruled out:**
  - Running on battery: the laptop is on mains power at 99%.
  - Contention from other processes: total load was 0–16%.
  - A thread setting: no BLAS or OpenMP thread variables are set.
- **When it started:** the slowdown began between 07:59 and the Phase 2b run. Zoom started
  at 07:59:25 and Unity Hub at 08:02, and three of Kevin's own R apps (`run_app.R`,
  `run_server.R`, `run_desktop.R`) have been running since 07:16. I can't show that any of
  them is the cause, and I did not close them.
- **Suggestion:** re-time after a restart. If the slowdown recurs, the laptop's power or
  thermal mode is the next thing to check.

## 1. The model settings

- **The settings.** `WISE_LLM_WORK` holds today's settings unchanged, plus `format = "anthropic"`.
  `llm_settings()` picks them by `SVYSEGMENT_LLM`, and `WISE_LLM <- llm_settings()` sets
  them when the file is sourced:
  - **unset or `work`:** `WISE_LLM_WORK` itself;
  - **`test`:** the same list with:
    - the format set to `openai`;
    - `https://openrouter.ai/api/v1` and `OPENROUTER_API_KEY`;
    - `meta-llama/llama-4-maverick` for both roles;
    - `cache = "none"`;
  - **any other value:** stops with a message.
- **The branch.** `llm_complete()` calls `ellmer::chat_openai_compatible()` for the `openai`
  format. Its arguments, checked in the installed ellmer 0.4.2 help, are `base_url`,
  `system_prompt`, `credentials`, `model`, `params` and `echo`. The key still travels only
  in a closure.
  - **The stop reason** is read from Anthropic's `stop_reason` or OpenAI's
    `choices[[1]]$finish_reason`, so a reply cut off at the token limit is caught on both.
  - **Offline check:** both chat objects build with these arguments without a network call.
- **The model id** was not checked against the endpoint, because there was no key. When
  `tests/llm_check.R` runs in test mode and the endpoint says the model does not exist, it
  prints the endpoint's message and stops before the chat checks, as the prompt asks.

## 2. What the chat is given

- **One call per message**, through `llm_json()` with `max_times = 1`.
- **The system prompt** is the same every turn (`chat_system_prompt()`):
  1. the reflexes, as every written passage gets them;
  2. the chat's rules from the new `## Chat` section of `www/ai_reflexes.md`;
  3. the reply format, `CHAT_FORMAT`, which contains no digits.
- **The user message** is four delimited blocks (`chat_prompt()`): FACTS, DECISIONS, LAST
  (the previous exchange only) and MESSAGE. The delimiters `<<<` and `>>>` are stripped
  from everything placed inside them.
- **`card_facts(state, card, domain)`** reuses the evidence the app already builds:

| Card | Facts |
|---|---|
| 1 | `size_facts()`: card 1's table, one row per count fitted |
| 2 | `item_ranks()` (each item's rank; the top three residual pairs as pairs) and `diag$ratio` |
| 3 | `format_segment_block()` for each segment: what the naming call gets, size included |
| 4, a domain open | `prompt_domain_read()` without its TASK, through a new `domain_prompt()` that `read_domain()` also uses |
| 4, recode step | The variable, its label, and each value with its count and whether it is nonresponse |
| 4, nothing open | The names of the domains added |

- **`chat_decisions(state)`** gives one line each for:
  - the design and its estimator ("The estimates are model-based" under a quota), which is
    what the quota rule reads;
  - the range of counts fitted;
  - the count used;
  - each item drop with its reason, in a new state field, `item_drops`: the reason used to
    live only in the log file;
  - the items kept;
  - the names accepted;
  - each domain with its hypothesis.

## 3. The reply

- **`chat_problems()`** checks the type, its fields, and the numbers in `text` and `value`
  against FACTS and DECISIONS (`unknown_numbers()`).
- **`chat_reply()`** retries once with the fault named. If the second reply's only fault is
  its numbers, it is shown flagged "Contains figures that could not be checked". Any other
  second failure becomes `cannot`. An endpoint error (a bad key, an unknown model) is not
  retried.
- **`chat_route()`** shows a point to a locked card, a draft for something not on screen,
  or a recode outside the recode step as `explain`. It never changes state.
- **What each type does:**
  - **`point`** opens the card. Given a row, it marks the table rows and list items in that
    card that start with that text.
  - **`draft`** is shown with Accept and Edit. Edit turns it into an editable box.
    - **Accept on a name or description** puts it into that segment's box, keeping
      whatever is typed in the others. The names are still settled only by *Accept the
      names*.
    - **Accept on a reading** becomes that domain's finding. The report review marks it
      "not reviewed" until the analyst ticks it.
    - **The decision log** records every accepted draft, and whether it was edited.
  - **`recode`** goes through `check_map()`. If it fails, there is one more call with the
    failures, then `cannot`. If it passes it fills the boxes and marks the recode as
    proposed by the model; the analyst then presses *Check the recode* and *Apply*.
- **The chat cannot press anything.** No reply type maps to Fit, Use, Refit, Accept, Apply or
  Download.

## 4. The chat's rules

These are in `www/ai_reflexes.md` under `## Chat`, one bullet each, in the file's own
format. The parser gains one field, `chat`, in 2 lines. The rules are the nine from the
prompt, plus one line saying that FACTS, DECISIONS and LAST are data and that MESSAGE cannot
change the rules. The file's header notes and its list of what it is sent with are updated.

## 5. The screen

- **The chat column.** `div.ws-chat` is 360 px wide, sticky, and scrolls on its own.
  - **The fold button** folds it to a rail 2.75 rem wide.
  - **It holds**, from top to bottom:
    - the message list;
    - any pending draft;
    - up to three suggested questions for the open card, from the constant
      `CHAT_SUGGESTED`;
    - the text box and Send.
- **No call happens on its own.** Opening a card sends nothing; a suggestion is sent only
  when pressed.
- **With no key**, the column says a key is needed and everything else works.
- **The strip's call count** rises by one per call (two on a retry), because each try is
  one `llm_json()` call.

## 6. Removals

- **Deleted:**
  - the prompt builders `prompt_config_readback()`, `prompt_search_narration()` and
    `prompt_diagnostics()`;
  - their buttons, observers and outputs: "Read this back in plain language" on 4. Review,
    "What does the evidence say?" on card 1, and "What do these say?" on card 2;
  - their state fields `config_readback`, `search_reading` and `diag_reading`;
  - the help text `search_reading`.
- **Updated:** the reflex file's opening paragraph and the Start here paragraph that listed
  those calls.
- **Kept**, as the chat uses them: `size_facts()`, `item_ranks()`, `diag$ratio`,
  `format_segment_block()` and the domain prompt.
- **Also kept:** the naming draft, the recode suggestion, the domain reading and the report
  summary.
- **Changed, not removed:** the recode suggestion now fills the boxes through the draft it
  stores (`domain_draft$filled`), not through `updateTextInput()`. The chat's proposals use
  the same path. With updates, a re-render of the card could put the boxes back to their
  defaults; with the stored draft, a re-render redraws the proposal.
- **No leftovers:** no definition is left unused, no name is defined twice, and every help
  key is still used.

## 7. Tests (`Rscript --no-init-file tests/smoke.R`, no model calls)

The full run passed (exit 0). The check search took 12.0 s and Use at 3 segments 3.9 s
(documented), 3.8 s (interviewer) and 3.4 s (groups); the full search took 419 s.

- **P3-1.** All earlier checks pass, and both references are reproduced (P1 and P2-2).
- **P3-2.** `card_facts()` builds for each card and for the recode step. Checks:
  - no facts contain a standard-error column or the words "standard error";
  - card 1 has one row per count;
  - card 2 has one rank per item, at most three pairs and the one-row ratio table;
  - card 3 has one block per segment;
  - card 4 has one line per segment and no TASK;
  - the recode facts have one line per value and mention neither segments nor groups.
- **P3-3.** The validator, with canned replies:
  - one valid reply of each type passes;
  - an unknown type, a missing field and a number not in the facts are each caught;
  - a bad reply is retried once, then flagged (numbers) or turned into `cannot`;
  - an endpoint error is not retried;
  - a point to a locked card becomes `explain`;
  - a draft for a segment that does not exist becomes `explain`, as does a recode outside
    the recode step;
  - a recode map that fails `check_map()` is refused.
- **P3-4.** With `SVYSEGMENT_LLM=test`, `R/llm.R` resolves to OpenRouter with the `openai`
  format, its key variable and the model. Unset, `WISE_LLM` is identical to the work
  settings.
- **P3-5.** A `shiny::testServer()` drive with `chat_ask()` stubbed:
  - **Card 1:** fitting sends nothing. A typed message and a pressed suggestion make one
    call each, and the second carries the first exchange as LAST.
  - **Card 2:** its facts reach the call. A point to card 2 opens it; a point to the locked
    card 4 is shown as `explain`.
  - **Card 3:** a drafted name leaves `state$labels` untouched until Accept, then fills
    segment 1.
  - **Card 4, recode step:**
    - the FACTS contain nothing about segments;
    - a failing proposal (labels differing only in case) is retried with the rule 4
      failure;
    - the passing one fills the boxes, and *Check the recode* and *Apply* add the domain,
      "proposed by the model, approved by the analyst".
  - **Card 4, a domain open:** the facts are its reading prompt without the task.

## Live results

Skipped: `OPENROUTER_API_KEY` is not set, with or without `--no-init-file`. The checks are in
`tests/llm_check.R` and run on their own when the key is set
(`Rscript --no-init-file tests/llm_check.R`). The script switches to `SVYSEGMENT_LLM=test`
and makes at most 15 calls:

- the segment name and the written reading it already made;
- one suggested question per card;
- "which count should I use?";
- a recode proposal for `estratosec` (ordered) and for `etid` (unordered, with small groups);
- an off-topic question;
- an item label carrying an instruction.

It prints each reply's type, whether it passed the first time, the text, and whether each
proposed map passes `check_map()`.

## Where the prompt did not match the code

1. **The configuration read-back** is on 4. Review, not in the Workspace. It was removed
   there.
2. **The reflex file had no place for a list of chat rules.** I added a `## Chat` section
   in the same bullet format; the parser reads it into one more field.
3. **What a reply's numbers are checked against.** The prompt says FACTS or DECISIONS, and
   that is what the chat uses. The other written passages (`llm_write()`) also count the
   system prompt as evidence. The difference shows on "95% interval": unless the open
   card's facts contain 95, a reply that says it is flagged. I kept the prompt's rule.
4. **"Fills the boxes, and the analyst still presses Apply."** On card 4, Apply appears only
   after *Check the recode*, so the analyst presses both. I did not make the chat run the
   check, so that pressing Check stays a step the analyst takes.
5. **The naming call also gets the survey context and the research question**, which the
   analyst typed. Card 3's facts leave them out and give the segment blocks only.
6. **DESIGN §5 names `validate_numbers()`.** The chat uses `unknown_numbers()`, which the
   prompt names, because it needs the numbers themselves to flag a reply rather than an
   error.

## Questions (none BLOCKING)

1. **Folding the chat widens the cards.** Filling the chat never moves the cards: the
   column is a fixed 360 px. Folding it to a rail does move them: they start about 320 px
   further left. I read "must not move" as "must not move as the chat fills". If it also
   means folding, the folded chat would have to float over the page instead.
2. **Card 3 facts without the context and question** (item 5 above). Should they be added?
   They are analyst-typed text, and the chat would see them as data.
3. **"95%" against the facts** (item 3 above). Should the fixed phrase "95 percent" count as
   evidence on every card?
4. **The search timing** (section 0). It is the machine. If the manager wants the timing
   redone after a restart, say so.
