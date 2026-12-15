# Phase T8 plan: every tool interviews, one Approve confirms, start over

This is a plan only: no code is written until the manager answers. It is the third version
(2026-12-12), written to Kevin's final scope:

> "I want to change out all the tools at once. Only SurvAI_expert uses openrouter as I will host
> this on shiny.io. Again, the chat is there to interview the user and advise them as a survey
> methodologist expert. The interview leads to filling the fields so that users do not have to
> unless needed. The user still confirms plans."

Kevin's earlier rulings stand: "Approve is confirm", and the interview runs with no field form on
the screen.

## 0. What exists today (checked)

**Every tool is on the shared shell.** svysegment, QuestionR, SurvAI_Expert and chaRt each build
their page with `app_shell()` (R/shell.R), dock `mod_chat_ui()`, and run `mod_fields_server()` and
`mod_chat_server()` (R/fields.R, R/chat.R). None uses `ui_shell.R` or a navbar of its own any more,
so CLAUDE.md's layout row is out of date there. I do not edit CLAUDE.md; Kevin may want to.

**The cards are drawn by each tool's own code**, through `field_ui()`. That is why the tools still
show fields:

| Tool | Where its cards are drawn |
|---|---|
| QuestionR | `tool_questionr.R` |
| svysegment | `ui_data.R` and `ui_workspace.R` |
| SurvAI_Expert | `tool_survai.R` |
| chaRt | `ui.R` |

**Confirm today:**
- It is drawn by `field_ui()` (`confirm_button()`) and pressed through `mod_fields_server()`.
- A suggestion cannot stand in for a button. A tool's own R can send any text with `chat_send()`,
  and the server cannot tell that from a click on a suggestion (contract rule 12). So Approve must
  be a real `actionButton()`, drawn only in a shared file, as Confirm is now.
- A chat message cannot hold a button either: every message passes through `md_text()`.

**The endpoint is already per tool**, without forking llm.R; see §3.

## 1. The role and the flow, the same in every tool

**The chat interviews and advises as an expert survey methodologist.**
- It asks for one field at a time, explains what R found, and gives its assessment when asked.
- It proposes values, with one reason each.
- What the analyst answers fills the fields. R checks every value and computes every number.

**The analyst:**
- never has to fill a field;
- can choose "Fill in by hand", and must when there is no key;
- always approves.

**On the screen:**
1. The tool's tab shows its results, its report and any box for the analyst's own material: the
   questionnaire paste box, chaRt's file chooser, svysegment's data choice. It shows no field form.
2. When the required fields of a stage are filled, R, not the model, posts one summary in the chat.
   - It is a read-only list: each field's label, its value, and who set it ("the chat", "you", or
     "R: why").
   - Any gated proposal comes last and is shown in full, with R's evidence in words.
3. Under the conversation, a strip in the chat panel holds **Approve** and **Change something**.
   - Approve is the Confirm: one click confirms every proposal in the summary and records the
     approval.
   - The stage's next step (Run, Fit, the answer, the codebook) needs an approval that still holds.
4. Changing any value afterwards ends the approval. R posts a new summary that shows what changed.
5. "Fill in by hand" is one link on the tab.
   - It opens the cards, which then only propose; filling by hand ends in the same summary and the
     same Approve.
   - With no key, the tab says so first and offers this link.
6. **Start over** sits in the chat header on every page.

**What stays as it is:** results, the report, Methodology, and each tool's own non-field work
(chaRt's codebook labels and charts, svysegment's plots and report bundle, SurvAI's sources and
formulas).

## 2. The shared engine (template/ first)

### R/fields.R

**New optional field parts.** `FIELD_PARTS` is unchanged.
- **`own_box = TRUE`.** The analyst's own material, entered in a box that stays on the tab, never
  behind the hand link. The chat points to it instead of asking for it.
- **`stage = "<name>"`.** Which approval the field belongs to. The default is one stage, `"all"`;
  svysegment needs several (§4.3). Each stage's summary waits until the stages before it are
  approved.

**New functions:**
- **`approval_rows(fields, state, stage)`.** One row per field of the stage that applies, in
  `APP_FIELDS` order.
  - It gives the label, and the value in use: "not given" for an empty optional field, or
    "waiting for your Approve: Y", with the value in use beside it when one is in use.
  - It gives who set the value, through `field_setter()`.
  - It adds the evidence the tool hands in as words (`summary_extra(state, stage)`, a function
    passed to `mod_chat_server()`).
  - An `own_box` field shows what R found in it ("12 questions; the first: …"), not all of it.
- **`approval_ready(fields, state, stage)`.** TRUE when the earlier stages are approved, every
  required field of this stage that applies is either applied (and not stale) or a gated proposal
  waiting, and nothing in the stage is stale.
- **`approval_snapshot()`.** The values of the stage in use, through `field_value()`.
- **`approval_holds(state, fields, stage)`.** TRUE when the approved snapshot is identical to the
  snapshot now, and every earlier stage's approval holds.
  - Nothing is written when a field changes: the approval simply stops holding, whatever wrote the
    field.
- **`approval_changes()`.** "Target population: was Adults", for each value that changed since the
  last approval.
- **`field_approve(state, fields, stage)`.** The analyst's Approve.
  - It is refused unless the approval is ready and the rows are those of the last summary shown, so
    an old Approve never approves new values.
  - It confirms every waiting proposal of the stage through `field_confirm(by = "analyst")`, logged
    "confirmed by Approve".
  - If one is refused, it confirms nothing, says which value failed, and the summary is posted
    again.
  - It then stores the snapshot and logs "(approval) approved".
- **`fields_restart(state, fields)`.**
  - It clears every field with `field_clear()`, logged "cleared: start over", and every approval.
  - It sets `state$chat_from` to `length(state$chat_log) + 1` and raises `state$restarts` by one.
  - It logs "(start over)".
- **`analyst_words()`.** Reads from `chat_from` on, so the verbatim check does not count words typed
  before a start over.
- **`field_ui()`.** A gated field now proposes only: "Waiting for your Approve, in the chat". Its
  Confirm button goes in the last engine commit (§9), and `field_confirm()` stays for Approve.
- **`hand_route(ns, state, cards, has_key)`.** The one wrapper around a tool's cards.
  - Closed, it draws a "Fill in by hand" link.
  - With no key, it draws first "The chat needs a key: paste one on Start here, or fill in by hand".
  - Open, it draws the cards and "Back to the interview".

### R/chat.R

- **`mod_chat_ui(id, interview = FALSE)`.** With `interview = TRUE`:
  - a "Start over" button in the header;
  - a `uiOutput` strip under the shinychat box, where R draws Approve and Change something, or
    Start over and Keep going, only while they apply.
- **`mod_chat_server(..., interview = FALSE, stages = NULL, approved = NULL, summary_extra = NULL)`.**
  - `approved(stage, state)` is the tool's step after an Approve, such as starting the answer or
    the search, and returns R's line ("Approved. Run is ready on the Questions tab.").
  - The two other arguments are described above.
- **The summary.** An observer posts it once for each new set of rows of a ready stage that is not
  approved.
  - It is R's message, through `chat_tell()`, and so escaped.
  - It makes no model call and works with no key.
- **Change something.**
  - R asks "Which value do you want to change?", with the labels as suggestions.
  - The next message goes to the interviewer with a CHANGE line in FIELDS.
- **Start over.** It comes from the header button, or from a message matching "start over", "start
  again", "restart", "go back to the beginning" or "begin again" (whole words, any case).
  - R answers before the tool's own turn and the key check, with no model call.
  - Only the strip's Start over resets.
  - R then says "Started over." and asks the first question.
- **LAST** is built from `chat_from` on.
- **FIELDS** gains an APPROVAL line (shown / approved), a CHANGE line, and the line for `own_box`
  fields: "pasted in its box on the page: point to it".
- **`CHAT_FORMAT`.** With `interview` on, its Confirm sentence names Approve: "A gated field is not
  applied until the analyst presses Approve under R's summary; you cannot press it."
- **No new reply type.** None of the six types can approve, start over or clear a field.

### R/llm.R

No change; see §3.

### www/drsvyr.css

Rules for the strip, the header button and the hand link.

### The template as a tool

- `interview = TRUE`.
- The data, context and weight cards go behind `hand_route()`.
- Data is the analyst's choice, as an `own_box`.
- Approve unlocks the weighted count.

## 3. Endpoints: one shared llm.R, a setting per tool

**This already works, and needs no change to llm.R.**
- `R/llm.R` defines `APP_LLM` as a constant: format "anthropic", `https://api.anthropic.com/v1`,
  `ANTHROPIC_API_KEY`, `claude-sonnet-5-5`.
- Every function reads it when it is called: `cfg = APP_LLM` in `llm_complete()` and
  `check_connection()`, and `APP_LLM$key_var` in `key_in_force()`.
- A tool that needs another endpoint replaces it in its own `app.R`, after R/ is sourced. SurvAI does
  this now: `assign("APP_LLM", profile_chat_llm(MODEL_PROFILE), envir = globalenv())`, with format
  "openai", the profile's `base_url` and `key_env`, and `cache = "none"`.

| Tool | Endpoint in T8 |
|---|---|
| svysegment, QuestionR, chaRt, template | The default `APP_LLM`, unchanged. svysegment's own writing model in `llm_svysegment.R` reads the same `APP_LLM`. |
| SurvAI_Expert | Two deployments, one copy; see "SurvAI_Expert's two deployments" below. |

**What I would add:**
- A contract rule that `APP_LLM` is assigned only in `R/llm.R` and, at most once, in `app.R`, with
  the same parts (format, base_url, key_var, model, max_tokens, timeout, cache).
- The contract prints which endpoint each tool uses, so a mistake is seen.
- No key may appear in it: `key_var` names a variable, never a value.

**The key on shinyapps.io:**
- shinyapps.io has no secrets setting at deploy time. SurvAI's README already says what to do:
  stage the app in a folder that is not a git repository, put `SURVAI_PROFILE=public` and
  `OPENROUTER_API_KEY` in an `.Renviron` there, and deploy that folder with `.Renviron` in
  `appFiles`.
- Under `public`, `SERVER_KEY` is TRUE: there is no key box, the key never reaches the page, and
  calls are capped per visit and per day.
- `.gitignore` already lists `.Renviron`. No key is written into any repository file, and none is
  in this plan.

### SurvAI_Expert's two deployments (Kevin: Sonnet 5.5 at work, Llama 4 on shinyapps.io)

**One copy, no code edits between deployments.** This is already how SurvAI picks its endpoint.
- At start-up, `app.R` reads the environment variable `SURVAI_PROFILE`, defaulting to `"work"` when
  it is not set, and takes that profile from `MODEL_PROFILES`.
- `profile_chat_llm()` turns the profile into the chat's `APP_LLM`, and the pipeline (plan, rerank,
  answer, embeddings) reads the same profile.
- T8 changes only the `public` profile's model ids.

| Deployment | `SURVAI_PROFILE` | Endpoint | Chat and answer model | Key |
|---|---|---|---|---|
| Work | not set (`work`) | the work server's OpenAI-compatible route (a placeholder in `app.R`, filled in at work) | Sonnet 5.5, under the work server's name for it | In `.Renviron` at work, in the variable the profile's `key_env` names (WORK_GUIDE: "Kevin sets `SURVAI_PROFILE=work` and the key variable in `.Renviron`"), or pasted in the key box on Start here: the key box is shown under `work` |
| shinyapps.io | `public` | `https://openrouter.ai/api/v1` | `meta-llama/llama-4-maverick` (recommended; see below) | `OPENROUTER_API_KEY` in an `.Renviron` in the staged deploy folder, which is not a git repository, listed in `appFiles` (README, "Other hosts"). No key box: `SERVER_KEY` is TRUE |
| Home | `test` | OpenRouter | `anthropic/claude-sonnet-5.5`, the same model as work, for comparing | `OPENROUTER_API_KEY` in the home `.Renviron` |

- `.gitignore` lists `.Renviron`. No key is in any repository file, and none is in this plan.

**Is the work endpoint APP_LLM's?** Not as the repository stands, and only Kevin can say at work.
- **The other tools** call `APP_LLM`: format `"anthropic"`, which is the `/messages` route.
  - At work its `base_url` is to be the work server's, by a commit (the llm.R comment says so).
  - That is a code edit between home and work for those four tools.
- **SurvAI** calls the `"openai"` format, the `/chat/completions` route, at the work profile's own
  `base_url`.
  - It needs that format because it also calls `/embeddings` and uses `response_format`.
- **Both name Sonnet 5.5**, so the model is the same. The route and the URL may differ.
- **Question for Kevin:** does the work server offer both routes? If it offers only the OpenAI one,
  the other tools would move to `format = "openai"` at work. If it offers only the Anthropic one,
  SurvAI's chat could, but its embeddings could not.
- **Offered, not part of the plan:** the same start-up pattern could end the home/work edit for the
  other four tools, for example `APP_LLM$base_url` read from an environment variable when it is
  set. That is a shared-file change to llm.R, and Kevin's choice.

**Which Llama 4: Maverick.** Checked against OpenRouter's live model list (`/api/v1/models`,
fetched 2026-12-12):

| id | context | USD per million tokens, in / out | lists `response_format` and `structured_outputs` |
|---|---|---|---|
| `meta-llama/llama-4-maverick` | 524,288 | 0.35 / 1.00 | yes / yes |
| `meta-llama/llama-4-scout` | 1,310,720 | 0.10 / 0.30 | yes / yes |
| `anthropic/claude-sonnet-5.5` (work's model, for comparison) | 1,000,000 | 2.00 / 10.00 | yes / yes |

- **Why Maverick:** it is the larger of the two. Scout's lower price and longer context matter less
  here than how well the model:
  - keeps to the chat's JSON format, the citation rules, and formulas shown as stored;
  - says when the library does not hold an answer.

  Maverick costs about a sixth of Sonnet 5.5 per token.
- **What changes in `MODEL_PROFILES$public`:** `worker` and `adviser` become
  `meta-llama/llama-4-maverick`, with `price = c(input = 0.35, output = 1)`.
- **What stays:** `embed` stays `openai/text-embedding-3-large`, because the public store was built
  with it and a different embedding model would need the store rebuilt.
- **One more setting:** `json` stays `"response_format"` for the pipeline only if the providers
  OpenRouter routes to honour it.
  - The list shows support across all of a model's providers, not that each one has it.
  - The build adds OpenRouter's "require parameters" routing preference in `api_args`, so a call
    goes only to a provider that supports the schema. If that is refused, the profile falls back to
    `json = "prompt"`, which the pipeline's error hint already names.

**The chat's contract under Llama 4.** It needs no JSON mode of OpenRouter's.
- The chat call (`llm_json()` in the shared llm.R) asks for JSON in the prompt.
- R parses the reply, with the repairs for quotes and closing brackets, and asks once more when no
  JSON comes back.
- `chat_reply()` then checks the type, the parts, the field's own check and the numbers, and sends a
  failed reply back once with what was wrong.
- A second failure becomes `cannot`: "could not fill this" for a set, or "No usable reply" for
  anything else. Nothing unchecked is shown.

So your reading is right: the existing retry and `cannot` path covers it. The cost is calls. One
message can take up to four model calls (two parses, each up to twice), all counted against the
caps.

**The risk: answers will differ from work's.** Llama 4 is not Sonnet 5.5. Four things to watch on the
hosted copy:
- **Citations.** The library's passages are the same, but which ones are cited, and how faithfully,
  may differ.
- **Formulas.** The pipeline asks for a formula as stored. R's formula check is the guard, but a
  weaker model may fail it more often, and fewer formulas would then be shown.
- **No invented sources.** R checks every citation against the passages it was given. A model that
  invents one has it refused, which costs a retry or loses the answer.
- **The interview.** It may reach the summary in more turns, and may need the CHANGE line more
  often.

The hosted copy is labelled AI on every page, and its answers are in Kevin's voice. That stays.

**A live check for Kevin to run on the Llama copy before he publishes.** It costs money, and it is
not run without his yes.
- **The script:** T8 adds a `public` step to `tests/live_check.R`, which already caps its calls and
  has a dry run (`LIVE_DRY=1`, no network).
  1. Five library questions from `tests/gold.csv`: a design-effect formula, a weighting step, a
     variance method, a nonresponse adjustment, and one the library does not cover.
  2. For each, it prints the answer and checks:
     - that every citation is a passage it was given;
     - that every formula matches the store character for character;
     - that the uncovered question is answered "not in the library", not with an invented source.
  3. One interview, driven with fixed analyst messages: from the first question through to R's
     summary, then Approve, then the answer. It prints every chat reply and R's note, and counts
     the turns.
- **Cap:** 30 calls.
- **Cost:** at Maverick's prices, about 30 calls of about 8,000 tokens in and 1,000 out, plus a few
  embedding requests: about **USD 0.15 to 0.25**.
- **An optional comparison:** the same run under `test` (Sonnet 5.5 on OpenRouter) sets the two
  side by side, for about USD 1 to 1.50 more.
- **When Kevin runs it:** at home, with `SURVAI_PROFILE=public` and his own `OPENROUTER_API_KEY` in
  the environment. The key is never printed.

**The call caps.** The interview adds chat calls to each visit, so `CALLS_PER_WINDOW` and
`CALLS_PER_DAY` on the hosted copy may need raising. The live check's turn count will show by how
much. The setting is Kevin's.

## 4. Tool by tool

### 4.1 QuestionR

- **What moves it:**
  - `interview = TRUE`;
  - the job, brief and message cards behind `hand_route()`;
  - the questionnaire box always on the tab (for the evaluate job).
  - Everything else is its own and stays: the review, the written items, the report and
    Methodology.
- **Fields:**
  - job;
  - research_question, population, country, modes;
  - kinds (evaluate), questionnaire (`own_box`, evaluate);
  - kind, construct, n_items, reference_period (write);
  - message (gated, `holds = FALSE`, assembled by R).

  One stage.
- **The summary:** each brief field with its setter; the questionnaire as "N questions; the first:
  …"; and last, what the model is told, in full.
- **Approve unlocks:** Run. It confirms `message` (Kevin: Approve is Confirm), and Run sends exactly
  that text.
- **Its own changes:**
  - `observeEvent(state$restarts, state$message_key <- NULL)`, so the same brief typed again is
    assembled again;
  - Run's `ready` becomes `approval_holds()`;
  - the Start here step and the lead line name Approve.
- **Start over:** both results stay, stale through `run_stale()`, and stay in the report.
- **Tests:**
  - Run is disabled until Approve;
  - Approve confirms `message`, and the run sends it;
  - a message edit after approval disables Run;
  - the box is on the tab while the brief cards are not;
  - after a start over, the results are stale and still in the report, and the brief is
    re-assembled;
  - the hand-route path fills every field and reaches the same summary;
  - every reference prompt still reproduces character for character.

### 4.2 SurvAI_Expert

- **What moves it:** `interview = TRUE`, the question card behind `hand_route()`, and
  `approved = function(stage, state) <start the answer>`.
  - Its own stays: the pipeline, the sources, the formulas, the report reader (not under `public`),
    the profiles and the call caps.
- **Fields:** `question` (gated, the analyst's own words). One stage.
- **The interview:**
  - The chat asks what the analyst wants to know, or about their situation for advice, and
    sharpens the question with them.
  - Then it sets `question` from their words: the field is verbatim.
- **The summary:** the question as it will be answered, then Approve.
- **Approve unlocks:** the answer, which starts on Approve as it starts on Confirm today. The plan is
  the question.
  - A follow-up is a new question, so a new summary and a new Approve. That is one click a question,
    which is what "the user still confirms plans" asks for.
- **Endpoint:** §3; there is no key box under `public`.
- **The model change:** `public` moves to Llama 4 Maverick, with the comments in `app.R` and the README's
  model lines (now Gemma 4) updated. `tests/live_check.R` gets the `public` step described in §3, which
  is written and dry-run (`LIVE_DRY=1`) but not run live.
- **Tests:**
  - Approve starts the answer, which no reply can do;
  - a follow-up needs a new Approve;
  - under the public profile there is no key box and no hand route is needed while the server key
    is there;
  - with no server key the page says the assistant is not available, as now;
  - every request still matches the reference, the public profile's included.

### 4.3 svysegment

- **What moves it:**
  - `interview = TRUE` and four stages;
  - the setup cards in `ui_data.R` and `ui_workspace.R` behind `hand_route()`;
  - the data choice as an `own_box`;
  - Approve of each stage calls what the stage's button calls today, unchanged.
  - Its own stays: the search, plots, results, report bundle, and its writing model with
    `www/ai_reflexes.md`.
- **The fields and stages:**

  | Stage | Fields |
  |---|---|
  | survey | data, the survey fields of the data card, notes, question, design (gated), battery (gated), k_range |
  | count | k (gated), shown after the search |
  | items | keep_items (gated), drop_reason |
  | groups | names, domain, hypothesis, recode (gated, optional) |

- **The summaries:**
  - survey: the design in words (strata, units, weight, and documented or assumed), the battery and
    R's check of it, the counts to fit, and the search's time estimate;
  - count: the count chosen, beside what the search found;
  - items: the items kept and dropped, with the reason;
  - groups: the names, the comparison and its hypothesis, and any recode.
- **Approve unlocks:**
  - survey: the search (Fit). It runs on Approve, with the estimate in the summary, because it
    blocks the page for minutes. It could instead stay a button; that is Kevin's choice.
  - count: the segment profiles;
  - items: the refit with the kept items;
  - groups: the comparison and the report.
- **Estimates:** Approve calls the same `apply_fields()` and `run_search()` as Fit and Confirm do
  today, in the same order. Nothing in the computing changes (CLAUDE.md rule 6).
- **Before building:** the exact stage boundaries are confirmed by reading `apply_svysegment.R` and
  `ui_workspace.R` in full.
- **Tests:**
  - each stage's Approve unlocks only its own step;
  - a change in an early stage ends every later approval;
  - the documented reference and P2-2 reproduce;
  - P4c-2 and T2a-6 are rewritten to press Approve;
  - the full search (about three minutes) runs as always and gives the same result.

### 4.4 chaRt

- **What moves it:** `interview = TRUE`, the file and dictionary cards in `ui.R` behind
  `hand_route()`, and the file chooser as an `own_box`.
  - Its own stays: the codebook labels, which keep their own "Propose it" and "Accept all AI labels"
    since they are the codebook and not fields, the charts, the dashboard and the report. It keeps
    its own turn (`own = chart_own`) and its T7 `evidence`.
- **Fields:**
  - file (gated, `own_box`);
  - missing_codes (gated);
  - as_numbers (gated; applies only when R finds numbers held as text);
  - row_unit (gated).

  One stage.
- **The summary:**
  - the file and what R read (rows, columns);
  - the codes that mean missing, and what R would read differently;
  - the columns read as numbers;
  - what one row is.
- **Approve unlocks:** the data dictionary and the charts.
- **T7 holds:** `chart_chat_evidence()` reads confirmed values, proposed values, and
  `analyst_words()` from `chat_from`.
- **Tests:**
  - The cost is the smoke test: of its 695 fast checks, many press `confirm_<id>` (T5, T6, T7). I
    estimate 60 to 100 checks to rewrite, so that they press Approve.
  - T7-1 to T7-4 stay as written.
  - `reference.rds` must still be rebuilt identically, and the heavy run passes.

### 4.5 The template

This is covered in §2. Its tests: the contract rules below, each broken on purpose to show it
fails.

## 5. Approve is Confirm, and the T6 holds rule

**Who presses it.** Approve is the only confirm in the interview flow and the hand route alike.
- It is drawn only by `chat.R` and pressed only through `chat.R`'s observer.
- No reply type, no `chat_send()` and no `chat_tell()` can press it.

**T6, with Approve where Confirm stood (Kevin's reading):**
- A proposal waits until Approve.
- On a field that holds (the default), the confirmed value stays in use until a new Approve
  confirms the proposal.
- With `holds = FALSE`, the proposal takes the value out of use until Approve. These are QuestionR's
  `message`; svysegment's design, battery, k and keep_items; and none of chaRt's fields.

**What this does to an approval.** The approval is over the values in use.
- A proposal waiting on a field that holds does not end it: the approved value stays in use, as T6
  says. R posts a new summary at once that shows the proposal waiting.
- A proposal with `holds = FALSE`, or any applied change, ends it, so the step waits.

**What does not change.** `field_value()`, `field_set()` and `field_confirm()` stay as they are.
Contract rule 13 keeps its three cases and presses Approve where it pressed Confirm.

## 6. Start over, and going back to one field

**Start over:** as in §2. It empties every field and approval, the history the model is sent, and
the verbatim words; it logs it and raises `restarts`. Results stay, stale through each tool's
existing stale path. Each tool resets what it keys on fields by observing `restarts`:
- QuestionR's `message_key`;
- svysegment's `cfg`, if it is keyed on fields; the build checks this;
- chaRt's codebook stays with the file, which the start over clears; the build checks it.

**One field:** today's `set` covers it, and nothing is cleared.
- "Change the population" goes to the interviewer.
- An ungated value applies at once; a gated one is proposed and waits for Approve.
- The approval ends, or a new summary shows the proposal waiting.
- Change something only makes the request explicit.
- Emptying an optional field stays on the hand route; a model reply that empties fields would be
  a new power.

## 7. The methodologist's role: proposed reflex text for Kevin, not edits

The mechanics need no reflex change. Below is the proposed text for `www/reflexes/interviewer.md`
(shared; Kevin edits it in the Claude project). It has no digits, as the reflex checks require.
No smoke test pins the chat's system prompt.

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

**Wording to change in `confirm_is_the_analysts`:** "presses Confirm on its card" becomes "presses
Approve under R's summary, in the chat".

`my_assessment` is unchanged. The tools' own reflex files (`questionr.md`, `survai.md`, `chart.md`,
and svysegment's own) need nothing for T8, beyond what Kevin may want.

## 8. Contract and smoke tests

### tests/contract.R (shared)

- **Rule 4:** no tool file draws an Approve, Change something, Start over or Confirm button.
- **Rule 6:** "a gated field is not applied without Approve", driven through the strip.
- **Rule 13:** the three T6 cases, pressing Approve.
- **New rule 14: the approval is the analyst's.**
  - One summary per ready stage appears, from R, with no model call and every value escaped.
  - No reply, `chat_send()` or `chat_tell()` approves.
  - Approve confirms each proposal shown.
  - A later change ends the approval; a waiting proposal on a field that holds does not end it.
  - An old Approve is refused.
  - A later stage cannot be approved before an earlier one.
- **New rule 15: start over is R's.**
  - The button and the phrases bring R's question, with no model call.
  - Keep going changes nothing.
  - Start over:
    - empties every field and approval, and raises `restarts`;
    - logs it;
    - leaves out of LAST everything said before;
    - stops the verbatim check counting earlier words.
  - `chat_send()` cannot reset.
- **New rule 16: interview first.** The tab, with a key and the hand route closed, holds no field
  input except for `own_box` fields. With no key, the hand link comes first.
- **New rule 17: the endpoint.** `APP_LLM` is assigned only in `R/llm.R`, and at most once in
  `app.R`, with the same parts. No assigned value looks like a key.

### template/tests/smoke.R

- Each new rule is broken on a sourced copy of the file, to show it fails.
- The T7 checks still pass.

### Each tool's smoke test

As listed in §4. Every reference each tool keeps reproduces as before.

## 9. Order of work: each commit passes its own tests

1. **Engine and contract in template/:**
   - fields.R, chat.R, the css, contract.R, the template tool, and the template's smoke test;
   - for the commits that follow, `field_ui()` still draws Confirm when `interview` is off, so that
     a tool not yet moved still passes.
2. **Copies of the shared files to the four tools.** Each tool's smoke test passes with `interview`
   off. This is one commit.
3. **QuestionR** moved, with its smoke test.
4. **SurvAI_Expert** moved, with its smoke test.
5. **chaRt** moved, with its fast and then heavy smoke tests.
6. **svysegment** moved, with its smoke test and the full search.
7. **Engine cleanup.**
   - The old Confirm path and the `interview` switch go, now that every tool is on the flow.
   - The shared files are copied to all five, and all five smoke tests run.
8. **The report.** `phaseT8_report.md`, DESIGN §18, and each tool's STATUS or README where it
   describes Confirm.

**Size:**
- about 260 lines of shared code;
- about 200 in the contract;
- about 40 lines of own code each in QuestionR, SurvAI and chaRt, and about 150 in svysegment;
- smoke checks: many in chaRt and svysegment, where they press Confirm today.

No live call, no push, no merge, no deploy.

## Questions for the manager and Kevin

1. svysegment's search: does it start on the survey stage's Approve (my choice, with the time
   estimate in the summary), or stay a Fit button pressed after Approve?
2. SurvAI's hosted copy: Llama 4 Maverick (my recommendation) or Scout? And may Kevin run the live
   check of §3 (about USD 0.25) before publishing?
3. The call caps on the hosted copy: raise them for the interview?
4. Reword `confirm_is_the_analysts` and add the five reflexes in §7?
5. Buttons in a strip under the conversation, not inside the message: acceptable?
