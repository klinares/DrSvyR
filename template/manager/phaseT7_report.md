# Phase T7 report: chaRt's interviewer states only confirmed values

**BLOCKING.** chaRt's own files cannot reach the engine's number check, so nothing is built. No code or test changed in any tool.

## What the engine does now

- The number check is in the shared `chat_problems()` in `R/chat.R`: `unknown_numbers(reply text, evidence)`. A failure returns "These numbers are not in FIELDS or FACTS: …".
- `chat_reply()` sends a failed reply back once, naming the fault, then turns a second failure into "No usable reply: …". That is the path the prompt says to use.
- The evidence is built inside `mod_chat_server()`'s `answer()`, and a tool cannot change it:

  ```r
  chat_reply(prompt, paste(system, ftxt, ftext, last, msg), fields, state, ask, system)
  ```

  It is the system prompt, the FIELDS block, the FACTS, the last messages and the analyst's message.
- The module takes `id, state, fields, facts, ask, max_exchanges, own`. None of them changes the evidence without also changing the prompt:
  - **`facts`** goes into both the prompt and the evidence. Taking the counts out of FACTS would change the prompt, which the phase forbids.
  - **`ask`** wraps the model call:
    - a wrapper that raises an error takes the engine's error path (no retry, straight to "No usable reply"), not the number-check path;
    - a wrapper that retries for itself would be a new path;
    - passing `ask` also turns off `needs_key`, so with no key chaRt would stop showing `CHAT_NEEDS_KEY`.
  - **`own`** could answer every message itself by calling `chat_reply()` with chaRt's own evidence. But it would have to copy all of `answer()`: `field_set` and its notes, point, draft, `chat_calls`, `chat_last`. The replies would also be logged as `who = "tool"` and drawn with `chat_tell_markdown()` rather than `chat_markdown()`. That is a second interviewer path.

The phase allows no shared-file change, so per point 2 I stopped here.

## What would unblock it

One optional argument on the shared `mod_chat_server()`, for example `evidence = NULL`:
- When it is NULL, the evidence is what it is now, so no other tool changes.
- When it is a function of `state`, the check reads its result instead.

chaRt would pass the confirmed values: `field_value()` of `file`, `missing_codes`, `as_numbers` and `row_unit`, joined as text. `chat_problems()` and `chat_reply()` stay as they are, with the same retry and the same "No usable reply". To keep the fault true, the sent-back text could then read "These numbers are not confirmed values: …".

This answers point 4: the check belongs in the shared engine, as an optional per-tool setting. It is about six lines in `template/R/chat.R`, plus a contract-test or template smoke check that the default evidence is unchanged.

## Questions for Kevin, before it is built

Taken literally, the ruling also refuses some replies that only repeat values the analyst is working with:

1. **The value being proposed.** If the analyst types "-99 means missing", a `set` reply whose text says "I'll propose -99 as a missing code" fails, because -99 is not confirmed yet. After the retry the field becomes "could not fill this". The value itself (`obj$value`) is not checked; only the text is.
2. **The analyst's own message.** Repeating a number the analyst just typed would fail.
3. **Proposals waiting in FIELDS.** A value proposed but not confirmed would not pass either.

Each is a number that is not "a figure about the data" from FACTS. Kevin may want the analyst's message and the value being proposed to pass, and only FACTS refused. That needs his call.

## What did not change

- No estimate, prompt, request or shared file; no new package.
- `chaRt/R/`, `chaRt/tests/` and `chaRt/STATUS.md` are untouched, so no smoke test was rerun.
- No live call.
- The Sonnet 5.5 prices in chaRt's home profile are as they were.

# Part B: built (Kevin's ruling "Yours, not R's facts", `answers_T7.md`)

The engine argument is built in the template, copied to the four tools byte for byte, and chaRt passes its own evidence function. All five smoke tests pass and every saved reference reproduces. There was no live call.

## The rule, in chaRt

A number in an interviewer reply passes only if it is:
- a field's value in use;
- a value proposed and waiting for Confirm;
- or a number in something the analyst typed in the chat.

A figure that is only in FACTS, the system prompt or the file fails. chaRt's own turn (charts, headlines) is not routed through the interviewer, so its checks are unchanged.

## The engine (`template/R/chat.R`, shared)

- **`mod_chat_server(..., evidence = NULL)`.**
  - With NULL, the evidence is built as before: system prompt, FIELDS, FACTS, last messages and the message.
  - With a function, `evidence(state)` returns the values a reply's numbers may be. They are joined as text, and the check uses them in place of all of those.
  - The prompt is built the same way in both cases, and is sent unchanged.
- **The fault sent back** comes from a new argument, `unknown`, on `chat_problems()` and `chat_reply()`. Its default is `CHAT_UNKNOWN_NUMBERS`, the old text "These numbers are not in FIELDS or FACTS: ", so the default case is byte for byte as before.
  - With an evidence function the fault reads `CHAT_UNKNOWN_OWN`: "These numbers are not values the analyst typed, confirmed or has waiting for Confirm: ".
  - The old words would tell the model a FACTS figure is not in FACTS, when it is.
  - The retry (once, naming the fault) and "No usable reply" are the same code; there is no new path.
- **Template smoke test**, four new checks (136 to 140):
  - with evidence NULL, a count from FACTS and a number the analyst typed pass, and 999 is refused with the old fault;
  - that same check fails on a copy of `chat.R` whose default evidence leaves FACTS out, so the check can fail;
  - with an evidence function, a FACTS-only count is sent back once with the new fault, then becomes "No usable reply";
  - a number the function returns passes.

## chaRt

- **`chart_chat_evidence(state)`** is in `R/fields_chart.R` and has 10 lines. For each field it takes `field_value()` (the value in use), plus the slot's value when its status is "proposed". It adds `analyst_words(state)`, the messages logged as the analyst's ("you"; a pressed suggestion is not).
- **`app.R`** passes `evidence = chart_chat_evidence`.
- **Smoke test, new checks T7-1 to T7-4.** The chat is driven as `app.R` wires it, with a stub model, on `orders.csv` with the file confirmed. (The T7-A1 to T7-C3 checks already in this file are chaRt's own from an earlier phase.)
  - **T7-1:** "order_id has 3000 distinct values", with nothing numeric typed, fails. It is retried once, with the new fault in the retry prompt, then becomes "No usable reply". With the default evidence the same reply passes, and the first prompt is identical either way.
  - **T7-2:** "I'll propose -99" after the analyst typed "-99 means missing" passes, and -99 is proposed, not applied.
  - **T7-3:** a reply stating a confirmed missing code (-99) passes.
  - **T7-4:** a reply naming a value waiting for Confirm (-98) passes.
- **One existing check changed:** T5-5 matches the `mod_chat_server(...)` line of `app.R` word for word, so it now includes `, evidence = chart_chat_evidence`.

## What the ruling now refuses, for Kevin to know

- **R's offered codes.** R's own offers of codes for missing ("R flagged these cells as values that may mean missing: '-99'") are in FACTS only. The interviewer can no longer name an offered code until the analyst types it or it is proposed. The card still shows R's offers.
- **The field's ask.** If the interviewer repeats the field's ask in its own reply ("such as -99"), the reply is refused. The opening question is R's own, `say()` of the ask, and is not checked.

## Checks

| Run | Result |
|---|---|
| template | 140 ok, "All checks passed." |
| svysegment | exit 0; "1. documented … identical to the reference", P2-2 "reference reproduced", P4c-2 and T2a-6 (thirteen rules) pass; full search 153.4 s |
| QuestionR | 94 ok; every reference prompt reproduced character for character |
| SurvAI_Expert | 103 ok, "All checks passed."; the requests are the references, the public profile included |
| chaRt fast | "[fast] 695 of 695 checks passed." (`tests/reference.rds` reproduced, T5-2) |
| chaRt heavy | "[heavy] 35 of 35 checks passed." |

## Lines

- **Shared files:** 1,251 lines in every tool, up from 1,236 (`chat.R` 339 to 354).
- **chaRt's own code:** 14,968, up from 14,958.
- **The other tools' own code:** unchanged.

## What did not change

No estimate, prompt or request changed. No new package, and no new file outside `template/manager/`. Nothing is pushed or merged.
