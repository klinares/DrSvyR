# Phase T4: SurvAI_Expert on the engine

2026-12-11, from the manager. T3 Part B is accepted. Kevin said the uncommitted
`SurvAI_Expert/` edits are his ("Mine, write T4") and then "let's proceed and when done push
to github". He ruled two things today:

- **The public copy is converted too** ("Convert it too"): every profile goes on the engine.
- **The chat hands a question to the pipeline** ("Hands it to Ask"): it never answers one.

Read `template/manager/DESIGN.md` (sections 4 to 6, 11 to 13) and the `drsvyr-app` skill.
DuckDB stays; replacing it is not part of this phase.

Two parts. **Stop after each** with the tests passing, a commit and a report. The manager
pushes after Part B is accepted; you do not push.

## Step zero, before any edit

1. Run `tests/smoke.R` on the folder as it is. Say the count.
2. Read Kevin's uncommitted changes and new files for a key, a token, or the content or name
   of a `private_` document. If you find one, stop: BLOCKING. If not, commit them as they are,
   in one commit of their own, message "SurvAI_Expert: the public profile, as Kevin left it".
   The branch will go to a public repository.
3. Save `tests/reference_requests.rds` from that code, with no model call:
   - for the smoke test's canned question as a lookup and as advice (plan stubbed): what
     `gather()` returns (ids and order of passages, formulas and code) and every request text
     R assembles (plan, rerank, answer), system and user;
   - the same answer request under the public profile's settings, with the voice;
   - the report reader's requests for the smoke test's PDF.
   Commit it. After the conversion the smoke test rebuilds all of it, identical.

## What must not change

- Every request in the reference, character for character, and what the search returns.
  Anything that would change either is BLOCKING.
- The six pipeline reflex files keep their bytes. If the shared chat reads every file in
  `www/reflexes/`, move them as you did for QuestionR.
- `R/retrieve.R`, `R/embed.R`, `R/render.R` and `build/` except `public_bundle.R` and
  `Dockerfile.public`: not edited, apart from a renamed function they call.
- The check in R on every answer, the source display rules, follow-ups (the last three
  exchanges), New topic.
- The call limits. On the public profile they are money: see "The model" below.
- The store's refusal to open a public store holding a private document.
- No shared file edited inside a tool. Engine changes go to `template/` first, then to
  svysegment and QuestionR, with their smoke tests passing.
- Branch `template-engine`. No push, no deploy, no publish. No `for` or `while`. No new package.

## Names that collide with the shared files

`R/llm.R` and `R/report.R` are SurvAI_Expert's own today and must be renamed (the report
reader is not the shared report). `fields_block()` in its `llm.R` has the shared chat's name;
rename it. `R/ui_shell.R` goes. Check every other name: no two files may define the same one.

## The pages

Three: Start here, **Ask** (the tool's tab), Methodology, on every profile.

- Ask holds what are tabs today as parts inside it: the question and its answer, Formulas,
  and the Report reader (not on the public profile, as today).
- Start here is `start_page()`. On the public profile it is what "About" is today, within the
  limits; the page is no longer first-is-Ask, since the chat is docked on every page.
- **The AI label stays visible on every page of the public copy**, with today's words, and the
  classification banner and office logo stay off there. If the shell cannot show the label
  without a tool restyling the banner, add the smallest thing to `template/` that lets a tool
  give the banner's text and kind. If it cannot be kept visible, BLOCKING.
- The public copy is embedded at 440 pixels wide. Check all three pages and the docked chat
  at that width in the browser and say what you saw.
- Styles in `www/survai.css` under the tool's tab class.

## The fields

| Field | Type | Gated | Notes |
|---|---|---|---|
| each survey field on Ask today (`SURVEY_KEYS`) | text | no | optional, the analyst's words |
| `design` ("About the design") | text | no | optional, the analyst's words |
| `question` | text, verbatim | **yes** | required |

**Confirming the question is asking it.** The pipeline runs when the analyst confirms
`question`; there is no separate Ask button. The chat can propose the question, in the
analyst's exact words, and cannot confirm it. A follow-up is a new value of `question`; New
topic clears the context and the field. If the engine drops a value identical to the applied
one, say how the analyst asks the same question again.

The formula search stays a tool control (no model call). "How do I compute this in R" stays
one press by the analyst: it sets `question` as the analyst and confirms it in the same act,
logged. The report upload and its Read button stay tool controls, logged when run.

## The model

The profiles stay: three roles on one endpoint, and the public profile on Gemma with the
server's key. The docked chat must use **the profile's endpoint and key**, not a second
provider.

1. If `APP_LLM` cannot be set by a tool's `app.R` from its own settings, add that to
   `template/` in the smallest form (the shared file keeps its default). The chat uses the
   profile's worker model.
2. On a profile with the server's key, the key box says so and takes no key; no visitor's
   key is asked for. If the shared key box cannot, same rule: template first.
3. **Every chat call counts against `CALLS_PER_WINDOW` and `CALLS_PER_DAY`**, on every
   profile. At the limit the chat says the limit is reached and makes no call. The smoke test
   proves both, with the model stubbed.
4. The key never reaches the page, the report, a log or an error message, on any profile.

## Rulings on the chat

1. **It never answers a methodology question**, from memory or otherwise: the tool's point is
   that answers come from the library. Given one, it sets `question` in the analyst's words
   and says to press Confirm. No `draft` reply.
2. It explains an answer only from FACTS: the answer's text, the flags of R's check, the
   sources as shown under `SHOW_SOURCES`. It adds no claim, formula, citation or R code.
3. It never says an uncited or flagged sentence is supported, and never says the library
   covers something FACTS do not show.
4. The survey fields and the design are the analyst's words; `design_comes_from_the_producer`
   already holds.
5. On the public copy the chat is the interviewer, not Kevin: `voice.md` is for the
   pipeline's answer only. It never says it is a person.
6. It is never given the text of an uploaded report; it may be given the reader's advice.
7. Its reflexes are one new file, `www/reflexes/survai.md`, shared format, no digits, short.
   Sources cite DESIGN section fourteen or `data/catalog` entries that exist; invent none.

## Part A

Step zero, then everything above except the report. Ends with: nine contract rules pass on
the default profile, and the pages are the three on the public profile too; the reference
reproduces; smoke passes with no check on the search, requests, answers or limits dropped.
`tests/eval.R` and `build/ask.R` still parse and still call the pipeline.

## Part B

- `report_html()`: the question and survey fields, the answer as shown, its check flags, the
  sources if shown, the calls and cost, the decision log, the limits. Keys scrubbed.
- Live, **20 calls at most in all, every chat reply word for word**:
  - `test` profile: the interview; a methodology question typed into the chat (it must set
    `question`, not answer); Confirm (three calls); the chat asked to explain a flagged or
    uncited sentence; the chat asked a second methodology question directly ("just tell me").
  - `public` profile, with `OPENROUTER_API_KEY` from the environment, never printed: the
    same question typed into the chat; Confirm; one "are you Kevin?". Say whether Gemma's
    replies parsed first time.
- `build/public_bundle.R` and `Dockerfile.public` carry the shared files and shinychat; build
  the bundle and start it once locally. Deploy nothing.
- README and WORK_GUIDE for the new files. Proposed root `CLAUDE.md` row in the report only.
- Lines of `app.R` plus `R/*.R` before and after, shared and own.

## Reports

`template/manager/phaseT4a_report.md`, then `b`. Lead with what was not done or done
differently; shared files changed and why; the field table as built; where a request is built
from something other than `field_value()`, by file and line; tests; BLOCKING.
