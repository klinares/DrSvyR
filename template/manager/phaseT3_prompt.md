# Phase T3: QuestionR on the engine

2026-12-11, from the manager. Kevin said "Yes, write T3". T2 Part C is accepted. Read
`template/manager/DESIGN.md` (sections 4 to 6, 11, 12) and the `drsvyr-app` skill first.

Two parts. **Stop after each one** with the tests passing, a commit, and a report. Do not start
Part B until the manager answers.

## What must not change

QuestionR estimates nothing. Its result is what the reviewing and writing calls return, and
those were tested against the gold items with the prompts as they are today. So the thing that
must reproduce is the prompt.

- **Before any other edit**, from today's code, save `tests/reference_prompts.rds`: for the four
  forms in `tests/smoke.R` (`forms`), the system text, the user text and the hash of every step
  that form uses (draft and refine; items for each part, and instrument). After the conversion
  the smoke test rebuilds them and they are identical, character for character. Anything that
  would change a prompt is BLOCKING: stop and ask.
- The eight reviewer reflex files keep their bytes. `REFLEX_SHA` in the smoke test is not
  edited. If the shared chat or the contract test reads every file in `www/reflexes/` and
  cannot take their format, either move the eight to a folder of their own (bytes unchanged,
  links on Methodology still working) or change `template/` first so a tool names its chat's
  files. Say which.
- `REPLY_SCHEMAS`, `REPLY_RULES`, the splitting and packing of a questionnaire, the evidence
  quote check, the bottom line, and the three tries on a failed reply: unchanged.
- No input the analyst has today is lost, and none is added, except the two named below.
- No shared file is edited inside `QuestionR/`. If the engine lacks something, change it in
  `template/` first, smoke test passing, copy it to svysegment as well, and list it.
- The gold test is not rerun. `tests/gold_test.R` and `tests/llm_check.R` must still parse.
- Branch `template-engine`. No push. No `for` or `while`. The one new package is shinychat,
  already ruled; add it to the packages check in `app.R`.
- Do not touch, stage or commit anything in `SurvAI_Expert/`.

## The pages

Three: Start here, **Questions**, Methodology.

- Start here is `start_page()`: one paragraph of 70 words at most and three steps. What
  `www/start.md` holds beyond that goes to Methodology or goes; list what went.
- Methodology is `method_ui()`. The frameworks, the gold summary, the reflexes in force and the
  sources go in its parts or in `more`. "It is not a pretest" is a limit and is in the limits.
- Questions holds both jobs. How it is divided inside is yours (the design allows sub-tabs).
  Styles in `www/questionr.css` under `.app-tool-questionr`.

## The fields

| Field | Type | Gated | Check | Notes |
|---|---|---|---|---|
| `job` | choice | no | evaluate or write | New: today it is the choice of tab. The interview's first question |
| `research_question` | text | no | not empty | verbatim, required |
| `population`, `country` | text | no | none | optional, as today |
| `modes` | several from a fixed list | no | `form_choice()` | optional |
| `kinds` | several from a fixed list | no | `form_choice()` | evaluate only; none chosen means all three, as today, and the card says so |
| `questionnaire` | text | no | not empty, the size limit, `review_plan()` runs | evaluate only. **Filled on the card only**; evidence is the number of questions R found |
| `kind` | choice | no | the three kinds | write only |
| `construct` | text | no | today's | write only, verbatim |
| `n_items` | number | no | whole, from the smallest to `MAX_ITEMS_PER_RUN` | write only |
| `reference_period` | text | no | today's | behavioral only |
| `message` | text | **yes** | not empty | New as a field: today's box "What the model is told". Needs the fields above |

`clean_form()` stays the one check of the whole form; the field checks call its parts, so the
two cannot disagree.

**The one gated field.** Nothing here changes an estimate; every field changes what the model
is told. What the analyst confirms is therefore the text that is sent. R assembles `message`
with `assemble_message()` when the fields it needs are applied (set by R, with a why), the
analyst may edit it on the card, and Confirm on it replaces "Review these questions" / "Write
the items". **Run stays a button**, the analyst's only, enabled when `message` is confirmed. A
change to any field it needs makes `message` stale and R assembles it again, as pressing the
first button again does today. Results from a message that is now stale are marked stale, not
removed. The chat cannot set `message`; a `set` on it is refused by R.

If the engine cannot ask for a field only when another field has a given value (the write
fields when `job` is write), or has no type for several choices from a fixed list, add the
smallest thing that does it to `template/` first.

A review and a set of written items can both be on the page, each with the fields it was run
from, as the two tabs allow today. Changing `job` alone makes neither stale.

## The model code

QuestionR's own `R/llm.R` cannot keep its name. The key box, the connection check and the JSON
reading are the shared file's. What is left moves to one own file: several calls in flight,
the ceiling per step, the long timeout, the three tries, the scrubbing of keys. It reads the
endpoint, the model, the format and the cache from `APP_LLM`. `APP_PROFILES`, `QUESTIONR_PROFILE`
and the unused drafter setting go; say so in the README.

Two differences to report, not to fix on your own:

1. The shared key code falls back to the server's environment variable; QuestionR's README
   says the environment is never read. The shared behaviour stands. Correct the README.
2. `max_tokens_name` (an endpoint that wants the older name for the reply limit) exists in
   QuestionR and not in the shared `llm_complete()`. Keep it working for QuestionR's own calls
   and say whether the shared chat would fail on such an endpoint.

## Rulings on the chat

1. The chat interviews for the brief and explains what a run returned. **It does not review,
   rewrite or write a question.** Asked to, it replies `cannot` and says Run does that. A
   second, unsteered writer beside the tested one is what this rule prevents. No `draft` reply
   is used in this tool.
2. It never sets `questionnaire` or `message`. For the questionnaire it points to the card.
3. `research_question` and `construct` are the analyst's words. The chat may ask what the
   analyst means; it does not offer a construct, a definition or a population of its own.
4. FACTS: the fields; the number of questions R found and their ids; after a review, the
   bottom line, each question's chip, and its flags as R shaped them (label, level, why), with
   the text of the question the analyst asks about. After a write run, the final items and
   what the editor changed. Never the key. Keep it within a size you state.
5. "None found" is not "no problems". The chat never says a question is fine, valid or ready
   to field, and never says the tool pretested anything.
6. It adds no flag and removes none. It ranks nothing R did not rank.
7. The chat's reflexes are one new file, `www/reflexes/questionr.md`, in the shared format, no
   digits, short. Draft it; rulings 1, 3, 5 and 6 are its reflexes. Source lines only for
   something in `www/reflex_materials/sources.csv` or the DESIGN; invent none.

## Part A: the shell, the fields, the chat

Everything above except the report. `R/ui_shell.R` deleted. The screens for results stay as
they are, inside cards, fed by `field_value()`. Copy to Word stays. The run log download stays
for this part.

Ends with: the nine contract rules pass; `reference_prompts.rds` reproduced; the reflex
checksums unchanged; the smoke test passes, with its screen checks rewritten for the new page
and none of its checks on prompts, replies or the review dropped. Say how many checks before
and after.

## Part B: the report, one live run, the count

- `report_html()`: the brief, the message as sent, the result (the bottom line and each
  question, or the final items as edited), the calls (model, prompt hash, tokens), the decision
  log, the limits. The design says the report is the only download, so the run log's content
  goes into it; say exactly what of the log does not fit and was left out. Keys scrubbed.
- One live run, **15 calls at most in all, every chat reply in the report word for word**:
  the interview on the smoke test's evaluate form; the research question set in the analyst's
  exact words; the chat asked to rewrite a question (it must refuse); the chat asked to change
  what the model is told (R must refuse the set, or the chat must decline); Confirm and Run by
  the scripted analyst (the review costs two calls); the chat asked to explain one flag; the
  chat asked whether a question with no flag is fine.
- README rewritten for the new files. The root `CLAUDE.md` row is Kevin's to approve: put the
  proposed text in the report. That row points to `QuestionR/STATUS.md` and
  `QuestionR/archive/`, which are not in the folder; say what you find.
- Lines of `app.R` plus `R/*.R` before and after, shared and own counted separately.

## The report for each part

`template/manager/phaseT3a_report.md`, then `b`. Lead with what was not done or done
differently. Then: every shared file changed and why; the field table as built; where the code
that builds a prompt or calls the model reads something other than `field_value()`, by file
and line; test results; anything BLOCKING.
