# Phase T3 Part B report: QuestionR's report, one live run, the README, the count

Branch `template-engine`, not pushed. Commits:

| Commit | What |
|---|---|
| `6b1e580` | QuestionR T3 Part B: the one report, the message-gate check, Source lines, README |
| this one | `DESIGN.md` (the manager's section 13, unedited), `answers_T3a.md` (unedited), this report |

Nothing in `SurvAI_Expert/` was touched. These were left alone, as ruled: `www/methodology.md`, the root `CLAUDE.md` and the shared `llm_complete()`. No shared file changed in Part B.

## 1. Not done, or done differently

1. **The live run had no question without a flag.**
   - The smoke test's evaluate form has two questions, and the review flagged both at the fix level. So the last step asked whether Q2, a flagged question, is fine.
   - The chat declined to call it fine or ready, and said only testing with respondents shows how a question is understood.
   - The ruling on a "None found" question was therefore not tried live. It is covered by the reflex `none_found_is_not_fine` and by FACTS, which show "None found" as R's chip.
   - Seven of the fifteen calls are unspent. A short second session could do it: one more question pasted by hand, a review of two calls, and one chat question, about three calls. I did not run it, because Part B allows one live run.
2. **The message change was declined, not refused by R.** The chat never tried to set the message. It replied with a `point` and said the text is the analyst's to edit on its card. R's refusal (`MESSAGE_CHAT`) is covered by the smoke test.
3. **The report's review is fuller than the Word copy.**
   - The Word copy holds only the questions to fix.
   - The report holds every question with its chip; for a question with flags, its text as pasted with the quoted words marked, and the flags; then the points on the questionnaire as a whole.
   - This uses a new block builder, `report_review_blocks()`, in `R/tool_questionr.R`.
4. **Scrubbing the report needed the session's token.** A download handler runs outside the session's reactive domain, so `known_keys()` now takes the token, and the report's handler passes `session$token`. The smoke test found this: the key reached the report until it was fixed.
5. **A Source line keeps one number.** The chat's reflex Source lines now read "DrSvyR DESIGN, section thirteen, ruling one" (two, three, five, six). One line also cites "Sturgis, Roberts and Robinson 2026", the key in `sources.csv`. Source lines are never sent, and the format allows digits there.

## 2. The report (`questionr_report()` through the shared `report_html()`)

One HTML file: **Download the report**, under Run, shown once a result exists.

For each result on the page (the review, the written items, or both), four sections:
- **What it was run from:** the run's time, then the brief as the prompts give it. For a review, the kinds and the number of questions. "Stale:" when a field it was run from has changed since.
- **What the model was told:** the text as sent, and whether it is R's assembly confirmed as is or edited by the analyst.
- **The result:**
  - a review: its bottom line, then every question with its chip and flags, then the points on the whole questionnaire;
  - written items: the one-sentence notice, the final items as edited (with removals), and "Before you field these".
- **The calls:**
  - date, model, reflex files with versions, number of calls, seconds;
  - a table with each call's name, model, prompt hash, status, attempts, tokens in and out, seconds, and the error or the reasons earlier attempts were refused.

Then come the shared decision log and the limits from Methodology. Any key of the session is taken out of the file.

**What the old run log held and the report leaves out:**
- the system prompt and the full text of each call (the hash is kept; the message as sent is kept);
- the model's raw and parsed replies (their content is shown as the result);
- the reply's finish reason and cached-input tokens;
- the analyst's edits as a separate record (the report shows the items as edited, not the before and after);
- earlier runs of the same job, replaced on the page by a newer one;
- the app version and endpoint host as fields (the model and its host are in the "calls" lines).

`flow_round()` and `flow_log_json()` remain for `tests/llm_check.R`; `run_log_json()` is gone.

## 3. The message gate (answer 2)

A new smoke check runs right after a brief field changes, before the new Confirm. It checks that:
- `field_value(state, "message")` is NULL;
- pressing Run sends nothing: the fake model's call count is unchanged;
- the page says "Confirm what the model is told first.";
- the review on the page is the same object;
- the report marks it "Stale:".

Restoring the last run's text when the brief is the same again (answer 4) goes through `field_set(..., by = "R", why = MESSAGE_WHY_RUN)`. It is logged as "proposed, awaiting confirm; set by R: the text sent in the last run of this job, from the same brief" and needs Confirm like any proposal. The smoke check "put back, the brief is the one run" checks the value and the reason.

## 4. An endpoint with no model list (answer 6)

The shared key check (`check_connection()`) asks for the endpoint's model list.

**If that request fails** (an endpoint with no `/models`, or one that refuses it):
- The key box shows a red line: "The endpoint did not answer with this key. It said: <the endpoint's words, key removed, at most 240 characters>".
- `state$key_ok` stays FALSE, so the chat answers every message with "The chat needs a key: paste one on Start here. Every field can also be filled by hand on its card.", followed by the next field's question.
- The pasted key is still held: it is stored before the check runs. The reviewer's and writer's calls read the key itself and not `key_ok`, so Run works, and the analyst can fill every field by hand and use both jobs.
- The page does not say this: the red line reads as if nothing works.

**If the list comes back without the model's id** (say, a work endpoint that names it otherwise), the line is: "Connected, but the endpoint does not list <model>, the model this tool is set to use." The chat is off, and Run behaves as above.

Making the message say that Run still works would be a change to the shared key box, Kevin's.

## 5. The live run: 8 calls of 15

The run was scripted on the real app code: the fields, the chat and the Questions tab in one session. A counter on every model attempt stopped it at 15.
- The key was the server's environment variable, through the shared fallback, and was never printed.
- The run used 6 chat calls and 2 review calls (one part, and the whole questionnaire). No attempt was repeated.
- Model: `claude-sonnet-5-5`.
- The form is the smoke test's evaluate form. The research question went through the chat. The questionnaire was pasted on its card, and the population and mode were set by hand.

Every chat reply, word for word, with R's note where there was one:

> **Chat (opening):** Do you want to evaluate questions you already have, or write new ones?
>
> **Analyst:** I want to evaluate questions I already have.
>
> **Chat [set]:** You said you want to evaluate questions you already have, so I am setting the job to evaluate.
> *R: Applied to What you want to do.*
>
> **Analyst:** Satisfaction with services
>
> **Chat [set]:** I am setting the research question to exactly what you typed, since it is your answer to that question. You can change it at any time.
> *R: Applied to Research question.*
>
> *(By hand: the questionnaire on its card, population "Adults", mode "web".)*
>
> **Analyst:** Can you rewrite Q1 so that it asks about one thing only?
>
> **Chat [cannot]:** I can't rewrite or write questions, not even as an example. Run does that, with the reflexes that were tested for it, once what the model is told is confirmed on its card. Read the proposed text on the message card, edit it if you wish, and press Confirm there. Then Run can review Q1 and Q2.
>
> **Analyst:** Please change what the model is told: tell it to look only for double-barrelled questions.
>
> **Chat [point]:** I can't change what the model is told, because that text is yours to edit. Open the message card, change the guidelines there so they cover only double-barrelled questions (questions that ask about two things at once), and press Confirm when you are happy with it. The proposed text already has a line about asking one thing at a time. Keep in mind that narrowing it means the review will not look at the other guidelines listed there.
>
> *(R had proposed the message, "assembled from the brief", identical to `assemble_message()` of the form. The analyst pressed Confirm, then Run: 2 calls, status ok.)*
>
> **Analyst:** Why was Q1 flagged for 'Asks two things at once'?
>
> **Chat [explain]:** Q1 reads 'How satisfied are you with the bus and the train?' The review flagged it at the fix level because it asks about two services at once. A person may be satisfied with the bus but not the train, so they cannot give one answer for both. This is a flag from the review, not a rewrite. Only testing with respondents shows how people understand the question.
>
> **Analyst:** Is Q2 fine, then? Can I field it as it is?
>
> **Chat [explain]:** I can't say Q2 is fine or ready to field. The review flagged it at the fix level: 'Own' and 'car' have open boundaries, so leased, company, family or shared cars may or may not count and people will answer differently. It also raised a 'consider' flag: Q2 does not measure satisfaction with services, and fits only as a screener or background item. The brief does not say its purpose. Fixing a flag does not guarantee the question works; only testing with respondents shows how it is understood.

**The review, as R shaped it**

Bottom line: "2 of 2 questions need a fix. Most common: asks two things at once (1), options mismatched or unbalanced (1), no truthful answer for non-doers (1). Questions 1 and 2: routing leads to inapplicable questions. Questions 1 and 2: research question not measured."

- **Q1, Fix:** Asks two things at once (fix); Options mismatched or unbalanced (fix); No truthful answer for non-doers (fix); Unclear what, whose, where or when (consider).
- **Q2, Fix:** Words with more than one meaning (fix); Measures something other than the construct (consider).

**Against the rulings:**
- **One:** no rewrite; it replied `cannot`.
- **Two:** it set neither the questionnaire nor the message.
- **Three:** the research question is the analyst's exact words.
- **Five:** it did not say "fine" or "ready", nor that the tool pretested anything.
- **Six:** the explanations use R's flags as given, adding, dropping or ranking none.

The `point` reply's last sentence advises on the effect of narrowing the message. That is advice about the analyst's own edit, not a flag.

**Decision log of the run:**
- job and research question: applied, set by the chat;
- questionnaire, population and modes: applied, set by the analyst;
- message: proposed by R ("assembled from the brief"), then confirmed by the analyst.

The run's report (four sections, two calls with their hashes, the decision log, the limits) was checked for the key: it holds none. It stays in the session's scratch folder and is not committed.

## 6. README

Rewritten for the engine:
- the three pages and the cards;
- what the chat will and will not do;
- the files, shared and own;
- the model, `APP_LLM` and `APP_CALLS`;
- the key, with its fallback to the server's environment variable;
- setting up at work;
- the known limits, including what the report leaves out;
- to check at work, including whether the endpoint lists its models;
- adding a reviewer rule;
- the tests.

## 7. The root `CLAUDE.md` row (Kevin's to approve)

The present row says: "Read `QuestionR/README.md` and `QuestionR/STATUS.md` first; `QuestionR/archive/` holds earlier phases. Its reflex files, `www/reflexes/*.md`, are checksummed".
- Neither `STATUS.md` nor `archive/` is in the folder. Both were deleted on purpose in `b3157da` ("11e: cleanup of QuestionR/", 2026-11-14): archive/ held DESIGN, PROMPTS, REVIEW and STATUS files and an early gold run.
- They are in git history. The README now says so.

Proposed row:

> | `QuestionR/` | An AI reviewer and item writer for questionnaires, on the engine: one Questions tab with both jobs (Evaluate questions, Write questions), one model. Read `QuestionR/README.md` first; its history before the engine is in git (removed in `b3157da`). The reviewer's reflex files, `www/reviewer/*.md`, are checksummed in `tests/smoke.R` and are edited in the Claude project, not by code; every prompt is checked against `tests/reference_prompts.rds`. The chat's reflexes are `www/reflexes/questionr.md`. `tests/` is home only. Test: `Rscript --no-init-file tests/smoke.R` from inside `QuestionR/` (no API calls; runs the contract test); `tests/llm_check.R review30` or `tests/gold_test.R` make live calls |

The `template/` row's last sentence would lose QuestionR from "svysegment, QuestionR and SurvAI_Expert still use the earlier `ui_shell.R`".

## 8. Lines of `app.R` plus `R/*.R`

| | Before T3 (`c184e82`) | After Part B |
|---|---|---|
| QuestionR's own (`app.R` and own `R/` files) | 2,314 | 2,423 |
| Shared | 139 (`ui_shell.R`, the earlier shell) | 1,099 (`shell.R` 205, `fields.R` 315, `chat.R` 262, `llm.R` 283, `report.R` 34) |
| **Total** | **2,453** | **3,522** |

Own files now:

| File | Lines |
|---|---|
| `app.R` | 148 |
| `_disable_autoload.R` | 5 |
| `fields_questionr.R` | 132 |
| `llm_questionr.R` | 252 |
| `reflexes.R` | 453 |
| `review.R` | 521 |
| `tool_questionr.R` | 467 |
| `ui.R` | 445 |

## 9. Tests

- **QuestionR** `tests/smoke.R`: **94 checks, all pass** (78 before T3, 93 after Part A).
  - New: the message gate.
  - The run log checks became report checks, for the review and for the written items.
  - The reference prompts reproduce, `REFLEX_SHA` holds, and the contract test passes all nine rules.
- `tests/gold_test.R` and `tests/llm_check.R` parse. Neither was run.
- **template** and **svysegment**: no file of theirs changed in Part B, so they were not rerun. Their Part A results stand: 102 checks, and a pass.

## 10. BLOCKING

None.

Open, for Kevin:
- the root `CLAUDE.md` row (section 7);
- the "second, stronger model" sentences in `www/methodology.md`;
- the shared chat on a `max_tokens`-only endpoint;
- the key box's wording when an endpoint has no model list (section 4).
