# Phase T8 plan: interview first, one summary, Approve is Confirm, start over

A plan only: no code is written until the manager answers. Second version (2026-12-12), with Kevin's
two decisions folded in:

- "I tested all of the tools and they still show fields and the user is not being interviewed like
  I have requested."
- "Approve is confirm."

## 0. What exists today (checked)

- **Every tool is on the shared shell.** svysegment, QuestionR, SurvAI_Expert and chaRt each build
  their page with `app_shell()` from `R/shell.R`, dock `mod_chat_ui()` and run `mod_fields_server()`
  with `mod_chat_server()`. None of them uses `ui_shell.R` or a navbar of its own any more.
  CLAUDE.md's layout row is out of date on this; I would not edit CLAUDE.md, but Kevin may want to.
- **The cards are drawn by each tool's own code**, through `field_ui()`:
  - QuestionR: `tool_questionr.R`;
  - svysegment: `ui_data.R` and `ui_workspace.R`;
  - SurvAI_Expert: `tool_survai.R`;
  - chaRt: `ui.R`.

  So hiding the field form needs one shared wrapper, which every tool calls around its cards.
- **Confirm lives on each gated field's card.** It is the `confirm_button()` that `field_ui()`
  draws, pressed through `mod_fields_server()`.
- **A suggestion cannot be a button.** A tool's own R sends any text with `chat_send()`, and the
  server cannot tell that from a click on a suggestion (contract rule 12 logs both as
  "suggestion"). So Approve must be a real `actionButton()`, drawn only in a shared file, as Confirm
  is today.
- **A chat message cannot hold a button.** Every message passes through `md_text()`, so the buttons
  go in a strip of the chat panel under the conversation.
- **QuestionR assembles `message` once per brief**, keyed on `state$message_key`. After a start over
  the same brief would not be assembled again, so the tool must hear of the start over.

## 1. The flow on every tool that moves

1. The tool's tab shows its results, the report button and any box for the analyst's own text. It
   shows no field form.
2. The chat asks one question at a time, and R fills the fields behind it.
3. When a stage's required fields are all filled, R posts one summary in the chat: a read-only list
   with each field's label, its value and who set it ("the chat", "you", or "R: why"). Any gated
   proposal comes last, in full.
4. Under the summary, in the chat panel's strip, are two buttons: Approve and Change something.
5. Approve confirms every waiting proposal in the summary and records the approval. The tool's Run,
   or whatever it computes next, needs an approval that still holds.
6. Changing any value afterwards ends the approval, and R posts a new summary that shows what
   changed.
7. The hand route is one link on the tab, "Fill in by hand", which opens the cards. With no key the
   tab says so first and offers that link. Filling by hand ends in the same summary and the same
   Approve.

**What stays as it is:** the results, the report, Methodology and the questionnaire paste box.

## 2. The plan, file by file (template/, then QuestionR)

### template/R/fields.R (shared)

**New optional field parts** (`FIELD_PARTS` is unchanged, so no tool must add them):

- **`own_box = TRUE`.** The field is the analyst's own text and is entered in a box that stays on
  the tab, never behind the hand link: QuestionR's questionnaire, and chaRt's file. The chat asks
  for it by pointing to the box.
- **`stage = "<name>"`.** Which approval the field belongs to. By default every field is in one
  stage, `"all"`. svysegment would need several (§6); QuestionR, SurvAI_Expert and the template
  need none.

**Approval functions:**

- **`approval_rows(fields, state, stage)`.** One row per field of the stage that applies, in
  `APP_FIELDS` order:
  - the label;
  - the value in use, or "not given" for an empty optional field;
  - a waiting proposal, as "waiting for your Approve: Y", with the value in use beside it when there
    is one;
  - who set it, through `field_setter()`.

  An `own_box` field shows what R found in it rather than all of it: the questionnaire as "12
  questions, the first: …", with the box named.
- **`approval_ready(fields, state, stage)`.** TRUE when every required field of the stage that
  applies is either applied and not stale, or a gated proposal waiting, and no field of the stage
  is stale.
- **`approval_snapshot(fields, state, stage)`.** The applied value of every field of the stage,
  through `field_value()`.
- **`approval_holds(state, fields, stage)`.** TRUE when the approved snapshot is identical to the
  snapshot now. Nothing is written when a field changes: the approval just stops holding, so
  "changing any field ends the approval" is true by construction, whatever wrote it (the chat, a
  card, R, a clear).
- **`approval_changes()`.** "Target population: was Adults", for each field that differs from the
  last approved snapshot.
- **`field_approve(state, fields, stage)`.** The analyst's Approve:
  - it is refused unless `approval_ready()` holds and the rows are those of the last summary shown
    (`state$approval_shown[[stage]]`), so an old Approve never approves new values;
  - it confirms every waiting gated proposal of the stage through `field_confirm(by = "analyst")`,
    each logged "confirmed by Approve";
  - it stores `state$approval[[stage]] = list(snapshot, time)`, taken after those confirms;
  - it logs one entry: field "(approval)", label "Approval: <stage>", event "approved".
- **`fields_restart(state, fields)`.** On a confirmed start over:
  - every field that has a value is cleared with `field_clear()`, logged "cleared: start over";
  - `state$approval` is set to NULL;
  - `state$chat_from` is set to `length(state$chat_log) + 1`;
  - `state$restarts` goes up by one, so a tool can reset what it keys on fields;
  - one "(start over)" entry is logged.
- **`analyst_words()`.** Reads from `chat_from` on, so the verbatim check does not count words from
  before a start over. With `chat_from` NULL it reads from 1, as now.
- **`field_ui()`.** It no longer draws Confirm.
  - A gated proposal shows "Waiting for your Approve, in the chat" and R's evidence.
  - The button reads "Propose this value" on a gated field and "Use this value" on any other.
  - `confirm_button()` goes; `mod_fields_server()` loses its Confirm observers.
  - `field_confirm()` stays: Approve calls it, and nothing else does.
- **`hand_route(ns, state, cards, has_key)`.** The one wrapper every tool puts around its cards.
  - With the hand route closed it draws one link, "Fill in by hand".
  - With no key it draws first "The chat needs a key: paste one on Start here, or fill in by hand",
    then the link.
  - Open, it draws the cards and a "Back to the interview" link.
  - `state$hand_open` remembers which.

### template/R/chat.R (shared)

- **`mod_chat_ui(id, interview = FALSE)`.** With `interview = TRUE`:
  - a "Start over" button sits in the header beside "The interviewer";
  - under the shinychat box sits `uiOutput(ns("strip"))`, where R draws Approve and Change
    something (and Start over and Keep going) only while they apply;
  - the header text reads "It asks, and R fills the fields. You approve them."
- **`mod_chat_server(..., interview = FALSE)`.** One switch for all of T8, FALSE by default, so a
  tool that has not moved behaves byte for byte as now.
- **The summary.** An observer posts it when a stage's approval is ready, does not hold, and this
  set of rows has not been shown.
  - It is R's message, through `chat_tell()`, so it is escaped. It holds one list line per row and,
    when there are changes, the `approval_changes()` lines under "Changed since you approved".
  - The model is not called and never writes it, and it works with no key.
- **Approve.** It calls `field_approve()`, then R says "Approved. <what the tool does next>". The
  tool gives these words in a new argument, `approved_text`.
- **Change something.**
  - R itself asks "Which value do you want to change?", with the labels as suggestions, and sets
    `state$chat_change`.
  - The analyst's next message goes to the interviewer, with one more FIELDS line: "CHANGE: the
    analyst wants to change a value; find which field from their message, and ask for its new
    value or set it."
- **Start over.** It comes from the header button, or from a message matching the start-over words
  ("start over", "start again", "restart", "go back to the beginning", "begin again"; whole words,
  any case).
  - A matching message is answered by R, before the tool's own turn and the key check, with no model
    call: "Start over? Every field and every approval are cleared. Results stay on the page, marked
    stale."
  - The strip then shows Start over and Keep going. Only that button resets: typing "yes" does not,
    and neither does `chat_send()`.
  - Then R calls `fields_restart()`, says "Started over." and asks the first field's question.
- **What the model is sent.** LAST comes from `state$chat_log[chat_from:]`; the log itself keeps
  everything, as the record.
- **`fields_block()`.** It gains one APPROVAL line, only with `interview` on and only when there is
  something to say: "R has shown every value for approval; answer questions about them, do not
  restate them", or "approved". It also gains the CHANGE line. An `own_box` field reads "the
  analyst pastes it in the box on the page: point to it, do not ask for it in the chat".
- **`CHAT_FORMAT`.** Unchanged: "A gated field is not applied until the analyst presses Confirm on
  its card" becomes true in substance under Approve. Its wording changes in every tool's prompt
  only if Kevin wants it to (see §5).
- **No new reply type.** None of the six types can approve, start over or clear a field. The new
  events are R's.

### template/www/drsvyr.css (shared)

- Rules for `.ws-chat-strip`, the header button and the `hand_route()` link.

### template/ as a tool: app.R and R/tool_template.R

- `interview = TRUE`, and the weight card behind `hand_route()`.
- The weighted count needs `approval_holds()`.

### QuestionR (its own files)

- **`app.R`.** `mod_chat_ui("chat", interview = TRUE)`, and `mod_chat_server(..., interview = TRUE,
  approved_text = "Run is ready on the Questions tab.")`. `new_state()` gains `approval`,
  `approval_shown`, `chat_from`, `restarts` and `hand_open`.
- **`R/fields_questionr.R`.**
  - `questionnaire` gets `own_box = TRUE`. Its chat_check, "pasted by the analyst; point to the
    card", stays.
  - `message` stays gated with `holds = FALSE`; its ask becomes "R assembles what the model is told
    once the brief is whole; it is the last item of the summary".
  - `START_STEPS_TEXT[2]` becomes "Answer the chat's questions, paste the questionnaire in its box,
    and approve the summary." It is one sentence.
- **`R/tool_questionr.R`.**
  - The tab draws the questionnaire box, always on the tab when the job is evaluate; the job, brief
    and message cards inside `hand_route()`; then Run, the results and the report.
  - Run's `ready` becomes `approval_holds(state, APP_FIELDS, "all")`, with "Waits for your Approve
    in the chat."
  - `observeEvent(state$restarts, state$message_key <- NULL)`.
- **The message in the summary.** It comes last and in full, since Approve confirms it.
- **After a start over, nothing else is needed.** `run_stale()` compares `fields_form()` with each
  run's form; with the fields cleared it fails, so both results are stale. The cards say Stale and
  `questionr_report()` still includes them.

### Copies

- `chat.R`, `fields.R`, `drsvyr.css` and `tests/contract.R` are copied byte for byte to all four
  tools (rule 1).
- **Every tool that has not moved, in T8:**
  - it has `interview` off and loses no function;
  - **but it does lose its card Confirm buttons**, since `field_ui()` no longer draws them.
- So a tool that has not moved has no way to confirm until it moves. I see two ways out, and this
  is a question for Kevin (§8):
  - **(a)** keep `confirm_button()` in `field_ui()` when `interview` is off, so the old flow works
    until a tool moves;
  - **(b)** move every tool in T8.

  I recommend **(a)**: the old Confirm is drawn only for a tool that has not moved, and its own
  smoke test still passes.

## 3. Approve is Confirm, and the T6 holds rule

- **What one click does.** One Approve confirms every waiting gated proposal of the stage. In the
  interview flow there are no other Confirm buttons, and in the hand route the cards propose only.
  - Approve is a button drawn only by `chat.R`, through an observer only `chat.R` has.
  - No reply type, no `chat_send()` and no `chat_tell()` can press it.
  - The contract test checks this (rule 14).
- **With T6, Kevin's reading is the rule, unchanged except that Approve stands where Confirm stood:**
  - a proposal waits until Approve;
  - on a field that holds (the default), the confirmed value stays in use until a new Approve
    confirms the proposal;
  - on one with `holds = FALSE` (QuestionR's `message`, and svysegment's battery, k and keep_items),
    the proposal takes the value out of use until Approve, as now.
- **What this means for Run.** The approval is over the values in use, so a proposal waiting on a
  field that holds does not end it: Run may still run on the approved value, as T6 says. R posts a
  new summary at once that shows the proposal waiting, and Approve takes it in. On a `holds = FALSE`
  field the value in use goes, so the approval ends and Run waits. (My first version ended the
  approval on any waiting proposal. Kevin's reading is better, and it keeps T6 whole.)
- **`field_value()`, `field_set()` and `field_confirm()` are unchanged.**
  - Contract rule 13 is rewritten to press Approve where it pressed Confirm; its three cases stay:
    the value stays while a proposal waits; a refused confirm leaves it; with `holds = FALSE` it
    leaves use.
  - A refused Approve, where a proposal fails its check again, confirms nothing in the stage. It
    says which value failed, and the summary is posted again.

## 4. Going back to one field

Today's `set` covers it, so nothing is cleared.

- "Change the population" goes to the interviewer, which asks for the new value or sets it.
  - An ungated value applies at once.
  - A gated value is a proposal, and under T6 the old value stays in use until Approve.
- The approval stops holding, or for a field that holds a new summary shows the change waiting.
- Change something only makes the request explicit: R's question, then the CHANGE line.
- Clearing the field would lose the value in use and stale the fields that need it, for nothing.
- Emptying an optional field ("drop the country") is the one thing `set` cannot do. It stays on the
  hand route for now. A model reply that empties fields would be a new power, and I would not add
  it.

## 5. The methodologist's role: proposed text for Kevin, not edits

The mechanics need no reflex change: R writes the summary, R answers a start over, and the FIELDS
lines say where things stand.

**Proposed text for `interviewer.md`** (shared, edited by Kevin in the Claude project). It has no
digits, as rule T5-7 in chaRt and SurvAI's smoke test require. No smoke test pins the chat's
system prompt (the references are the tools' run prompts), so nothing has to be saved again.

```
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

### own_text_in_its_box
- **When:** The NEXT FIELD is pasted in a box on the page.
- **Say:** Say what to paste and where the box is, and point to its card; then wait.
- **Never:** Ask the analyst to paste it into the chat.
- **Source:** DrSvyR DESIGN, phase T8.
```

**Wording that now reads wrong, for Kevin to change if he wishes:**

- `confirm_is_the_analysts` says "not applied until the analyst presses Confirm on its card".
  Proposed: "not applied until the analyst presses Approve under R's summary, in the chat".
- The same words are in `CHAT_FORMAT`, which is in `chat.R`. I would change those in code, with the
  same wording, when `interview` is on; with `interview` off the old words stay.

`my_assessment` is unchanged: it already gives a view with one alternative and leaves the choice to
the analyst.

## 6. The other tools: what moving each to the interview flow takes

For Kevin to decide which move in T8 and which later. None is changed without his answer.

### SurvAI_Expert: small

- **Fields:** one, `question`, which is gated and the analyst's own words.
- **The move:**
  - the question card goes behind `hand_route()`;
  - the chat takes the question, and R's summary is that one line with Approve, which runs the
    answer;
  - `approved_text` would be "Answering now".
- **Question for Kevin:** this adds one click to every question, so `question` might be better
  ungated, with the answer starting when the chat sets it. That would be a ruling on the gate,
  which is Kevin's.
- **Its public profile and its `ask = chat_ask_for(...)` are untouched.**
- **Size:** about 20 lines of its own code, and about 10 smoke checks rewritten where they press
  Confirm.

### chaRt: medium, mostly tests

- **Fields:** four, all gated:
  - `file`, which would be an `own_box`: the upload stays on the tab;
  - `missing_codes`;
  - `as_numbers`, which applies only when R finds numbers held as text;
  - `row_unit`.
- **The move:**
  - the cards in `ui.R` go behind `hand_route()`;
  - one summary covers the file and the data dictionary;
  - Approve opens the charts.
- **The charts are not fields.** The refinement there is chaRt's own turn (`own = chart_own`), and
  it stays as it is.
- **T7's evidence still works.** `chart_chat_evidence()` reads confirmed and proposed values and
  `analyst_words()`, so it carries on, starting from `chat_from`.
- **The cost is the smoke test.** It has 695 fast checks, and many press `confirm_<id>` on the cards
  (T5, T6, T7). Each such check must press Approve instead; that is perhaps 60 to 100 checks
  rewritten, and `reference.rds` must still be rebuilt identically.
- **Size:** about 40 lines of its own code.

### svysegment: large, needs stages

- **Fields:** fourteen, with computing in between:
  - data, design and battery;
  - then `k_range` and the search, which is about three minutes and blocks;
  - then `k`, chosen from the search;
  - then `keep_items`, then names;
  - then domain, hypothesis and recode.
- **Why one summary at the end cannot work:** the search needs data, design and battery approved
  first, and `k` cannot be asked until the search has run.
- **The move:**
  - three or four `stage`s, each with its own summary and Approve before the computing that follows
    it;
  - cards in `ui_data.R` and `ui_workspace.R` go behind `hand_route()`;
  - Fit becomes the chat's step after the stage's Approve, or stays a button on the tab;
  - `design` and `battery` keep their evidence, which the summary would have to show for Approve to
    mean what Confirm means: a design summary and a battery check, in words, not as cards.
- **Its writing model's reflexes, `www/ai_reflexes.md`, are separate and untouched.**
- **Size:** about 150 lines of its own code, and much of `tests/smoke.R` rewritten. Its statistical
  behaviour does not change, but every path into the search must be retested.
- **My recommendation:** a phase of its own.

**My recommendation for T8:** template, then QuestionR, then SurvAI_Expert if Kevin rules on its
gate; chaRt next; svysegment in its own phase. Building `stage` into the engine now costs about 15
lines and saves changing the engine again for svysegment.

## 7. Contract and smoke test changes

### tests/contract.R (shared)

- **Rule 4.** No tool file draws an Approve, Change something, Start over or Confirm button. This is
  the same search, on the labels.
- **Rule 6.** It changes in substance: "a gated field is not applied without Approve". It is driven
  through the strip's Approve.
- **Rule 13.** As in §3, pressing Approve where it pressed Confirm.
- **New rule 14: the approval is the analyst's.** Driven with a stub that sets the last required
  field:
  - one summary appears, from R, with no model call, holding each field's label and value, escaped;
  - a reply of any type, `chat_send("Approve")` and `chat_tell()` approve nothing;
  - Approve confirms each waiting gated proposal;
  - a later change, from the chat, a card or `field_clear()`, ends the approval, and on a field that
    holds the value in use stays;
  - an Approve pressed after a change and before the new summary is refused.
- **New rule 15: start over is R's.**
  - The header button and each of the start-over words bring R's question, with `chat_calls`
    unchanged.
  - Keep going changes nothing.
  - Start over:
    - empties every field and approval, and raises `restarts`;
    - logs it;
    - leaves no earlier message in the next prompt's LAST;
    - stops an earlier typed word from passing the verbatim check.
  - `chat_send("Start over")` alone resets nothing.
- **New rule 16: interview first.** The tool's tab, drawn with `interview` on, a key in force and
  the hand route closed, holds no field input (`in_<id>`, `use_<id>`) except for `own_box` fields.
  With no key, the "Fill in by hand" link comes before anything else on the tab.
- **For a tool with `interview` off,** rules 14 to 16 check only that it has no approval, strip or
  hand link. Rules 6 and 13 run the old Confirm path, under answer (a) in §2.

### template/tests/smoke.R

- Each new rule is broken on a sourced copy of the file, to show it fails:
  - an Approve that skips the shown-rows check;
  - a start over that leaves `chat_from`;
  - a card drawn outside `hand_route()`;
  - a reply that sets `state$approval`.
- With `interview` off, the T7 checks and the `fields_block()` text are identical to now.

### QuestionR/tests/smoke.R

- Run is disabled until Approve.
- Approve confirms `message`, and Run then sends exactly that text.
- An edit to the message after approval disables Run, and the next summary says "changed".
- The questionnaire box is on the tab with the hand route closed, and the brief cards are not.
- After a start over:
  - both results stay, `run_stale()` is TRUE for each, and the report holds them, marked stale;
  - the same brief typed again assembles the message again.
- Every reference prompt still reproduces character for character.

### The other tools

- With answer (a), their smoke tests run unchanged, with rule 1 on the new copies.

## 8. What changes on QuestionR's screen

- **The Questions tab, at first:**
  - one line, "The chat asks for what the work needs. Fill in by hand", with the link;
  - the questionnaire box, when the job is evaluate;
  - Run, disabled, with "Waits for your Approve in the chat";
  - no brief cards and no Confirm.
- **With no key:**
  - "The chat needs a key: paste one on Start here, or fill in by hand", with the link first;
  - the link opens the cards, which propose only;
  - the summary and Approve still appear in the chat, since they need no key.
- **The chat:**
  - a Start over button in its header;
  - the questions, one at a time;
  - "Paste the questions in the box on the Questions tab", pointing to the box;
  - then R's summary, with the message in full last, and Approve and Change something under it.
- **After Approve:** "Approved. Run is ready on the Questions tab." Run is enabled, and the log says
  "confirmed by Approve".
- **After a change:** Run is disabled for an ungated change or for the message, and a new summary
  reads "Changed since you approved: Target population, was Adults."
- **After a start over:**
  - every field is empty;
  - the review and the items stay, marked Stale;
  - the report button stays;
  - the chat asks the first question again.

## 9. Order of work and size

- **Commits:**
  1. template: engine, contract, smoke;
  2. copies to the four tools, with their smoke tests;
  3. QuestionR wiring and smoke;
  4. report.

  Further tools follow as Kevin decides.
- **Size:**
  - about 220 lines shared (fields.R +90, chat.R +110, css +20);
  - about 180 in the contract;
  - about 40 in QuestionR's own files;
  - plus the smoke checks.
- No live call, and no push or merge.

## Questions for the manager and Kevin

1. **Tools that have not moved:** keep their card Confirm, as (a) in §2, so they work unchanged
   until they move? I recommend yes.
2. **Which tools move in T8:** template and QuestionR for certain; SurvAI_Expert, chaRt and
   svysegment as §6 lays out?
3. **SurvAI_Expert's question:** stay gated, with one Approve per question, or ungated?
4. **The buttons in a strip under the conversation:** acceptable? They cannot go inside a message
   without a markup path that a tool could also use.
5. **`confirm_is_the_analysts` and `CHAT_FORMAT`:** reword them to name Approve, as §5 proposes?
