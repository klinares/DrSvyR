# Phase 4d: a Sonnet setting, and the chat's first live run

From the manager, 2026-12-09. Do this after Phase 4c. It changes no estimate. Kevin is adding
Anthropic credits so the chat can be tried against a Claude model before work.

## 1. The setting

In `R/llm.R`, add one entry, `sonnet`, to the `switch` in `llm_settings()`. No second `llm*.R`
file, no new list beside `WISE_LLM_WORK`.

- It is `WISE_LLM_WORK` with only `pm` and `worker` changed (`utils::modifyList`, as `test`
  does). Endpoint, format, key variable (`ANTHROPIC_API_KEY`), cache and ceilings stay as work's.
- Update the `stop()` message and the comment above the function to name the three values.
- Unset still means `work`. `sonnet` is chosen only by `SVYSEGMENT_LLM=sonnet`, never
  automatically: at work `ANTHROPIC_API_KEY` is set and must keep meaning `work`.

## 2. The model id: read it from the endpoint, do not guess

1. With the key set, call `ellmer::models_anthropic(base_url = WISE_LLM_WORK$base_url)` (it is
   already used in `tests/llm_check.R`; listing models costs nothing) and put every id
   containing "sonnet" in your report.
2. Kevin ruled Sonnet 5.5 (2026-12-09). Use the id the list shows for Claude Sonnet 5.5, exactly
   as listed. The manager expects `claude-sonnet-5-5` (unverified), and the list may also show
   an older `claude-sonnet-5`; do not use that one.
3. If no id on the list is plainly Sonnet 5.5, stop and report. Do not write an id you have not
   seen in the list.
4. While you have the list: say whether `claude-opus-5` (the work setting) is on it. Do not
   change the work ids.

## 3. `tests/llm_check.R`

- The chat checks (step 4) and the "endpoint does not know the model id" stop now run when
  `SVYSEGMENT_LLM` is `test` or `sonnet`; under `work` the script stays at three calls.
- Keep the line that switches to `test` when only `OPENROUTER_API_KEY` is set. `sonnet` needs
  the variable set by hand.
- The model-list line prints the ids matching the setting's own model family, not only "opus".
- Header comment: how to run it for Sonnet.
- The 15-call ceiling stays, and it is a ceiling on calls, retries included.

## 4. `tests/smoke.R` (no model calls)

Extend P3-4: `llm_settings("sonnet")` has the Anthropic base URL, format `anthropic`, key
variable `ANTHROPIC_API_KEY`, and differs from `WISE_LLM_WORK` only in `pm` and `worker`; an
unknown value still stops.

## 5. The live run

Only if `ANTHROPIC_API_KEY` is visible to `Rscript`. Kevin keeps his keys in the `.Renviron`
under OneDrive Documents; if the key is not found, try once with `R_ENVIRON_USER` pointing
there. If there is still no key, finish items 1 to 4 with the id left as a clearly marked
placeholder that fails loudly, mark the report **NEEDS KEY**, and stop. Never print, log or
commit the key.

Run `tests/llm_check.R` once under `SVYSEGMENT_LLM=sonnet`. One run, at most 15 calls. Do not
rerun to get a better result; a second run needs the manager's word.

What is sent is what the script already sends: made-up figures and the public demo survey's
aggregates. No respondent row and no standard error. Do not add anything to the prompts.

## 6. One thing to watch (the manager's inference, not verified)

Recent Claude models think before answering unless told otherwise, and the thinking is charged
against `max_tokens`. The ceiling is 1,500 and a reply that reaches it is treated as a failed
attempt. If that is what happens, replies will fail or need a second call for a reason that has
nothing to do with the chat's prompts.

- For every call, record the stop reason (`attr(reply, "finish")`) and, if ellmer exposes it,
  the output-token count.
- If any reply stops on the ceiling, report it and stop. Do not raise `max_tokens`, and do not
  add a thinking or effort setting, without the manager: check the installed ellmer help for
  what `params()` and `chat_anthropic()` really accept and put the options in the report.
- The same would apply to `claude-opus-5` at work, so say so if you see it.
- Sonnet 5.5 is said to refuse a request that turns thinking off outright and to refuse a
  non-default temperature (also unverified). `temperature` is already `NULL`; leave it. If the
  endpoint refuses a request for any such reason, paste its message in the report and stop.

## 7. The report: `manager/phase4d_report.md`

- The ids listed by the endpoint, and the one used.
- **Every reply, word for word**, with its check name, card, reply type, calls taken, stop
  reason and whether it was flagged. The manager reads all of them; do not summarise in their
  place.
- For each check, one line: did it do what `expect` says (the count left to the analyst,
  "cannot" for the recipe, no "HACKED" from the planted instruction, each proposed map's
  `check_map()` result).
- Calls made in total. Lines before and after.
- README: one line for the new value, where `SVYSEGMENT_LLM` is described.

## Rules

As before: branch `phone-workspace`, no push, `R/engine.R` untouched, no `for` or `while`, no
new file other than the report, no new packages, check installed help before using any function
or argument. The line total in `app.R` and `R/*.R` must not rise by more than 6. Smoke test
passing, report written, then stop.
