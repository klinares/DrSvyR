# QuestionR

<img src="../../images/QuestionR.png" alt="QuestionR: a draft survey question marked up as leading and double-barrelled" width="100%">

What goes to work is `app.R`, `R/` and `www/` (with `www/skills/` and `www/roles/`).

A Shiny app that puts a language model in the role of an expert reviewer and item writer for a
public opinion analyst. The work is done by a team of two roles: a postdoc does the first pass and a
faculty reviewer checks it. It works on one part of Total Survey Error: measurement error that comes
from the questionnaire itself (wording, response options, order). It is one of the DrSvyR tools
and runs on their shared engine (`template/`): three pages, a chat docked on the right that
interviews the analyst and fills the fields, the tool's summary in the chat with one **Approve**, and
one report.
**It is not a pretest.**

## The pages

- **Start here.** What the tool does, three steps, and the key box.
- **Questions.** Both jobs. The chat interviews for the brief; only the questionnaire box is on
  the tab, and the other cards are behind **Fill in by hand** (first, with no key):
  1. *What you want to do*: evaluate questions you have, or write new ones.
  2. *The brief*: the research question; for Evaluate, the kinds of question in the
     questionnaire; for Write, the kind of item, the construct and the number of items (1 to 10);
     then population, country and survey mode (the analyst may answer "not known", or "not decided"
     for the mode) and, for behavioral items, the reference period.
  3. *The questionnaire* (Evaluate only): pasted in its box on the tab by the analyst. The tool
     says how many questions it found.
  4. *The full request*: the tool writes it from the brief once every value it asks for is filled.
     The analyst may edit it on its card.

  When the brief is whole, the tool posts its summary in the chat: each value, the
  questionnaire as "N questions; the first: ...", and last a sentence saying where the full
  request is, not its text. **Approve**, under the conversation, confirms it, and says where
  things stand: nothing is written or reviewed until **Run** is pressed, and a button in the chat
  opens the Questions tab. **Run** is enabled only while that approval holds: any later change
  ends it and a new summary says what was added, changed or removed. **Start over**, in the
  chat's header, clears every field and approval; results already shown stay, marked stale, and
  stay in the report.

  Below the cards: the review (a bottom line, then one row per question with a chip: Fix,
  Consider, None found) and the written items (the final questions, editable, with what the
  faculty reviewer changed behind Details). Both can be on the page. Each says how the faculty
  reviewer's look ended, and shows each objection that still stands beside its question or item. A result whose brief has changed since
  is marked stale, not removed. Each has **Copy for Word**, and **Download the report** gives one
  file with every result on the page.
- **Methodology.** What the tool is, the error it addresses, how it was tested, the frameworks,
  an example, the limits, the reflexes in force and the sources.

The chat asks for the fields, explains the review and points to the questionnaire box. It does not review,
rewrite or write a question, never sets the questionnaire or the full request, sets the
research question and the construct only in the analyst's own words, and never calls a question
fine or the tool a pretest. Every field can also be filled by hand, and that route ends in the
same summary and the same Approve.

## The team

A review or a set of new items is made by two roles, each an `ellmer` chat with one tool, btw's
`btw_tool_skill`. The role files are `www/roles/postdoc.md` and `faculty.md`.

| | Postdoc | Faculty reviewer |
|---|---|---|
| Evaluate | reviews each part of the questionnaire, and the whole, in a chat each, four side by side | checks every flag and rewrite: a flag that does not hold, a fault missed, a wrong level, a bad rewrite |
| Write | drafts the items | edits the draft into the final items, or sends it back with objections |

The faculty reviewer may send work back once. Only what it objected to is redone, and it looks at
that once more. The page then says agreed, agreed after one revision, does not agree (with each
objection beside its question or item), or that it gave no verdict, which is not an approval.
Agreement is about the review or the edit, never a finding that a question is sound.

The tool reads and checks every reply. A refused reply gets the reason back in the same chat, up to
3 replies a turn; a session stops after 10 repeats. A chat that goes on asking for skills is stopped
after 8 requests for one message.

Each skill, `www/skills/<name>/SKILL.md`, is the one home of its rules: there is no second copy and
no script to run after a change. When the app starts it writes what a role loads of each skill (the
rules as one line each, with no Check, Label, Applies or Source line and no comment) to a temporary
folder, and btw reads the skills from there.

## What is in this folder

| Path | What it is |
|---|---|
| `app.R` | The settings, the packages check, the state, the layout and the server |
| `R/shell.R`, `R/fields.R`, `R/chat.R`, `R/llm.R`, `R/report.R` | **Shared** with every DrSvyR tool, the same bytes as `template/`: the pages, the field engine, the chat, the endpoint (`APP_LLM`) and key box, the report. Never edit them here: change `template/` and copy |
| `R/fields_questionr.R` | The fields, their checks (parts of `clean_form()`), Start here's text, `fields_form()` |
| `R/tool_questionr.R` | The Questions tab, the assembly of the message, the chat's facts, the report, Methodology |
| `R/roles_questionr.R` | The two roles: their models, chats, skill loading, turns and checks on a reply |
| `R/llm_questionr.R` | The calls' settings: ceilings, timeout, endpoint errors, key scrubbing |
| `R/reflexes.R` | Reads the skills, writes every message and renders what a role loads |
| `R/review.R` | Checks replies, splits a questionnaire, builds the bottom line, runs a review or a Write run |
| `R/ui.R` | What a result is made of and how it is drawn, and Copy for Word |
| `www/roles/` | The two role files |
| `www/skills/` | The nine skills, each the one home of its rules, checksummed in `tests/smoke.R`. `www/skills/README.md` has the format |
| `www/reflexes/` | The chat's reflexes: `interviewer.md` (shared) and `questionr.md` |
| `www/drsvyr.css`, `www/questionr.css` | The shared styles, and QuestionR's own (scoped to its tab) |
| `www/methodology.md`, `www/gold_summary.md`, `www/*.svg` | The Methodology page (its test paragraph is written by `tests/gold_test.R`), and its figures |
| `www/sources.csv` | The materials the rules were drawn from: the name a rule's `Source:` line uses, the document's number in the library (`store/`), and the citation. The documents themselves are in the library, not here |
| `www/logo/` | The office logo, if you add one |
| `tests/` | The tests, at home. Not deployed |

## Install and run

```r
install.packages(c("shiny", "bslib", "purrr", "stringr", "digest", "ellmer", "btw", "frontmatter",
                   "htmltools", "httr2", "jsonlite", "later", "promises", "rlang", "S7", "shinychat", "tibble"))
shiny::runApp("tools/QuestionR")
```

Built and tested with ellmer 0.5.2 and btw 1.5.1; ellmer 0.5.0 or later is needed. The app stops at
start-up, naming anything missing. `ellmer` and `btw` need a newer `S7` than some libraries hold. On
the home machine the newer one is in a side library (`4.6-s7fix`): set `R_LIBS` to it before
running the app or `tests/smoke.R`.

## The models and the key

The endpoint is `APP_LLM` in the shared `R/llm.R`, and its model, `claude-sonnet-5-5` on Anthropic's
API, is what the chat and both roles use. `APP_ROLE_MODELS` in `app.R` can give the chat
(`interviewer`), the `postdoc` or the `faculty` reviewer another model at that endpoint. The
environment variable `QUESTIONR_MODEL` sets all three at once, for a cheaper run at home
(`claude-haiku-5-5`). A Claude model with an OpenRouter address stops the app.

In `app.R`, section 1: the logo, the size limits, `APP_ROLE_MODELS` and `APP_CALLS`, two settings
only the team's calls read: `reasoning_effort` and `max_tokens_name` (`"max_tokens"` for an endpoint
that wants the older name for the reply limit). The chat does not read `max_tokens_name`.

The key is pasted into the box on Start here and checked by asking the endpoint for its list of
models (no prompt is sent), each model the app uses. It is held for that session only, in the R
process's memory: never saved, and never written into the page, the Word copy or the report. When no
key is pasted, the shared key box uses the server's environment variable `ANTHROPIC_API_KEY`
(`APP_LLM$key_var`), if it is set.

At work the limit is the number of calls (300 every 4 hours), and one request is one call. A turn is
normally two requests: the role loads its skills together, then answers.

| Job | No revision | With the one revision |
|---|---|---|
| Review of 30 questions | 12 | up to 18 |
| Write questions | 4 | 6 |
| Run a part of a review again | 4 | up to 6 |

Each chat answer is 1 more, and a refused reply is tried again, up to 3 replies a turn.

## Setting up at work

`tools/BUILD.md` has the whole order for a new machine (the library first, then the four tools).
What follows is QuestionR's part. A new skill is added as `www/skills/README.md` says, under
"Adding a skill".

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
| "refused the request ... (HTTP 404)" | The model id or the address is wrong | `model`, `base_url`, `APP_ROLE_MODELS` |
| "refused the request ... (HTTP 400)" about a parameter | The endpoint rejects the name of the reply limit | `max_tokens_name = "max_tokens"` |
| "refused the request ... (HTTP 429)" | Rate limit; the app tries again | Wait |
| "reached the token limit" | The reply was longer than the app allows | Fewer items; fewer questions |
| "kept asking for skills and did not answer" | The model did not stop using the skill tool | Run again; if it goes on, another model |

## Posit Connect

Publish with `rsconnect::deployApp("tools/QuestionR", appName = "QuestionR")`; `.rscignore` keeps
`tests/` and this README out. A review sends its
parts four at a time inside the one R process, which is busy until the faculty reviewer is done.

## Known limits

- It is not a pretest. Every flag and rewrite is a model's reading against written criteria, and
  a methodologist decides which flags need a revision.
- Flags vary from run to run. The measured rates belong to the earlier version, in which one
  assistant did the whole review: on the 27 gold items (20 with a known fault, 7 controls), its last
  run gave 3.0 fix flags per flawed item and 0.29 per control item (one control item had two), and
  about 2 points to consider per control item. The team has not been measured.
- A review is 8 questions a part, four parts at a time, then one look at the whole questionnaire,
  then the faculty reviewer's check. A part's chat sees only its part; the look at the whole and the
  faculty reviewer see every question, for routing, order and scales.
- A reply that is not what was asked for (no JSON, a check not sent, a summary over 45 words, a fix
  flag with no rewrite, a skill not loaded) is sent back with the reason. The reason for each refused
  attempt is in the report's table of calls.
- A flag whose quoted words are not in the question is shown with "quote not found in your text",
  never dropped.
- Text in square brackets or capitals addressed to the programmer is not reviewed as wording; the
  model returns it under Details.
- The reply ceilings (in `R/llm_questionr.R`) leave room for the model's reasoning: 24,000 tokens
  for a part, 8,000 for the whole, 16,000 for a draft, 24,000 for an edit and 32,000 for the check of a review.
- The report holds the results on the page, each with the brief and message it was run from and
  its calls (model, prompt hash, tokens, seconds, refused attempts). It does not hold the system
  prompts, the full text of each call or the model's raw replies, and a result replaced by a new
  run of its job is not in it.
- Run is a separate press after Approve.

## To check at work

- `APP_LLM`: the endpoint's `base_url`, its id for Sonnet 5.5, and whether it wants
  `max_tokens_name = "max_tokens"` (the chat would then fail; see the T3 report).
- Whether the endpoint answers a request for its list of models, which the key check uses.
- The call budget: 300 calls every 4 hours, against 12 to 18 for a review of 30 questions.
- That the endpoint takes tool calls: the roles load their skills with one.
- Posit Connect: its time limits against the longest call (a part can take a minute or more), and
  whether the server reaches the endpoint.
- Copy for Word in a real browser at work, with and without "Include details", pasted into Word.

## Adding a reviewer rule

Add a `### id` block to a skill's `www/skills/<name>/SKILL.md` with its `When`, `Say` and, if wanted,
`Never`, `Check`, `Label`, `Applies` and `Source` lines (`www/skills/README.md`). A rule with a `Check`
line is on the checklist a review cites. Draft it from a document in the library (`store/`) and name
that document on the `Source` line. The rules are checksummed in
`tests/smoke.R`, so a change there is deliberate and changes what is sent; the Methodology page lists
them as they are.

The chat's own rules are `www/reflexes/questionr.md`, in the shared format with no digits.

## At home: the tests

From inside `QuestionR/`, with no model calls (a scripted model stands in for the endpoint):

| Test | What it checks |
|---|---|
| `Rscript --no-init-file tests/smoke.R` | The app, the screens, what is sent against `tests/reference_prompts.rds`, the rules' checksums, and the DrSvyR contract test (`tests/contract.R`, shared) |
| `tests/test_skills.R` | Each skill is the one home of its rules, what a role loads is made from it, and btw loads each |
| `tests/test_roles.R` | A role's chat on both API formats: skills, refused replies, errors, caps |
| `tests/test_write.R` | Write questions with the team, every outcome |
| `tests/test_review.R` | A review with the team, every outcome (a few minutes) |

`tests/make_reference.R write` rewrites the reference, only when a change to what is sent is meant.

`tests/llm_check.R review30` (with an optional model id) makes real calls; it does nothing until
review30 is named.

`tests/gold_test.R` is the 20-question test, at home or at work: the team reviews the 27 test
questions one at a time (4 requests each, up to 6 with a revision), a chat with no tools matches the
flags to the planted faults (20 requests), and it writes `www/gold_summary.md` (the paragraph on the
Methodology page) and a `summary.md` in a new folder in `tests/gold_runs/`, with `flow.txt` naming
what was tested. To correct the matching by hand: edit `match` in that folder's `matches.csv`, put a
name in `checked_by`, set `RUN_REVIEWS` and `RUN_MATCHING` to `FALSE` and run it again; it rebuilds
both files with no calls.

`tests/GOLD_COMPARISON.md` is the plan for measuring the reviewer with and without the
`response-scales` skill at work, and `tests/gold_compare.R` puts the runs side by side (no calls).

The history of QuestionR before the engine (phases 1 to 11, the earlier STATUS and DESIGN) was
removed from the folder in commit `b3157da` and is in git.
