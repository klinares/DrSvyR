# Phase T8 plan: one summary for approval, and start over

A plan only; no code is written until the manager answers. Kevin's words: "For QuestionR the chat
should interview the user and fill in the fields. Once filled, it shows it to the user for an
approval. The tool chat should also be able to go back at any time to restart the process."

## 0. What exists today (the manager's reading, checked)

The manager's reading is right, with three details that shape the plan.

- QuestionR is on the shared engine. Every field but `message` is ungated, and `message` is gated
  with `holds = FALSE`. It is proposed by R (`by = "R"`, `assemble_message_field()`), once per
  brief, keyed on `state$message_key`. Run needs `field_value(state, "message")`, that is, the
  message confirmed.
- **Detail 1: a suggestion cannot be the Approve button.** A suggestion the chat offers is pressed
  through `update_chat_user_input(submit = TRUE)`, and `chat_send()` from a tool's own R goes the
  same way. The server cannot tell the two apart (contract rule 12 logs both as "suggestion"), so a
  tool could approve on its own. The Approve, Change something and Start over buttons must be real
  `actionButton()`s, drawn only in the shared files, as Confirm is.
- **Detail 2: the chat cannot hold a button.** Every message passes through `md_text()`, and the
  only markup is the suggestion list. So the buttons sit in a strip of the chat panel under the
  conversation, which R draws while a summary is current, not inside the message.
- **Detail 3: QuestionR keys the message on the brief.** After a start over, the same brief
  typed again would not be reassembled, because `message_key` would still hold it. The tool needs
  to hear that a start over happened; see §1.

## 1. The plan, file by file

### template/R/fields.R (shared): the approval and the reset, in R

- **`approval_rows(fields, state)`.** One row per field that applies, in `APP_FIELDS` order:
  - its label;
  - the value in use (`format_value()`), "not given" for an empty optional field, or
    "in use: X; waiting for your Approve: Y" when a proposal waits;
  - who set it, through `field_setter()` ("the chat", "you", or "R: why").
- **`approval_snapshot(fields, state)`.** The applied value of every field
  (`field_value()`) and every waiting proposal. This is the set an approval is of.
- **`approval_ready(fields, state)`.** TRUE when every required field that applies is either
  applied and not stale, or a gated proposal waiting. No other field may be stale.
- **`approval_holds(state, fields)`.** TRUE when `state$approval$snapshot` is identical to the
  snapshot now. Nothing is written when a field changes; the approval just stops holding.
  "Changing any field clears the approval" is therefore true by construction, for every path
  that writes a field: the chat, a card, R, or a clear.
- **`approval_changes(fields, state)`.** For each field whose value differs from the last
  approved snapshot: "was X". The next summary shows these lines.
- **`field_approve(state, fields)`.** The analyst's Approve:
  - refuses unless `approval_ready()` holds and the snapshot is the one the last summary showed
    (`state$approval_shown`);
  - confirms every waiting gated proposal with `field_confirm(by = "analyst")`, each logged
    "confirmed by Approve";
  - stores `state$approval = list(snapshot, time)`;
  - logs one entry, field "(approval)", label "Approval", event "approved".
- **`fields_restart(state, fields)`.** The confirmed start over:
  - `field_clear()` on every field that has a value, each logged "cleared: start over";
  - `state$approval <- NULL`;
  - `state$chat_from <- length(state$chat_log) + 1`;
  - `state$restarts` goes up by one, so a tool can reset what it keys on fields;
  - logs one "(start over)" entry.
- **`analyst_words()`.** Reads the chat log only from `state$chat_from`. After a start over,
  the verbatim check does not count words typed for the old interview. NULL `chat_from` means 1,
  as now.
- **The log.** Approval and start-over entries carry `label`, `value`, `by`, `gated = FALSE` and
  `event`, so `log_table()` takes them unchanged. When an approval stops holding, the next draw
  logs "approval no longer holds: <labels> changed", once per approval.

### template/R/chat.R (shared): the summary, the strip and the header control

- **`mod_chat_ui(id, restart = FALSE)`.** With `restart = TRUE`, a "Start over" button
  (`actionButton`, drawn here only) goes in the header beside "The interviewer". Under the
  shinychat box goes `uiOutput(ns("strip"))`, empty unless the strip below is drawn.
- **`mod_chat_server(..., approval = FALSE, restart = FALSE)`.** Both are off by default, so
  svysegment, SurvAI_Expert and chaRt behave byte for byte as now, and their references
  reproduce.
- **The summary, with approval on.** An observer posts it when `approval_ready()` holds, the
  approval does not, and this snapshot has not been shown yet (`state$approval_shown`):
  - it is R's message, through `chat_tell()` and so escaped, with a list line per row of
    `approval_rows()` and the lines of `approval_changes()` under "Changed since you approved";
  - the model is not called, and the model never writes it;
  - the strip then shows **Approve** and **Change something**, and stays only while that
    snapshot is current. A change in between removes the strip and posts a new summary, so an
    old Approve can never approve new values.
- **Approve.** `field_approve()`, then R's own line: "Approved. Run is ready." With no key, the
  summary and Approve still work, because neither needs the model.
- **Change something.** R, not the model, says: "Which field do you want to change?" It offers
  the labels of the fields that apply as suggestions and sets `state$chat_change <- TRUE`. The
  analyst's next message goes to the interviewer as usual. FIELDS then carries one more line,
  "CHANGE: the analyst wants to change a value; find which field from their message, and ask for
  its new value or set it." That message clears `chat_change`.
- **Start over.** Pressing the header button, or a message that matches `CHAT_RESTART_WORDS`,
  has R post "Start over? Every field and the approval are cleared; results stay on the page,
  marked stale." The strip then shows **Start over** and **Keep going**.
  - The words matched are, as whole words and case ignored: "start over", "start again",
    "restart", "go back to the beginning", "begin again".
  - A matching message is answered by R before `own()` and before the key check, and the model
    is not called.
  - Only the strip's button resets, so typing "yes" does not, and neither does `chat_send()`.
  - On Start over, R calls `fields_restart()`, says "Started over. <first field's ask>", and the
    interview resumes from `field_next()`.
- **`answer()`.** The LAST block is built from `state$chat_log[chat_from:]` only, so the model is
  sent nothing from before a start over. `state$chat_log` itself keeps everything, as the record.
- **`fields_block(fields, state, approval = FALSE)`.** With approval on, one line, and only
  when there is something to say: "APPROVAL: R has shown the analyst every value for approval;
  answer questions about them, do not restate them", or "APPROVAL: approved". Plus the CHANGE
  line above. With approval off, the block is unchanged byte for byte.
- **No new reply type.** None of the six types can approve, restart or clear. The new events are
  R's, driven by buttons and by R's word match.

### template/www/drsvyr.css (shared)

- A few rules for `.ws-chat-strip` and the header button, under `.ws-chat`.

### template/app.R, template/R/tool_template.R (the template as a tool)

- Turn both options on, so a new tool starts with them.
- The template's Run equivalent (its weighted count) needs `approval_holds()`.
- An observer of `state$restarts` resets anything the tool keys on fields; the template has
  nothing to reset.

### QuestionR (its own files only; the shared files are copies)

- **`app.R`.** `mod_chat_ui("chat", restart = TRUE)` and
  `mod_chat_server(..., approval = TRUE, restart = TRUE)`. `new_state()` gains
  `approval = NULL, approval_shown = NULL, chat_from = 1L, restarts = 0L`.
- **`R/tool_questionr.R`:**
  - Run's `ready` becomes `approval_holds(state, APP_FIELDS)`, which needs `message` confirmed,
    since Approve confirms it. The hint reads "Waits for your Approve in the chat." The
    observer's own check of `field_value(state, "message")` stays as a second guard.
  - `observeEvent(state$restarts, state$message_key <- NULL)`, so the same brief typed again is
    reassembled.
  - The lead line under the tab names Approve.
- **Results after a start over.** Nothing new is needed. `run_stale()` already compares
  `fields_form()` with each run's form, and with the fields cleared it fails, so the result is
  stale. The cards draw "stale", and `questionr_report()` still includes every run on the page,
  marked stale. Nothing done is lost.
- **`START_STEPS_TEXT[2]`.** "…give the brief, and approve the summary in the chat." It is still
  one sentence.

### Copies

- `chat.R`, `fields.R`, `drsvyr.css` and `tests/contract.R` are copied byte for byte to
  svysegment, QuestionR, SurvAI_Expert and chaRt, as rule 1 needs.
- With both options off, nothing changes in those three tools.
- chaRt keeps its own navbar and is otherwise out of scope; its `chart_chat_evidence()` calls
  `analyst_words()`, which reads from `chat_from` = 1, so it sees what it sees today.

## 2. The answer on Approve and `message`

**Yes, with one condition: the summary shows the message in full, as its last item.**

**For yes:**
- Approve is the analyst's own click on a button drawn only in the shared file, so the rule that
  no reply presses Confirm holds.
- A second Confirm for the same set is a step the analyst would take without reading again.
- `message` has `holds = FALSE`, so it has no value in use while it waits. Today the analyst
  would approve a set whose last item does nothing until a second press.

**The condition:**
- The gate on `message` exists so that the analyst reads what the model is told. Approving a
  text the summary only names would weaken it. So the summary shows the text whole; it is long
  in the chat, but that is what is being confirmed.
- The card keeps its own Confirm. Confirming there first, then approving, is the same set, and
  either order works.
- An edit to the message after approval is a proposal with `holds = FALSE`. It takes the message
  out of use, the snapshot changes, the approval stops holding and Run waits, and the next
  summary shows "What the model is told: changed".

**General form (every tool):** Approve confirms every gated proposal the summary shows, in full,
and nothing it does not show.

**What the contract test needs (new rule 14, below):**
- driven with a stub, Approve confirms each waiting gated proposal, each logged as confirmed by
  the analyst;
- no reply of any type, and no `chat_send()`, approves or confirms;
- the summary's text holds every waiting proposal's value as `format_value()` gives it, escaped.

## 3. Going back to one field

Today's `set` covers it, so nothing is cleared.
- "Change the population" goes to the interviewer, which asks for the new value or sets it from
  the message. For an ungated field it applies at once; for a gated one it proposes and, under
  T6, the old value stays in use until Confirm or Approve.
- The approval stops holding because the snapshot changed, and the next summary shows what
  changed.
- **Change something** only makes this explicit (R's question and the CHANGE line).
- Clearing the one field would lose the value in use and stale the fields that need it, for no
  gain.

The one case `set` cannot do is emptying an optional field ("drop the country"). That needs a
"clear" on the card, by hand. This is left for later: it is not asked for, and a model reply
that empties fields is a new power I would not add.

## 4. The methodologist's role: proposed reflex text for Kevin (not edits)

**The mechanics need no reflex change.** R writes the summary, R answers start over, and the
FIELDS lines tell the model where things stand. What follows is proposed text for
`interviewer.md`, which is shared. Kevin may edit it in the Claude project.
- It has no digits, as rule T5-7 in chaRt and SurvAI's smoke test require.
- Adding a reflex changes the system prompt in every tool on the engine. No smoke test pins the
  chat's system prompt (checked: the references are the tools' run prompts), so nothing has to
  be re-saved.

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
```

`my_assessment` is unchanged: it already gives a view with one alternative and leaves the choice
to the analyst. `questionr.md` needs nothing for T8.

## 5. Contract and smoke test changes

### tests/contract.R (shared)

- **Rule 4, extended.** No tool file draws an Approve, Change something or Start over button.
  This is the same search as for Confirm, on the labels.
- **New rule 14: the approval is the analyst's.** Run on a tool whose `app.R` passes
  `approval = TRUE`; for one that does not, the rule checks that `state$approval` is never set.
  Driven with a stub that sets the last required field:
  - one summary appears, from R, with no model call, holding every field's label and value
    escaped;
  - a reply of any type, and a `chat_send("Approve")`, approve nothing;
  - the strip's Approve approves and confirms each waiting gated proposal;
  - changing any field afterwards, through the chat, a card or `field_clear()`, makes
    `approval_holds()` FALSE;
  - an Approve pressed after a change, before the new summary, is refused.
- **New rule 15: start over is R's.** On a tool with `restart = TRUE`:
  - the header button and each of the start-over words bring R's confirm prompt, with
    `chat_calls` unchanged;
  - Keep going changes nothing;
  - Start over empties every field and the approval, raises `state$restarts`, and logs it;
  - the next prompt's LAST holds no earlier message;
  - an earlier typed word no longer passes the verbatim check;
  - `chat_send("Start over")` alone resets nothing.

### template/tests/smoke.R

- **Rules broken on purpose.** Each new rule is broken on a sourced copy of `chat.R` or
  `fields.R` to show it fails, as with every rule now:
  - an Approve that skips the snapshot check;
  - a start over that leaves `chat_from`;
  - an approval set by a reply.
- **Defaults off.** With both options off, the T7 default checks and the `fields_block()` text
  are identical to now.

### QuestionR/tests/smoke.R

- Run is disabled until Approve.
- Approve confirms `message`, and Run then sends exactly the confirmed text.
- Editing the message after approval disables Run, and the next summary says "changed".
- After a start over:
  - both results stay, `run_stale()` is TRUE for each, and the report holds them marked stale;
  - the same brief typed again reassembles the message.
- Every reference prompt still reproduces character for character. The run prompts do not
  change.

### Other tools

- Their smoke tests run unchanged, with rule 1 on the new copies.
- svysegment's full search runs as always.

## 6. What changes on QuestionR's screen

- **The chat header.** A "Start over" button beside "The interviewer".
- **When the brief is whole and the message assembled:** one message from R in the chat, listing
  each field with its value and who set it, then the message in full. Under the conversation, a
  strip with Approve and Change something.
- **After Approve:**
  - "Approved. Run is ready.";
  - the message card shows "Confirmed (set by R: assembled from the brief)", and the log says
    "confirmed by Approve";
  - Run is enabled.
- **Run before approval:** disabled, with "Waits for your Approve in the chat."
- **After a change:** Run is disabled again, and a new summary appears with "Changed since you
  approved: Target population, was Adults."
- **After a start over:**
  - every card is empty and open;
  - the review and the items stay on the page, marked Stale;
  - the report button stays;
  - the chat asks the first question again.

## 7. Risk to the T6 holds rule

There is none to what is in use; there is one to what Run may use.

- **What is in use.** The snapshot holds both the applied values and the waiting proposals. A
  new proposal over a confirmed value (`holds = TRUE`) leaves that value in use, as T6 rules, but
  the approval stops holding. So Run waits for a new Approve, even though the value in use is
  the approved one.
  - I chose this because "changing any field clears the approval" should include a change still
    waiting, and the next summary must show it.
  - The alternative, applied values only, would keep the approval through a waiting proposal,
    and Run would use the held value. That is closer to T6, but the analyst could Run while a
    change they asked for is still waiting.
  - It is Kevin's choice. QuestionR has no `holds = TRUE` field, so it does not meet this; the
    template's weight does.
- **`field_value()`, `field_set()` and `field_confirm()`.** Unchanged. Approve calls
  `field_confirm()` and nothing else on the fields, so contract rule 13 holds as it is.
- **`holds = FALSE` (`message`).** Its proposal takes it out of use, so the snapshot changes,
  the approval stops holding and Run waits. This is today's behaviour, now through the approval.

## 8. Size and order of work

- **Estimate:** about 160 lines shared, about 120 lines in the contract, and about 25 in
  QuestionR's own files, plus the smoke checks.
- **Commits:**
  1. template engine and contract;
  2. copies to the four tools;
  3. QuestionR wiring and its smoke checks;
  4. the report.
- No live call. No push or merge.

## Questions for the manager (and Kevin)

1. Approve confirms `message`, with the text shown in full in the summary: yes?
2. Does a waiting proposal on a `holds = TRUE` field end the approval (my choice), or only an
   applied change?
3. Do the buttons sit in a strip under the conversation? They cannot go inside a message without
   a markup path that a tool could also use.
4. Turn both options on in the template tool too?
