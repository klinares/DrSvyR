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
