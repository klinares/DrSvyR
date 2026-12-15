# Phase A2: agentic search with a JSON loop

Date: 2026-12-15. Branch `survai-memory-store`. No paid call was made: every model reply in this phase
was recorded.

## Result

Agent mode is built and off by default. With `RETRIEVAL_MODE <- "agent"` in `app.R`, a manager model
chooses the searches one at a time and the adviser answers from everything they found. With `"hybrid"`,
the default, the app makes the same calls as before.

Whether agent mode gives better answers is not known. That is Phase A3.

## How it works

1. The plan runs as before (one worker call).
2. The manager replies with one JSON object: a search (passages, formulas or code, with a query), or answer.
3. R checks the reply, runs the search in memory, and shows the manager short extracts of the results.
4. Steps 2 and 3 repeat until the manager answers or a limit is reached.
5. The adviser writes the answer from everything gathered. The citation check is unchanged.

| Limit | Value | Note |
|---|---|---|
| `AGENT_MAX_SEARCHES` | 4 | |
| `AGENT_MAX_SECONDS` | 120 | For the loop. A search that starts just before the end can run about 47 seconds over (read from the code, not measured) |
| `AGENT_MAX_USD` | 0.10 | Cannot work while a profile's prices are NA, as at work |
| `AGENT_MAX_TOKENS` | 60,000 | The manager's own tokens. This is the cost limit at work |

- An invalid reply or a repeated search is asked for once more. A second one ends the loop.
- When the loop ends early, what was gathered is kept. When nothing was gathered, the usual search runs.
- A reply can cause only a library search. Document text reaches the manager between markers with a
  random token, and lines that imitate a marker are removed.

## What changed

| File | Change |
|---|---|
| `R/agent.R` (new) | The loop, its limits and the check of the manager's replies |
| `www/pipeline/manager.md` (new) | What the manager is told. No existing instruction file was edited |
| `app.R` | A `manager` role in each profile, the four limits. Work ids are placeholders |
| `R/pipeline.R` | The `manager` kind of call, `ask()` chooses the mode, `gather()` split so both modes share its second half |
| `R/retrieve.R` | Mode "agent" searches as "hybrid" |
| `R/ui.R`, `R/tool_survai.R`, `R/fields_survai.R` | "Searching: ..." progress, "up to 14 model calls", call counting |
| `tests/smoke.R`, `tests/no_duckdb.R` | The new checks |
| `WORK_GUIDE.md`, `README.md` | Four roles, agent mode, its limits |

## Choices made in this phase

- Each search uses only the manager's query. The original question is not added, because its weight in the
  fusion would make every search return much the same results.
- Passages searches are reranked; formulas and code searches are not.
- A search returns 6 passages, 4 formulas or 3 code blocks. Two passages per document holds within a
  search, not across searches.
- The call limits are checked against the most a question can make, 14. The calls really made are counted
  afterwards, or 14 when the question fails.

## Calls per question

Default mode: 3. Agent mode: at most 14 (plan 1, manager 8, rerank 4, answer 1). If the plan's own JSON has
to be asked for again there is one more call, which is not counted, in either mode, as before. Two searches
with no bad reply, one of them for passages, make 6.

## Faults found in review and fixed

1. Automatic retries could stretch the 120 seconds to several minutes. In the loop each call is made once.
2. Formula results showed the manager a name and `TRUE`, not the symbols and conditions.
3. Paragraphs containing phrases such as "end results" were hidden from the manager.
4. The reason for a fallback to keyword search was lost.

## Tests on the final code

- `tests/smoke.R`: 192 checks, all passed. They include a normal loop, bad JSON, a repeated query, every
  limit, failed calls, and a document with injected instructions. In that test a manager that obeyed the
  instructions was refused, and nothing but the one search ran.
- `tests/no_duckdb.R`: passed for both stores, now with a question in agent mode.
- `tests/parity.R check` and `memory`: same results as in A1.
- The real app in a browser, public profile, recorded replies: both searches appeared in the progress bar as
  they ran, HTML in a query stayed plain text, the answer showed its library formula, and 6 calls were counted.

## Not verified

- No live model has run the loop. How often a real manager returns bad JSON or searches poorly is unknown.
- The work profile: its ids are placeholders, and Gemma 4 has not been tried in any role.
- The time a real answer takes.

## Open points

1. The exact work model ids, from the endpoint's own list.
2. At work the worker model also runs the plan and the docked chat, so both move to Gemma 4.
3. If agent mode is switched on, `www/methodology.md` needs changes: it says each question uses three calls
   and that the plan's searches are run. `www/reflexes/survai.md` lists the models without the manager.
   Neither was edited.
4. From A1: whether the work build machine can install `duckdb`.

## Next: Phase A3 (paid, ask first)

Compare the two modes on the gold questions, and the rerank with Gemma 4 against the current worker. The
cost estimate comes first, and nothing runs before Kevin's yes. `tests/eval.R` and `tests/live_check.R` do
not know agent mode yet.
