# Phase T4 Part A: SurvAI_Expert on the engine (report)

Branch `template-engine`. Not pushed, not deployed, nothing published. Commits, in order:

| Commit | What |
|---|---|
| `f9d7983` | Step zero: Kevin's uncommitted SurvAI_Expert edits (the public profile), as he left them. Smoke 69 checks passed first; no key and no private_ content in them |
| `5f1d53b` (was `5a20645`) | `tests/reference.R` and `tests/reference_requests.rds`, saved before any other edit; replaced in place, see section 0 |
| `79c8713` (was `9bcdd35`) | template: the AI banner kind and no logo, the key box for a server's key, contract rule 6 for a verbatim gated field |
| `4bcefd4` (was `d9ce699`) | svysegment, QuestionR: those shared files copied |
| (in `4bcefd4`, by mistake) | The SurvAI renames that `git mv` had staged went into the svysegment/QuestionR commit: `R/llm.R`→`R/pipeline.R`, `R/report.R`→`R/report_reader.R`, `R/ui_shell.R` removed, the six reflex files to `www/pipeline/`. Pure renames, no content change, but SurvAI_Expert does not load at that commit. Not pushed; I did not rewrite history to split it |
| next | template: the sticky AI label, copied to svysegment, QuestionR, SurvAI_Expert |
| last | SurvAI_Expert on the engine; DESIGN section 14 and `phaseT4_prompt.md` unedited; this report |

## 0. The reference held private ids (fixed, history replaced)

The manager found that the first `tests/reference_requests.rds` (in `5a20645`, never pushed) held private ids. Its texts were hashes, but `passage_id`, `ref` and `code_id` were in clear. In the lookup, lookup_followup and advice cases these named the textbook's document and seven of its passages.

- **Checked against the store.** The private set is every document of the full store not in the public store (7, the same as `store_private_docs()`). The check looked for each private document id, its source name, its title and every passage id, anywhere in any string of the file. It also looked for two windows of 60 characters from every private passage's text. The old file had 9 id hits and 0 text hits. The new file has 0 and 0, and so does the blob in the commit (`git cat-file`).
- **The new form.** In the three cases searched on the full store, each table the search returns (sources, formulas, code) is kept as its row count plus one `rlang::hash` per column vector, in order. `ref_seal()` is in `tests/reference.R`. Requests, rerank calls, the answer request, the public cases and the reports are unchanged.
- **Still the pre-T4 output.** The new file was made by sealing the saved pre-T4 file, not by rebuilding from the converted code. The converted code rebuilds it identically.
- **The history.** `5a20645`, `9bcdd35` and `d9ce699` were rebuilt with `git commit-tree`, with the same trees except those two files and the same authors, dates and messages. `5a20645`'s message gained one sentence on the sealing. The branch ref was then moved with `git update-ref`, with no rebase and nothing on the remote.
  - `git log --all --find-object=<old blob>` finds nothing, and no branch or tag contains the old commits.
  - The old objects stay only in the local object store and reflog until `git gc`. A push sends only reachable objects.

## 1. Not done, or done differently

1. **Six data-column fields were added** (`weight`, `strata`, `cluster`, `fpc`, `replicates`, `outcomes`). The prompt's table lists only `SURVEY_KEYS` and `design`. These columns were already in the old "My data" box and reach the request (`my_data`) and the R code. Dropping them would have changed the advice and lookup requests. They are text, not gated, optional, with `unknown = "not known"`, in a "Your data" card under the same accordion.
2. **`build/inbox.R` was edited** although `build/` is otherwise closed. It `sys.source`d `R/llm.R` and read `REFLEX_DIR`. Both were renamed, so it now names `R/pipeline.R` and `PIPELINE_DIR = "www/pipeline"`; nothing else changed. Three comments still say `www/reflexes` because their files are closed: `build/skills.R` lines 2 and 4, `R/render.R` line 54.
3. **The six pipeline reflex files moved to `www/pipeline/`**, bytes unchanged (`git mv`). The shared chat reads every `.md` in `www/reflexes/`, and they must not reach it. `read_reflex()` in `R/pipeline.R` reads `PIPELINE_DIR`.
4. **Renames** (prompt point 6):
   - `R/llm.R` became `R/pipeline.R`, and `R/report.R` became `R/report_reader.R`.
   - `fields_block()` became `survey_block()`.
   - The own `mod_key_ui`/`mod_key_server` were removed in favour of the shared ones.
   - `DATA_FIELDS` and `SURVEY_KEYS` moved unchanged from `pipeline.R` to `fields_survai.R`, which is sourced first and builds the fields from them.
   - `new_state()` lives in `R/tool_survai.R`, so the tests build the state the app builds.
5. **`KEY_INSTRUCTIONS` is gone.** That was the old key page's "Where to get one" advice. The shared key box has no slot for a tool's text. If Kevin wants it back, it needs a template argument.
6. **The key comes through `key_in_force()` on every profile**: a pasted key first, else the profile's environment variable. Before, only `profile_key()` (console and tests) read the environment. On the work profile, a key set in the environment of the R process now also works in the app. No key ever reaches the page; the smoke test checks the public page for it.
7. **A `draft` reply is refused in the `ask` wrapper** (`chat_ask_for`, `R/tool_survai.R`), not only by the reflexes. The chat shows "No usable reply: …" with `DRAFT_REFUSED` ("the answer comes from the library…"). In the same way, a chat call at the limit reads "No usable reply: <the limit note>". This is the shared chat's "cannot" path; it makes no call.
8. **Asking the same question again.** An identical value is `ALREADY_APPLIED` and does nothing. To ask it again, change the words or press New topic, which clears the field. The confirmed card says "To ask a follow-up, open Show and change it".
   - Seen in the browser: when Confirm is refused before any call (no key, or at the limit), the question still shows Confirmed. The toast says why. To try again, change it or press New topic. This is unchanged from the old Ask button's toast, but now the field is applied. If that should reset the field, it needs a ruling.
9. **"Show me how in R" is an `actionButton`.** It was an `input_task_button`; the run now happens on Confirm. It sets `question` as the analyst, confirms it in one act (both log entries `by = "analyst"`), and pins the formula first. As before, it runs with no follow-up context and no forced mode.
10. **The optional cards are always "open"**: they hold no gated field.
11. **The AI label is sticky.** At 440px the docked chat sits below the page. A visitor chatting had scrolled the label out of view, which would break "visible on every page". `template/www/drsvyr.css` now makes `.app-banner.ai` sticky. Only on a phone, a page that carries it lets the body grow, or the label sticks only within the first screen. This affects only the `ai` banner kind; the classification banner is unchanged.
12. **Methodology, public:** the Limits section still says "The Report reader reads the report you upload", and the public copy has no Report reader. It was already so on Kevin's public page, and the text is his `www/` markdown, so I left it. One more `PUBLIC_METHOD_EDITS` entry would fix it, if Kevin wants that.
13. **Methodology cards:** the shared `method_ui` has four slots.
    - "What this tool is" holds the start page's "How it was built", then the method's introduction, "What is in the library" and "How an answer is produced".
    - "The sources of error" holds the start page's TSE introduction (with the figure), then "The sources of error".
    - "How it was tested".
    - The fourth slot, without a header, holds the rest.
    - Both figures load (2000px wide, shown at the card's width).

## 2. Shared files changed, and why

All four were changed in `template/` first, with the template smoke test passing, then copied byte for byte into svysegment, QuestionR and SurvAI_Expert (contract rule 1).

| File | Change | Why |
|---|---|---|
| `R/shell.R` | `app_shell(banner_kind = NULL)`: class `app-banner <kind>`, `role="note"`; an empty logo file name draws no logo | The public copy's AI label is the banner, in today's words, with no classification banner or logo |
| `R/llm.R` | `mod_key_ui/server(server_key = FALSE)`: a box that says the server's key is used and takes none; save ignored | Public copy: the server's key, never asked of a visitor |
| `www/drsvyr.css` | `.app-banner.ai` (Kevin's colours and the yellow AI chip); sticky, and the phone rule in 1.11 | The label, visible on every page |
| `tests/contract.R` | Rule 6: a verbatim gated field is proposed by the analyst in the test | The chat cannot propose a verbatim value the analyst never typed; the old test called it a failure of the gate |

`APP_LLM` needed no template change: `app.R` assigns it to `globalenv()` from the profile (`profile_chat_llm()`, `R/tool_survai.R`), as it does `APP_CLASSIFICATION`.

## 3. The fields as built (`R/fields_survai.R`)

| id | card | type | gated | required | verbatim | check | unknown |
|---|---|---|---|---|---|---|---|
| `question` | question | text | yes | yes | yes (default for gated text) | under 6000 characters | none |
| `population`, `selection`, `collection`, `counts`, `estimates`, `limits` | survey | text | no | no | no | under 1000 characters | "not known" |
| `design` | survey | text | no | no | no | under 1000 characters | "not known" |
| `weight`, `strata`, `cluster`, `fpc`, `replicates`, `outcomes` | data | text | no | no | no | under 1000 characters | "not known" |

Confirming `question` runs the pipeline (`mod_ask_server`, `R/tool_survai.R`, an observer on the decision log). There is no Ask button. A follow-up is a new value. New topic clears the context, the answer and the field, and is logged.

## 4. Where a request is built from something other than `field_value()`

| File:line | What | Why it is not a field |
|---|---|---|
| `R/tool_survai.R:128` | `input$answer_mode`: Let the tool decide / Quick answer / Advise me | A tool control, as before: how to answer, not a fact of the survey |
| `R/tool_survai.R:122–123`, `R/ui.R:360,363` | `state$pending_pin`: the formula "Show me how in R" pins first, taken once and cleared | Set by the tool control in the same act that confirms the question |
| `R/tool_survai.R` (`context()`) | Follow-up context: the last three exchanges, from earlier results | Made by the pipeline from its own answers, not entered |
| `R/ui.R:327,336` | Formula search box and the picked formula | A tool control; no model call |
| `R/ui.R:389–414` | The uploaded report for the Report reader | A tool control; each read logged with `tool_log()` |

The survey and data reach the request only through `fields_my_data()` (`R/fields_survai.R:81`, `field_value`, applied values only).

## 5. Tests

| Test | Result |
|---|---|
| SurvAI_Expert `tests/smoke.R` | exit 0, 97 checks, "All checks passed." |
| reference (inside smoke) | `identical(build_reference(con), readRDS(REFERENCE_RDS))` is TRUE. Covers every request (plan, rerank, answer, report reader; lookup, follow-up, advice, public with the voice) and what the search returns |
| contract, default profile | all nine rules |
| contract, `SURVAI_PROFILE=public` | all nine rules, same three pages |
| template `tests/smoke.R` | exit 0, 104 checks (with the sticky label) |
| QuestionR `tests/smoke.R` | exit 0, 94 checks, contract nine rules |
| svysegment `tests/smoke.R` | exit 0, contract nine rules (T2a-6), full search 139.8 s |
| `tests/eval.R`, `build/ask.R`, `build/inbox.R`, `build/skills.R` | all parse. `eval.R` still calls `plan_question`, `gather` and `ask`. `build/ask.R search` ran end to end (`source("app.R")`, keyword search, no call) |

The old smoke checks on the search, requests, answers and limits are kept. Its page checks were rewritten for the engine. New checks:

- Confirm runs the pipeline once; nothing is asked or counted before.
- The chat's proposal is not applied until Confirm, and a chat-proposed verbatim value the analyst never typed is refused.
- The same value again does nothing. New topic clears the question, and the same question is then asked again.
- A follow-up is a new value, sent with the context.
- "Show me how in R" sets, confirms, pins and logs.
- A report read is logged, and FACTS get the reader's advice, never the report's text.
- A draft is refused.
- Chat calls count against `CALLS_PER_WINDOW` and against `CALLS_PER_DAY` (all sessions, one file). At the limit no call is made, and a question past it is not asked. The model is stubbed.
- The chat uses the profile's endpoint, worker model and key variable.
- FACTS hold the answer as shown, the unsupported sentences and R's flags, and name sources only under `SHOW_SOURCES`.
- The reflexes are interviewer plus survai. The prompt has no digit and no source, and the pipeline files are apart.
- Public:
  - the AI banner in today's words, one banner, no logo, three pages, no Report reader;
  - the server-key box takes no key, and the key is never in the page;
  - chat and question calls count per visit.

Browser, 440px and desktop, no model call:

- **Public copy** (`SURVAI_PROFILE=public`, no server key):
  - **Start here:** the server-key box reads "The server has no key…".
  - **Ask:** two parts, Question and answer and Formulas. Propose shows "Awaiting confirm" with R's check and Confirm. Confirm with no key gives the toast and no call. The accordion opens to the survey card.
  - **Formulas:** the list of formulas.
  - **Methodology:** three headed cards and both figures.
  - **Docked chat:** below the page at 440px. A message with no key gets "No usable reply: … the server has no key".
  - No horizontal overflow on any page (document width 440).
  - After the sticky change, the AI label stays at the top when scrolled to the bottom of Methodology at 440px and in the docked chat. At desktop width it is also at the top, with the chat docked on the right.
- **Work copy:** the red UNCLASSIFIED banner and the logo slot. Ask has three parts (with Report reader), with no overflow.

## 6. BLOCKING

None. The reference reproduces exactly, the six pipeline reflex files keep their bytes, and `R/retrieve.R`, `R/embed.R` and `R/render.R` are unedited. In `build/` only `inbox.R` was edited (section 1, item 2). For Part B: the decision on 1.8 (a refused Confirm), and whether to restore the key instructions (1.5) and drop the Report reader line on public (1.12).
