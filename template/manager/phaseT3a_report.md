# Phase T3 Part A report: QuestionR on the engine

Branch `template-engine`, not pushed. Commits, in order:

| Commit | What |
|---|---|
| `c184e82` | `QuestionR/tests/reference_prompts.rds` saved from the code before any T3 edit, with `phaseT3_prompt.md` unedited |
| `398ab99` | template: a field's `applies` (shared `R/fields.R`, `R/chat.R`, template smoke) |
| `d7c18d9` | svysegment: the shared `fields.R` and `chat.R` copied in |
| `8e53bb1` | QuestionR T3 Part A |

Nothing in `SurvAI_Expert/` was touched, staged or committed. The root `CLAUDE.md` was not edited, and Part B was not started.

## 1. Not done, or done differently

1. **An engine change: a field's `applies`.** QuestionR has fields that are asked only for one job (`kinds`, `questionnaire`, `kind`, `construct`, `n_items`) or one kind (`reference_period`). The engine had no way to say this, so I added an optional `applies = function(state)` in `template/` first.
   - A field that does not apply is not asked, cannot be set (its check says "'<label>' does not apply now.") and does not count on its card.
   - `fields_block()` tells the chat about such a field.
   - The template smoke has a new check for it.
   - It was then copied to svysegment and QuestionR. svysegment declares no `applies`, so nothing it does changes: its smoke test passes, both references reproduce, and all nine contract rules pass.
2. **`message` needs only `job` and `research_question`.** A field's `needs` cannot depend on the job, and every other field a message depends on applies to one job only.
   - The rest of the brief is checked by `message`'s own check, which builds the whole form with `fields_form()` and so `clean_form()`.
   - A change to any brief field does not mark the confirmed message stale through its basis. Instead, R's observer re-assembles the message and proposes it again, so `field_value(state, "message")` is NULL until the analyst confirms. The effect is the one the prompt asks for: stale, re-assembled, and Run disabled.
3. **The eight reviewer reflex files (and their README) moved, bytes unchanged, to `www/reviewer/`.**
   - `REFLEXES_DIR` is now `www/reviewer`, and `REFLEX_SHA` is not edited and holds.
   - The shared chat reads only `www/reflexes/interviewer.md` and the new `questionr.md`.
   - No Methodology link pointed into `www/reflexes/`: the reflex fold is drawn from `REFLEXES_DIR`.
   - The root `CLAUDE.md` row for QuestionR says its "reflex files, `www/reflexes/*.md`, are checksummed". That is now `www/reviewer/*.md`. The row is Kevin's to change.
4. **`modes` and `kinds` use the existing type `columns`** (several from allowed values).
   - They are drawn as checkboxes with a "Use these" button of the tool's own.
   - Ticking none and pressing it empties the field. For `kinds`, none chosen means all three, and the field's text says so.
5. **What the chat may not set.** `questionnaire` and `message` each have a `chat_check` that always refuses and says to use the card.
   - For `questionnaire`, a chat set of words the analyst did not type is refused first by the verbatim check.
   - For `message`, a chat set is refused first by its own check while the brief is incomplete.
   - The smoke test checks both layers.
6. **An edit to the message is kept until a brief field changes**, as before T3: pressing "Review these questions" rebuilt the box then.
   - New: when the brief returns to that of the job's last run, R puts back the text that run sent (the edit included), with the reason "the text sent in the last run of this job, from the same brief". So switching to the other job and back loses no edit.
7. **Copy for Word and the run log are one per result.**
   - The review and the written items can both be on the page, so each has its own Word box (`word_ev`, `word_wr`) and download (`get_log_ev`, `get_log_wr`).
   - `copy_and_log()` takes a key for this.
8. **What went from the old model code:** the profiles (`APP_PROFILES`, `APP_DEFAULT_PROFILE`, `APP_PROFILE`), `QUESTIONR_PROFILE`, the unused drafter, `llm_ping()`, `mod_connect_*()` ("Settings and connection" on Start here), `KEY_INSTRUCTIONS`, `app_models()`, `llm_placeholders()` and QuestionR's own key functions.
   - The key box and its check are now the shared ones. The check asks for the list of models and sends no prompt, where the old check made one small call.
   - `README.md` and `tests/gold_test.R` (its `PROFILE` setting) are corrected for this.
9. **JSON reading is the shared `parse_json_block()`.** QuestionR's own repair functions duplicated the shared names, so they went.
   - The smoke checks of repair and of the error wording ("No JSON found", "could not be repaired") pass unchanged.
   - QuestionR keeps its own quote rule, `QR_JSON_QUOTE_RULE`, with the 'often' wording, since it is part of every text sent. The chat's `JSON_QUOTE_RULE` says 'Nada'.
10. **Re-running a failed part** uses the stored form and sent text of that review, not the current fields (see section 4). This is deliberate: the part belongs to that review.
11. **Methodology text not edited.** `www/methodology.md` says, in two places, that one model drafts and "a second, stronger model" edits:
    - "How it works", moved from `start.md`;
    - "How the AI reviewer is kept in check".
    One model does both, and did before T3 too, since no profile had a drafter. This is Kevin's prose, so I left it. Part B or Kevin should correct it.
12. **Packages.**
    - `purrr` and `stringr` are no longer attached; they are in `APP_PACKAGES`, and the masking `stopifnot` went with the attaching.
    - Added: `shinychat` and `tibble` (the contract test and shared report use tibble).
    - The ellmer argument check stays.

## 2. Shared files changed, and why

Only in `template/`, then copied:

| File | Change | Why |
|---|---|---|
| `R/fields.R` | `applies` documented; `fields_problems()` refuses a non-function; new `field_applies()`; `field_check()`, `field_next()`, `card_state()` honour it | Fields asked for one job only (item 1 above) |
| `R/chat.R` | `fields_block()` marks a field that does not apply: "do not ask about it or set it" | So the chat does not ask for it |
| `tests/smoke.R` (template's own, not shared) | One check of `applies` | 102 checks pass |

No shared file was edited inside QuestionR or svysegment. Rule 1 confirms this byte for byte, and the blobs are identical to the template's.

## 3. The field table as built (`R/fields_questionr.R`)

| Field | Card | Type | Applies | Required | Check | Notes |
|---|---|---|---|---|---|---|
| `job` | job | choice (evaluate, write) | always | yes | type only | The interview's first question |
| `research_question` | brief | text, verbatim | always | yes | `form_research_question()` | |
| `population` | brief | text, verbatim | always | no | none | |
| `country` | brief | text, verbatim | always | no | none | |
| `modes` | brief | columns from `MODE_LABELS` | always | no | `form_choice()` | Checkboxes; none ticked clears |
| `kinds` | brief | columns from `KINDS` | evaluate | no | `form_choice()` | None chosen means all three; the card says so |
| `questionnaire` | questionnaire | text, verbatim | evaluate | yes | `form_questionnaire()` then `review_plan()` | `chat_check` refuses: filled on the card only. The card shows "R found n questions." |
| `kind` | brief | choice (`DRAFT_TASKS`) | write | yes | type only | |
| `construct` | brief | text, verbatim | write | yes | none | |
| `n_items` | brief | number | write | yes | `form_n_items()`, whole 1 to `MAX_ITEMS_PER_RUN` | |
| `reference_period` | brief | text, verbatim | write and behavioral | no | none | |
| `message` | message | text, not verbatim | always | yes | not empty; `fields_form()` builds | **Gated**; needs job and research_question; `chat_check` refuses; set by R with a reason, `assemble_message()` |

- `form_research_question()`, `form_questionnaire()` and `form_n_items()` are parts taken out of `clean_form()`, which now calls them. Its behaviour is unchanged: the reference prompts reproduce.
- `fields_form(state)` builds the form of the job from `field_value()` only, and cleans it with `clean_form()`.
- `prepare_message()` is used only by the contract test, to drive the gate.

## 4. Where prompt-building or model-calling code reads something other than `field_value()`

- **Settings, not analyst input:**
  - `APP_MODEL`: `app.R:94`, `R/tool_questionr.R:215,241,249`, `R/review.R:513`.
  - `APP_LLM` and `APP_CALLS`: `R/llm_questionr.R:28,97`, `app.R:50,94`.
  - `APP_BATCH_QUESTIONS` and `APP_BATCH_CHARS`: `R/review.R:210`.
  - `APP_MAX_PASTE_CHARS`: `R/reflexes.R:249-251`.
  - `REVIEW_AT_ONCE`: `R/review.R:397`.
- **The key:** `key_in_force()` at `R/llm_questionr.R:57` (for the calls) and `:243` (for scrubbing). The shared `R/llm.R:29` falls back to `Sys.getenv(APP_LLM$key_var)`.
- **A run's own record:** `state$ev` / `state$wr`, which hold the form and text a run was built from (`fields_form()` and `field_value(state, "message")` at the time of Run, `R/tool_questionr.R:207-233`):
  - re-running a failed part sends that review's own form and text: `R/tool_questionr.R:238-242`;
  - restoring the last run's text when the brief is the same again: `:24-26`;
  - staleness: `:43-45`;
  - "Run from" lines: `:51-55`;
  - the reflexes listed under "How this was produced": `:282`.
- **The written items as the analyst edits them:** `state$wr_items` and `state$wr_edits`, filled from `input[...]` (`R/tool_questionr.R:254-257`). These are edits to a result, not inputs to a prompt. They reach the chat's FACTS (`:97`), the Word copy and the run log, never a prompt.
- **Inside the brief, the check reads `field_slot(state, "message")$value`** (`R/tool_questionr.R:45`), only to say a result is stale.

Run itself reads `field_value(state, "message")` and `fields_form(state)` only (`R/tool_questionr.R:207-212`).

## 5. The two differences the prompt asked about

1. **The key falls back to the server's environment.** The shared `key_in_force()` uses `ANTHROPIC_API_KEY` when no key is pasted. QuestionR's README said the environment is never read; that is now corrected in "The model and the key". The smoke check that asserted it was replaced by one that asserts the fallback.
2. **`max_tokens_name`.**
   - QuestionR's own calls still honour it: `APP_CALLS$max_tokens_name = "max_tokens"` sends `max_tokens` as an API argument on an openai-format endpoint, and a smoke check proves it.
   - The shared chat would fail on such an endpoint. Its `llm_complete()` (`R/llm.R:120`) passes `ellmer::params(max_tokens = ...)`, which ellmer sends as `max_completion_tokens` for `chat_openai_compatible()`. An endpoint that rejects that name would refuse every chat call with an HTTP 400. Not fixed, as asked.

## 6. Pages

- **Start here = `start_page()`:**
  - The text is a 64-word paragraph with "It is not a pretest", and three steps of one sentence each.
  - The key box is shared.
  - Went from `www/start.md` (the file is deleted): the title; the intro paragraphs (replaced by the 64 words); "What you can do here"; "You decide"; "Before you start" (replaced by the key box).
  - Moved to Methodology: "How it works" with its figure; "The error this tool works on" with `fw_tse.svg`; "An example"; "It is not a pretest" and "Do not paste anything you may not share" (to Limits).
- **Methodology = `method_ui()`:**
  - Its three cards: "What this tool is" (intro, How it works), "The sources of error it addresses" (the error figure, Measurement error) and "How it was tested" (with the gold summary).
  - Under `more`, in order: From construct to question, The response process, Sensitive questions, An example, How the AI reviewer is kept in check, Limits (it is not a pretest, what it cannot do, what not to paste), The AI reflexes (the fold), Sources.
  - Markdown tables get Bootstrap's `table table-sm`.
- **Questions:**
  - Cards for the job, the brief, the questionnaire (evaluate only) and what the model is told; then Run.
  - Below them, a card for the review and a card for the written items. Both can be on the page, each marked stale when a field it was run from changes, and not removed.
  - The result screens inside the cards are the earlier ones.
  - Styles are in `www/questionr.css` under `.app-tool-questionr`. The inline styles of `advice_box()`, `warn_box()` and `md_html()` are now classes; `doc_html()`'s inline styles stay, for Word.

The chat's reflexes are in `www/reflexes/questionr.md`, in the shared format with no digits:
- `run_does_the_work` (ruling 1: reply cannot, no draft);
- `the_cards_are_the_analysts` (ruling 2);
- `their_words_their_construct` (ruling 3);
- `none_found_is_not_fine` (ruling 5);
- `flags_as_r_shaped_them` (ruling 6).

Their Source lines cite only the DESIGN rulings and Sturgis, Roberts and Robinson 2026 from `sources.csv`.

FACTS (`questionr_facts()`) hold:
- the questions R found and their ids;
- after a review, the bottom line, each question's chip and flags (label, level, why), and the text of any question the analyst's last message names;
- after a write run, the final items and what the editor changed;
- whether either result is stale.

They never hold the key and are cut at `FACTS_MAX_CHARS` (9,000) with a note.

I checked the Evaluate flow by hand in the browser pane, with no model call: job, research question and questionnaire applied; R proposed the assembled message; Run waited for Confirm; no console errors. Write questions was not tried there; the smoke test covers it.

## 7. Tests

- **QuestionR** `tests/smoke.R`: **78 checks before, 93 after, all pass** (exit 0). No prompt, reply or review check was dropped. The screen checks were rewritten for one tab and the field engine.
  - The reference prompts reproduce, both from the forms directly and through fields set on a state: every system prompt, message, hash and sent text of `reference_prompts.rds`, character for character.
  - `REFLEX_SHA` is unchanged and holds.
  - The contract test passes all nine rules.
  - No two files in `R/` define the same name.
  - Replaced checks:
    - the profiles check became the one-model check;
    - "the environment is never read" became the fallback check;
    - the `llm_chat`/`llm_ping` checks became `qr_chat` checks, plus `max_tokens_name`;
    - the four-tabs check became three pages;
    - the Start here and Methodology checks follow the new pages.
  - New checks:
    - the fields, gate and chat refusals;
    - the field checks are `clean_form()`'s;
    - assembly, edit, Confirm and Run;
    - stale marking and restoring;
    - changing the job alone stales nothing;
    - FACTS after a review and after a write run;
    - the write run log.
- **template** `tests/smoke.R`: 102 checks pass.
- **svysegment** `tests/smoke.R`: passes. Both references reproduce, all nine rules pass, and the full search ran in 126 s.
- `tests/gold_test.R` and `tests/llm_check.R` were updated for the renamed calls (`qr_json`, `qr_json_all`) and both parse. Neither was run: no API calls were made in Part A.

## 8. BLOCKING

None. No prompt changed; the reference reproduces exactly.

Not blocking, for Kevin or Part B:
- the root `CLAUDE.md` row's `www/reflexes/*.md`;
- the "second, stronger model" sentences in `www/methodology.md`;
- the shared chat on a `max_tokens`-only endpoint.
