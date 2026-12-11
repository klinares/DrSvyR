# Phase T5 Part A: the reference and the engine's one addition

2026-12-11. Branch `template-engine`, not pushed. Part A only: chaRt itself is not converted; its one change is the
reference (`tests/reference.R` and `tests/reference.rds`).

## Not done, or done differently

- **The reference's commit holds its builder as well as the file.** The prompt says to commit `tests/reference.rds`
  alone. The commit holds that file and `tests/reference.R`, the script that built it, because the fast run's check in
  Part B must rebuild the same thing and compare. Nothing else of chaRt is in it, and the manager's two files went in
  the commit before it.
- **The small group in the summary table is from a slice of the file.** No category of orders.csv has a group under
  five rows over the whole file. The table is revenue, satisfaction, returned and channel by region, on the 47 orders of
  January 2022, where South has 3 rows (marked "under 5 rows").
- **One attribute is left out of the stored tables.** A table drawn from rows (the scatter and violin specs) carries
  readr's `problems` attribute, a pointer whose address changes on every read, so two builds were never identical. The
  builder drops that one attribute; every value, column and the other attributes (`spec`, `rows_used`, `rows_dropped`,
  `groups_total`) are kept.
- **The design call is captured with pictures switched off** (`images = "none"`). Its first request, the one recorded,
  carries no picture either way; the setting only stops a review round from drawing one. The stand-in fails the first
  call, so no review is made.
- **The busy sign** is the shared chat's existing `withProgress()`. The tool's own turn runs inside one too
  ("Working"), so no new sign was added. chaRt's own busy script is Part B's question.

## Step zero

| Run | Count line |
|---|---|
| fast | `[fast] 678 of 678 checks passed.` (exit 0) |
| heavy | `[heavy] 35 of 35 checks passed.` (exit 0), about 13 minutes |

Both runs were made on chaRt as committed at `5d84ba0`, one after the other in one background job. The reference builder,
and the template's and other tools' tests, ran in other R processes while the fast run was going; the fast run's
timed checks still passed. The builder is a new file under `tests/` that no check of either run reads.

`chaRt/tests/reference.rds` (commit `3f9414a`), built from `tests/data/orders.csv` with a stand-in for the model and no
call; nothing from `APP_SKILLS_DIR` (the design call uses `www/skills/editorial.md`):

- the four system prompts (label, chat, summarize, design);
- the request of each call, system and user, as the code under test sends them to `llm_json()`: label for the whole
  dictionary (one batch); a chat turn with nothing selected ("Show revenue by region"); a chat turn with the bar chart
  of revenue by region selected ("Make the bars horizontal"), which carries its FACTS block; summarize for a batch of
  two charts; design for the same aggregated bar chart;
- for each of the ten gold specs on orders.csv: the plotted table (as `summary_input()` makes it), `spec_facts()` and
  R's headline (`r_headline()`); all ten headlines are R's, none the fallback;
- the summary table with its intervals and notes;
- the dictionary as read, and the read notes.

Rebuilt in a second process it is identical (`identical()` on the whole list). The four system prompts equal the system
of each recorded request.

## Shared files changed, and why

| File | Lines (before → after) | What |
|---|---|---|
| `R/chat.R` | 262 → 314 (+57, −5) | the tool's own turn, `chat_tell()`, `chat_tell_markdown()`, `suggestion_list()` |
| `tests/contract.R` | 324 → 406 (+84, −2) | rules 10, 11 and 12, and `chat_drive()`, the stand-in that drives them |

No other shared file changed: `fields.R`, `llm.R`, `shell.R`, `report.R`, `drsvyr.css` and `interviewer.md` keep
their bytes. Copied unchanged to svysegment, QuestionR and SurvAI_Expert (md5 the same in all four).

### 1. A tool's own turn

`mod_chat_server(id, state, fields, facts, ask = NULL, max_exchanges = 3L, own = NULL)`. When `own` is given, each
message goes to `own(message, state, who)` first, inside `withProgress()`. It returns NULL when the message is not the
tool's, and the interviewer answers as before. Anything else means the tool has answered it, with its own call if any:
the interviewer is not called, so it is still one model call per message. What it returns, `list(text, note,
suggestions)`, is shown through the shared path. `state$chat_calls` still counts only the interviewer's calls; a tool
counts its own. `who` tells the tool whether the message was typed ("you") or pressed ("suggestion").

The tool's turn comes before the interviewer's key check, so R's own answers (chaRt's setup buttons) need no key; a
tool's call that needs one says so itself.

With `own` absent, the code path is the one it was. The other three tools pass none, and their smoke tests and
references are unchanged.

### 2. R says something in the chat without appending

`chat_tell(state, text, note = NULL, suggestions = character(0))` puts a message on `state$chat_tells`. The chat module
shows it: at once after a tool's turn, and otherwise by an observer on `state$chat_tells`. Order is kept: what a turn
told comes before its reply. `chat_tell_markdown()` builds it: `text` is a list of paragraphs, and a paragraph of
several pieces is a bulleted list. Every piece goes through `md_text()`, and the note is in italics. The list marks,
the asterisks and the suggestions' markup are the only markdown added. The one append, `chat_show()`, is unchanged,
and so is rule 9.

A tool's message is logged with who "tool", so the interviewer's LAST block shows it as such.

### 3. Suggestions, and why a pressed one is not the analyst's words

`suggestion_list()` is chaRt's function moved to the shared file byte for byte. The text is escaped as an attribute and
by `md_text()`. Suggestions are drawn only through `chat_tell()` or a tool's turn.

The guarantee: every suggestion the chat module draws is added to `state$chat_offered`. When a message arrives whose
text equals one of them, it is logged with who "suggestion", not "you". `analyst_words()` in `fields.R` reads only
"you", so the verbatim check never finds a suggestion's words; `fields.R` did not need to change. This covers
suggestions written by a model and by R alike. If the analyst types the exact text of an offered suggestion, it is
treated the same way. That is the safe side: the chat cannot set a verbatim field from it, but the analyst can still
type it on the card.

It holds because no tool file can draw a suggestion. Rule 9 forbids every shinychat draw and append, so the only
suggestions on screen are the ones the shared code recorded.

**For Part B.** chaRt's Methodology "Ask this" button sends a template question by
`shinychat::update_chat_user_input(submit = TRUE)`. Rule 9's list does not include that function. Such text would
arrive as typed ("you"). In Part B it should go another way, for example offered as a suggestion through `chat_tell()`,
or sent through a shared function that marks it. That is for the manager to rule.

### 4. The busy sign

The existing `withProgress()` notice serves, around the interviewer's call ("The chat is answering") and the tool's
turn ("Working").

### 5. The contract test: rules 10 to 12

Driven through `shiny::testServer` with a stand-in interviewer (counted) and a stand-in own turn that takes only
messages starting "OWN:":

| Rule | What it proves | Shown to fail when (template smoke) |
|---|---|---|
| 10 | a message the own turn takes is not sent to the interviewer; one it leaves is sent once; with no own turn the interviewer answers once | the own turn is skipped; a taken message goes to the interviewer as well |
| 11 | one `chat_tell()` gives one message, hostile text (`<b>`, `<img onerror>`, a `javascript:` link, `*emphasis*`, a quote that would end the attribute) arrives escaped, and the suggestion is drawn as one | the paragraphs are not escaped; the suggestion's attribute is not escaped |
| 12 | a pressed suggestion is logged "suggestion", is not in `analyst_words()`, and a chat `set` of its words on the tool's verbatim field (where it has one) is not written | a pressed suggestion is logged "you"; `analyst_words()` counts suggestions |

The template smoke shows six breaks failing, at least one for each rule. One existing break (rule 9's "a second
append") targeted the line that now logs who, so its search text was updated. Another (rule 9's "without escaping")
named a variable that is now `entry$text`.

## Tests

| Tool | Result |
|---|---|
| template | 113 checks, exit 0 (104 before): twelve rules, each new rule shown to fail |
| QuestionR | 94 checks, exit 0; every reference prompt reproduced character for character; twelve rules |
| SurvAI_Expert | exit 0; every request and search result identical to `reference_requests.rds`; twelve rules on the default and public profiles |
| svysegment | exit 0; the phase 1 and phase 2 references reproduced; twelve rules; the full search 122.7 s |
| chaRt | not run after the step zero runs: nothing of it changed apart from the reference |

Each tool's own smoke test changed only its count ("all nine rules" → "all twelve rules").

## Where a number is computed from something other than `field_value()`

Not asked in Part A; chaRt is not converted. Part B lists it.

## BLOCKING

None. Nothing R computes and no request of the four calls changed: chaRt's code was not edited.
