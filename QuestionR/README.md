# QuestionR

<img src="../images/QuestionR.png" alt="QuestionR: a draft survey question marked up as leading and double-barrelled" width="100%">

What goes to work is `app.R`, `R/` and `www/` without the PDFs in `www/reflex_materials/`.

A Shiny app that puts a language model in the role of an expert reviewer and item writer for a
public opinion analyst. It works on one part of Total Survey Error: measurement error that comes
from the questionnaire itself (wording, response options, order). It is one of the DrSvyR tools
and runs on their shared engine (`template/`): three pages, a chat docked on the right that
interviews the analyst and fills the fields, R's summary in the chat with one **Approve**, and
one report.
**It is not a pretest.**

## The pages

- **Start here.** What the tool does, three steps, and the key box.
- **Questions.** Both jobs. The chat interviews for the brief; only the questionnaire box is on
  the tab, and the other cards are behind **Fill in by hand** (first, with no key):
  1. *What you want to do*: evaluate questions you have, or write new ones.
  2. *The brief*: the research question, population, country, survey mode; for Evaluate, the
     kinds of question in the questionnaire; for Write, the kind of item, the construct, the
     number of items (1 to 10) and, for behavioral items, the reference period.
  3. *The questionnaire* (Evaluate only): pasted in its box on the tab by the analyst. R says
     how many questions it found.
  4. *What the model is told*: R assembles it from the brief once the brief is whole. The
     analyst may edit it on its card.

  When the brief is whole, R posts its summary in the chat: each value, who set it, the
  questionnaire as "N questions; the first: ...", and last what the model is told, in full.
  **Approve**, under the conversation, confirms it, and **Run** is enabled only while that
  approval holds: any later change ends it and R shows a new summary. **Start over**, in the
  chat's header, clears every field and approval; results already shown stay, marked stale, and
  stay in the report.

  Below the cards: the review (a bottom line, then one row per question with a chip: Fix,
  Consider, None found) and the written items (the final questions, editable, with what the
  editor changed behind Details). Both can be on the page. A result whose brief has changed since
  is marked stale, not removed. Each has **Copy for Word**, and **Download the report** gives one
  file with every result on the page.
- **Methodology.** What the tool is, the error it addresses, how it was tested, the frameworks,
  an example, the limits, the reflexes in force and the sources.

The chat asks for the fields, explains the review and points to the questionnaire box. It does not review,
rewrite or write a question, never sets the questionnaire or what the model is told, sets the
research question and the construct only in the analyst's own words, and never calls a question
fine or the tool a pretest. Every field can also be filled by hand, and that route ends in the
same summary and the same Approve.

## What is in this folder

| Path | What it is |
|---|---|
| `app.R` | The settings, the packages check, the state, the layout and the server |
| `R/shell.R`, `R/fields.R`, `R/chat.R`, `R/llm.R`, `R/report.R` | **Shared** with every DrSvyR tool, the same bytes as `template/`: the pages, the field engine, the chat, the endpoint (`APP_LLM`) and key box, the report. Never edit them here: change `template/` and copy |
| `R/fields_questionr.R` | The fields, their checks (parts of `clean_form()`), Start here's text, `fields_form()` |
| `R/tool_questionr.R` | The Questions tab, R's assembly of the message, the chat's facts, the report, Methodology |
| `R/llm_questionr.R` | The reviewer's and writer's calls: several in flight, ceilings per call, three tries, key scrubbing |
| `R/reflexes.R` | Reads the reviewer's reflex files and builds every prompt |
| `R/review.R` | Checks replies, splits a questionnaire, builds the bottom line, runs a review or a Write run |
| `R/ui.R` | What a result is made of and how it is drawn, and Copy for Word |
| `www/reviewer/` | The reviewer's and writer's reflex files, checksummed in `tests/smoke.R`. `www/reviewer/README.md` has the format |
| `www/reflexes/` | The chat's reflexes: `interviewer.md` (shared) and `questionr.md` |
| `www/drsvyr.css`, `www/questionr.css` | The shared styles, and QuestionR's own (scoped to its tab) |
| `www/methodology.md`, `www/gold_summary.md`, `www/*.svg` | The Methodology page (its test paragraph is written by `tests/gold_test.R`), and its figures |
| `www/reflex_materials/` | The materials the reflexes were drawn from: the PDFs (not deployed), a markdown copy of each (deployed, linked from Methodology) and `sources.csv` |
| `www/logo/` | The office logo, if you add one |
| `tests/` | The tests, at home. Not deployed |

## Install and run

```r
install.packages(c("shiny", "bslib", "purrr", "stringr", "digest", "ellmer", "httr2", "jsonlite",
                   "later", "promises", "rlang", "S7", "shinychat", "tibble"))
shiny::runApp("QuestionR")
```

Built and tested with ellmer 0.4.2; the app stops at start-up, naming anything missing.

## The model and the key

The endpoint and the model are `APP_LLM` in the shared `R/llm.R`: `claude-sonnet-5-5` on
Anthropic's API, for the reviewer, the writer and the chat. One model drafts and edits. The
profiles (`APP_PROFILES`, `APP_DEFAULT_PROFILE`), the environment variable `QUESTIONR_PROFILE` and
the setting for a second drafting model are gone.

In `app.R`, section 1: the logo, the size limits, and `APP_CALLS`,
two settings only the reviewer's and writer's calls read: `reasoning_effort` and
`max_tokens_name` (`"max_tokens"` for an endpoint that wants the older name for the reply limit).
The chat does not read `max_tokens_name`.

The key is pasted into the box on Start here and checked by asking the endpoint for its list of
models (no prompt is sent). It is held for that session only, in the R process's memory: never
saved, and never written into the page, the Word copy or the report. When no key is pasted, the
shared key box uses the server's environment variable `ANTHROPIC_API_KEY` (`APP_LLM$key_var`), if
it is set.

At work the limit is the number of calls (300 every 4 hours): a review of 30 questions is 5
calls, a Write run 2, each chat answer 1, and a failed reply is tried up to 3 times.

## Setting up at work

1. Copy the `QuestionR/` folder. `tests/` can be left behind.
2. The endpoint is `APP_LLM` in `R/llm.R`, a shared file: change it in `template/` and copy it to
   every tool (`template/README.md`). An endpoint that wants the older name for the reply limit
   takes `max_tokens_name = "max_tokens"` in `APP_CALLS`, in `app.R`.
3. Set `APP_LOGO` and `APP_OFFICE` in `app.R`.
4. Start the app, paste the key and press **Use this key and check it**.
5. Rehearse: one short review and one Write questions run, paste each into Word, and download
   the report.

| You see | Probably | What to change |
|---|---|---|
| "No key yet" | No key pasted, none on the server | Paste the key |
| "The call to ... failed" | The address is not reachable | `base_url`; the network |
| "refused the request ... (HTTP 401)" or "403" | The key is wrong or not allowed this model | The key |
| "refused the request ... (HTTP 404)" | The model id or the address is wrong | `model`, `base_url` |
| "refused the request ... (HTTP 400)" about a parameter | The endpoint rejects the name of the reply limit | `max_tokens_name = "max_tokens"` |
| "refused the request ... (HTTP 429)" | Rate limit; the app tries again | Wait |
| "reached the token limit" | The reply was longer than the app allows | Fewer items; fewer questions |

## Posit Connect

Publish with `rsconnect::deployApp("QuestionR", appName = "QuestionR")`; `.rscignore` keeps
`tests/` and this README out, and `www/reflex_materials/.rscignore` the PDFs. A review sends its
parts four at a time inside the one R process, which is busy until they finish.

## Known limits

- It is not a pretest. Every flag and rewrite is a model's reading against written criteria, and
  a methodologist decides which flags need a revision.
- Flags vary from run to run. On the 27 gold items (20 with a known fault, 7 controls), the last
  run gave 3.0 fix flags per flawed item and 0.29 per control item (one control item had two), and
  about 2 points to consider per control item.
- A review is 8 questions a call, four calls at a time, then one call on the whole questionnaire
  (30 questions: 5 calls, about 2 minutes). A question's own call sees only its part; the call on
  the whole sees every question, for routing, order and scales.
- A reply that is not what was asked for (no JSON, a check not sent, a summary over 45 words, a fix
  flag with no rewrite) is tried again, up to 3 attempts; a session stops after 10 repeat
  attempts. The reason for each refused attempt is in the report's table of calls.
- A flag whose quoted words are not in the question is shown with "quote not found in your text",
  never dropped.
- Text in square brackets or capitals addressed to the programmer is not reviewed as wording; the
  model returns it under Details.
- The reply ceilings (in `R/llm_questionr.R`) leave room for the model's reasoning: 24,000 tokens
  for a part, 8,000 for the whole, 16,000 for a draft and 24,000 for an edit.
- The report holds the results on the page, each with the brief and message it was run from and
  its calls (model, prompt hash, tokens, seconds, refused attempts). It does not hold the system
  prompts, the full text of each call or the model's raw replies, and a result replaced by a new
  run of its job is not in it.

## To check at work

- `APP_LLM`: the endpoint's `base_url`, its id for Sonnet 5.5, and whether it wants
  `max_tokens_name = "max_tokens"` (the chat would then fail; see the T3 report).
- Whether the endpoint answers a request for its list of models, which the key check uses.
- The call budget: 300 calls every 4 hours.
- Posit Connect: its time limits against the longest call (a part can take a minute or more), and
  whether the server reaches the endpoint.
- Copy for Word in a real browser at work, with and without "Include details", pasted into Word.

## Adding a reviewer rule

Add a `### id` block to a file in `www/reviewer/` with its `When`, `Say` and, if wanted, `Never`,
`Check`, `Label`, `Applies` and `Source` lines (`www/reviewer/README.md`). A rule with a `Check`
line is on the checklist a review cites. The files are checksummed in `tests/smoke.R`, so a change
there is deliberate and changes the prompts; the Methodology page lists them as they are.

The chat's own rules are `www/reflexes/questionr.md`, in the shared format with no digits.

## At home: the tests

From inside `QuestionR/`, with no model calls: `Rscript --no-init-file tests/smoke.R`. It rebuilds
every prompt and compares it with `tests/reference_prompts.rds` (saved before T3), checks the
reflex checksums, and runs the DrSvyR contract test (`tests/contract.R`, shared).

`tests/llm_check.R review30` (with an optional model id) makes real calls; it does nothing until
review30 is named.

`tests/gold_test.R` is the 20-question test, at home or at work: it reviews the 27 test questions
(27 calls), asks the model in a separate chat which flag matches which planted fault (20 calls),
and writes `www/gold_summary.md` (the paragraph on the Methodology page) and a `summary.md` in a
new folder in `tests/gold_runs/`. To correct the matching by hand: edit `match` in that folder's
`matches.csv`, put a name in `checked_by`, set `RUN_REVIEWS` and `RUN_MATCHING` to `FALSE` and run
it again; it rebuilds both files with no calls.

The history of QuestionR before the engine (phases 1 to 11, the earlier STATUS and DESIGN) was
removed from the folder in commit `b3157da` and is in git.
