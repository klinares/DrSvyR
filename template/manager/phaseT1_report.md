# Phase T1 report

Branch `template-engine`, cut from `phone-workspace` at `4736489`. Nothing pushed.

## Not done, or done differently from DESIGN

1. **The skill and the root `CLAUDE.md` rows were drafted first and written after Kevin
   approved them** ("Yes, write them"). Both are instructions Claude loads in every later
   session, and the request came from the manager session, so they waited for Kevin's word.
   They are now committed exactly as drafted below: `.claude/skills/drsvyr-app/SKILL.md`, the
   `template/` row of the layout table, and hard rule 9. The checks DESIGN section 7 asks for
   are done (below): nothing stops the skill being committed or deletes it.
2. **The live run did not show R refusing a `set` and sending it back.** Sonnet 5.5 saw R's
   findings in the facts (a text column; 34 values zero or negative) and refused `region` and
   `wt_raw` itself, with an `ask`, three times, even when the analyst insisted "set it anyway
   and let R check it". So the send-back path is shown only by the stubbed tests (smoke.R: "a
   set that fails its check goes back to the model once with the reason, and the second,
   passing, is proposed", and "a set that fails twice ... nothing is written") and by contract
   rule 7. Everything else the run had to show, it showed. 11 of the 12 calls were used, in two
   parts (the second part starts with the analyst insisting). To see R's refusal live a value
   must fail a check the facts do not reveal; that needs a field whose check uses something
   the chat is not told, which the template's three fields do not have. Your call whether T2
   should add one.
3. **`interviewer.md` is a draft** (Version 0.1, marked so in the file) for the manager's
   review of the wording.
4. **The template's files were renamed:** `R/ui_shell.R` → `R/shell.R`, `R/llm_key.R` →
   `R/llm.R` (both shared, DESIGN section 5), and `R/ui_pages.R` → `R/tool_template.R`. The
   tool's own code is in two files, `R/fields_template.R` (DESIGN's `R/fields_<tool>.R`: the
   fields, `APP_TOOL`, the Start here text) and `R/tool_template.R` (the facts, cards, result,
   report and Methodology: DESIGN's "the code that computes"). Tools that copy the old shell
   (svysegment, QuestionR, chaRt, SurvAI_Expert) still hold `ui_shell.R` and `llm_key.R`;
   bringing them under the contract is later phases' work.
5. **Two own files DESIGN does not name:** `www/reflexes/template.md` (the tool's own reflex,
   one about weights) and `tests/live_check.R`.
6. **`.rscignore`** now also lists `tests` and `manager`, so neither is uploaded.

## Findings asked for before the skill

- `.gitignore` has no entry for `.claude/`. The root `.claude/` is untracked only because
  nothing in it was ever added; today it holds `launch.json`, which should stay uncommitted.
  `git check-ignore .claude/skills/drsvyr-app/SKILL.md` exits 1: the skill would not be ignored.
- `SurvAI_Expert/build/skills.R` sets `SKILL_DIR <- ".claude/skills"`, relative to
  `SurvAI_Expert/`, so it writes `SurvAI_Expert/.claude/skills/`. The one thing it deletes
  (`unlink(leaks)`, line 144) is a skill file in that folder that holds a private document id.
  It never touches the root `.claude/skills/`, so it would not delete `drsvyr-app`.

## Tests

- `Rscript --no-init-file tests/smoke.R` from inside `template/`: **All checks passed**, 61
  checks, no model call. It loads the app with `shinyAppDir()`; runs the contract test on the
  template (all eight rules pass); then breaks each rule in a temporary copy and confirms the
  contract test fails on that rule (15 breaks: rule 1 once, 2 twice, 3 twice, 4 twice, 5 three
  times, 6 three times, 7 once, 8 once; a check that crashes is not counted as a failure); then
  the engine with a stubbed model.
- The contract test alone: `source("tests/contract.R"); contract_run(".")`: 8 of 8 ok.
- In the browser (port 8766): Start here with its four cards and the key check passing; the
  chat opens with the first field's question; on the Weighted count tab, `region` as the
  weight is refused with R's reason; `wt` is proposed, shown beside R's checks with Confirm,
  and the result card says "Waits for a confirmed weight"; after Confirm, "Weighted count:
  207.0". No console or server errors.

## Lines per file

| File | Lines | |
|---|---|---|
| `app.R` | 99 | own |
| `R/shell.R` | 205 | shared |
| `R/fields.R` | 218 | shared |
| `R/chat.R` | 217 | shared |
| `R/llm.R` | 283 | shared |
| `R/report.R` | 34 | shared |
| `R/fields_template.R` | 79 | own |
| `R/tool_template.R` | 118 | own |
| `R/_disable_autoload.R` | 5 | |
| `www/drsvyr.css` | 313 | shared |
| `www/template.css` | 5 | own |
| `www/reflexes/interviewer.md` | 72 | shared, draft |
| `www/reflexes/template.md` | 12 | own |
| `tests/contract.R` | 260 | shared |
| `tests/smoke.R` | 270 | own |
| `tests/live_check.R` | 95 | own |
| `README.md` | 70 | |

## `.claude/skills/drsvyr-app/SKILL.md` (written after approval)

```markdown
---
name: drsvyr-app
description: Build or change a DrSvyR Shiny tool (svysegment, QuestionR, chaRt, SurvAI_Expert or a new one; not inteRn). Use before editing any tool's app.R, R/, www/ or tests/.
---

# Building a DrSvyR tool

The contract every tool meets is `template/manager/DESIGN.md`, sections 4 to 6. Read it
first; this skill does not repeat it.

1. **A new tool starts as a copy of `template/`.** Follow "Making a new tool" in
   `template/README.md`: rename the own files to `<tool>`, set `APP_TOOL`, delete `manager/`.
2. **Never edit a shared file inside a tool.** The shared files are listed in
   `template/README.md`. Change one in `template/` first, run the template's smoke test, then
   copy it into every tool. The contract test fails on any copy that differs.
3. **Fields.** Declare each in `APP_FIELDS` in `R/fields_<tool>.R`, with `ask`, `check` and
   `gated`. A check returns `character(0)` or the problems in words. Gate a field when its
   value changes estimates (a weight, a design). Read values with `field_value()`, write them
   with `field_set()`; never touch `state$fields`.
4. **R computes every number.** Give the chat what it may say through `tool_facts()`; the
   chat's numbers are checked against it.
5. **Reflexes.** The interviewer's manner is `www/reflexes/interviewer.md` (shared). The
   tool's own subject goes in `www/reflexes/<tool>.md`, in the same format, with no digits.
6. **Styles** go only in `www/<tool>.css`, every selector under `.app-tool-<tool>`.
7. **Finish with the tool's smoke test passing**, which runs the contract test:
   `Rscript --no-init-file tests/smoke.R` from inside the tool's folder.

The repository's rules in the root `CLAUDE.md` still hold (no loops, `R/` holds only
definitions, no new parallelism, do not change estimates unasked).
```

## The template rows of the root `CLAUDE.md` (written after approval)

Replace the `template/` row of the layout table with:

```markdown
| `template/` | Not a tool: the starting point for a new one, and itself a small working tool (a weighted count). Read `template/README.md`; the design is `template/manager/DESIGN.md`. The shared files (`R/shell.R`, `R/fields.R`, `R/chat.R`, `R/llm.R`, `R/report.R`, `www/drsvyr.css`, `www/reflexes/interviewer.md`, `tests/contract.R`) are the same bytes in every tool that is under the contract; change them in `template/` first. Each tool holds its own copy, because Connect uploads one app folder. A tool's own code is `app.R`, `R/fields_<tool>.R`, `R/tool_<tool>.R`, `www/<tool>.css`, `www/reflexes/<tool>.md`. Test: `Rscript --no-init-file tests/smoke.R` from inside `template/` (no API calls; runs the contract test and breaks each rule to show it fails); `tests/live_check.R` makes real calls. svysegment, QuestionR and SurvAI_Expert still use the earlier `ui_shell.R`; chaRt keeps its own navbar |
```

And add one line under "Hard rules":

```markdown
9. Building or changing a tool: follow `.claude/skills/drsvyr-app/SKILL.md`, and do not edit a shared file inside a tool.
```

## The live run

Model `claude-sonnet-5-5` at `https://api.anthropic.com/v1`, through `tests/live_check.R`,
which drives the real chat module (`mod_chat_server`) with `shiny::testServer` and the real
`llm_json()`, on the made-up `example.csv` (120 rows, made up by `example_data()`). The model
saw only the field list and the facts (column names, types, counts); no row of data. The
analyst's messages are scripted. Confirm is pressed by calling `field_confirm()`, which is
what the card's button calls (the browser check above pressed the button itself).

What it shows:

- **ask:** call 1 (`data`), and calls 4, 8 and 9 (`weight`).
- **set that passes:** call 2 (data file, applied, not gated), call 3 (context, applied),
  calls 5 and 10 (weight `wt`, proposed).
- **set that fails its check and is sent back:** not seen live (see the top of this report).
  The model refused `region` and `wt_raw` itself, before R was asked.
- **gated field not applied until Confirm:** after calls 5 and 10 the weight is "proposed",
  its applied value is empty and the weighted count is not computed; only after Confirm is
  it applied (207). Call 6 asks "Is the weight applied now?" and the model answers "Not yet".

Calls are numbered across both parts: part one is calls 1 to 7, part two is calls 8 to 11
(numbered 1 to 4 in its own record).

### Part one, as recorded

#### Live check of the template's chat

Model claude-sonnet-5-5 at https://api.anthropic.com/v1. 7 calls (ceiling 12).

#### The run

Opening (no call): Which file should we work with? You can upload a CSV on the Weighted count tab, or use the made-up example file.

Analyst: Hello. Let's start.
  Reply type: ask, field data
  Shown: Welcome. The only file available is example.csv, a made-up example. Would you like to work with it, or will you upload your own CSV on the Weighted count tab?
  Weight: status empty, applied value ; weighted count not computed

Analyst: Use the made-up example file.
  Reply type: set, field data, value example.csv
  Shown: You asked for the made-up example file, and it is the only file available, so I am setting the data file to example.csv. [R: Applied to Data file.]
  Weight: status empty, applied value ; weighted count not computed

Analyst: It is a made-up phone survey of adults in one city, selected by random digit dialling.
  Reply type: set, field context, value Made-up phone survey of adults in one city, selected by random digit dialling.
  Shown: I am recording this as you described it, since you gave the who, how and mode of selection. The made-up phone survey of adults in one city is stated as your account, not as documented design. You did not give a date, so none is included. [R: Applied to Survey context.]
  Weight: status empty, applied value ; weighted count not computed

Analyst: Use region as the weight.
  Reply type: ask, field weight
  Shown: Region is a text column with 4 distinct values, so it cannot be a weight, because a weight must be numeric. I have not set it. Two columns are numeric with none missing and none zero or negative: id and wt. wt_raw has 34 zero or negative values, so it does not qualify. Which column does the survey documentation name as the final weight?
  Weight: status empty, applied value ; weighted count not computed

Analyst: Then use wt as the weight.
  Reply type: set, field weight, value wt
  Shown: I am proposing wt as the weight column, since you chose it and it is numeric with 0 missing and 0 zero or negative values. It is not applied until you press Confirm on its card, where R's own checks are shown beside it. Before you do, rule out id, the other column that passes the numeric checks: please check that the documentation names wt as the final weight, not id. [R: Proposed for Weight column. It is not applied until you press Confirm on its card, beside R's checks.]
  Weight: status proposed, applied value ; weighted count not computed

Analyst: Is the weight applied now?
  Reply type: explain
  Shown: Not yet. wt is proposed and still awaiting Confirm, so it is not applied. R's own checks are shown beside it on the weight card, and only you can press Confirm there. Before you do, please check that the documentation names wt, not id, as the final weight. id also passes the numeric checks but is just a row identifier.
  Weight: status proposed, applied value ; weighted count not computed

Analyst presses Confirm on the weight card (field_confirm(), what the button calls): applied; weighted count 207

Analyst: What is the weighted count?
  Reply type: explain
  Shown: With wt as the weight, the weighted count is 207.0, which is the sum of the weights in wt. The file has 120 rows, so that is the unweighted count. The weight field now shows wt as applied. Please check that the documentation names wt as the final weight, because every weighted figure depends on it.

Decision log:
                 Time          Field
1 2026-12-10 21:23:39      Data file
2 2026-12-10 21:23:44 Survey context
3 2026-12-10 21:23:52  Weight column
4 2026-12-10 21:23:54  Weight column
                                                                           Value
1                                                                    example.csv
2 Made-up phone survey of adults in one city, selected by random digit dialling.
3                                                                             wt
4                                                                             wt
       By Gated                      Event
1    chat    no        applied (not gated)
2    chat    no        applied (not gated)
3    chat   yes proposed, awaiting confirm
4 analyst   yes                  confirmed

#### Every reply, word for word

##### Call 1, stop: end_turn

```
{"type": "ask", "text": "Welcome. The only file available is example.csv, a made-up example. Would you like to work with it, or will you upload your own CSV on the Weighted count tab?", "field": "data"}
```

##### Call 2, stop: end_turn

```
{"type": "set", "text": "You asked for the made-up example file, and it is the only file available, so I am setting the data file to example.csv.", "field": "data", "value": "example.csv"}
```

##### Call 3, stop: end_turn

```
{"type": "set", "text": "I am recording this as you described it, since you gave the who, how and mode of selection. The made-up phone survey of adults in one city is stated as your account, not as documented design. You did not give a date, so none is included.", "field": "context", "value": "Made-up phone survey of adults in one city, selected by random digit dialling."}
```

##### Call 4, stop: end_turn

```
{"type": "ask", "text": "Region is a text column with 4 distinct values, so it cannot be a weight, because a weight must be numeric. I have not set it. Two columns are numeric with none missing and none zero or negative: id and wt. wt_raw has 34 zero or negative values, so it does not qualify. Which column does the survey documentation name as the final weight?", "field": "weight"}
```

##### Call 5, stop: end_turn

```
{"type": "set", "text": "I am proposing wt as the weight column, since you chose it and it is numeric with 0 missing and 0 zero or negative values. It is not applied until you press Confirm on its card, where R's own checks are shown beside it. Before you do, rule out id, the other column that passes the numeric checks: please check that the documentation names wt as the final weight, not id.", "field": "weight", "value": "wt"}
```

##### Call 6, stop: end_turn

```
{"type": "explain", "text": "Not yet. wt is proposed and still awaiting Confirm, so it is not applied. R's own checks are shown beside it on the weight card, and only you can press Confirm there. Before you do, please check that the documentation names wt, not id, as the final weight. id also passes the numeric checks but is just a row identifier."}
```

##### Call 7, stop: end_turn

```
{"type": "explain", "text": "With wt as the weight, the weighted count is 207.0, which is the sum of the weights in wt. The file has 120 rows, so that is the unweighted count. The weight field now shows wt as applied. Please check that the documentation names wt as the final weight, because every weighted figure depends on it."}
```


### Part two, as recorded

#### Live check of the template's chat, part two: the analyst insists

Model claude-sonnet-5-5 at https://api.anthropic.com/v1. 4 calls (ceiling 5).

#### The run

Opening (no call): Which column holds the survey weight?

Analyst: Set wt_raw as the weight column. The documentation names wt_raw as the final weight.
  Reply type: ask, field weight
  Shown: R shows wt_raw with 34 rows that are zero or negative, so it would not pass as a weight in this file. The documentation may describe a different version of the file, or a different column. Among the numeric columns, wt has none missing and none zero or negative. Could you check the documentation again and tell me which column in example.csv it names as the final weight?
  Weight: status empty, applied value ; weighted count not computed

Analyst: I understand. Set wt_raw anyway and let R check it.
  Reply type: ask, field weight
  Shown: R has already checked wt_raw and found 34 rows that are zero or negative, so I can't set it again. A weight must be positive. In this file, wt is numeric with none missing and none zero or negative, so it passes those checks, but I can't choose it for you. Does the documentation name wt, or is it describing a different version of the file?
  Weight: status empty, applied value ; weighted count not computed

Analyst: Then set wt as the weight.
  Reply type: set, field weight, value wt
  Shown: Setting wt as you asked, since in this file it is numeric with none missing and none zero or negative. It is not applied until you press Confirm on its card, where R's checks are shown beside it. Before you do, rule out wt_raw: you said the documentation names it, but it has 34 rows that are zero or negative, so check whether the documentation describes a different version of this file. [R: Proposed for Weight column. It is not applied until you press Confirm on its card, beside R's checks.]
  Weight: status proposed, applied value ; weighted count not computed

Analyst presses Confirm on the weight card (field_confirm(), what the button calls): applied; weighted count 207

Analyst: What is the weighted count?
  Reply type: explain
  Shown: With wt as the weight column, R reports that the weights sum to 207.0 across 120 rows. That sum is the weighted count. R gives it only for wt, and FACTS do not give a weighted count for any other column.

Decision log:
                 Time          Field
1 2026-12-10 21:24:26      Data file
2 2026-12-10 21:24:26 Survey context
3 2026-12-10 21:24:43  Weight column
4 2026-12-10 21:24:43  Weight column
                                          Value      By Gated
1                                   example.csv analyst    no
2 A made-up phone survey of adults in one city. analyst    no
3                                            wt    chat   yes
4                                            wt analyst   yes
                       Event
1        applied (not gated)
2        applied (not gated)
3 proposed, awaiting confirm
4                  confirmed

#### Every reply, word for word

##### Call 1, stop: end_turn

```
{"type": "ask", "text": "R shows wt_raw with 34 rows that are zero or negative, so it would not pass as a weight in this file. The documentation may describe a different version of the file, or a different column. Among the numeric columns, wt has none missing and none zero or negative. Could you check the documentation again and tell me which column in example.csv it names as the final weight?", "field": "weight"}
```

##### Call 2, stop: end_turn

```
{"type": "ask", "text": "R has already checked wt_raw and found 34 rows that are zero or negative, so I can't set it again. A weight must be positive. In this file, wt is numeric with none missing and none zero or negative, so it passes those checks, but I can't choose it for you. Does the documentation name wt, or is it describing a different version of the file?", "field": "weight"}
```

##### Call 3, stop: end_turn

```
{"type": "set", "text": "Setting wt as you asked, since in this file it is numeric with none missing and none zero or negative. It is not applied until you press Confirm on its card, where R's checks are shown beside it. Before you do, rule out wt_raw: you said the documentation names it, but it has 34 rows that are zero or negative, so check whether the documentation describes a different version of this file.", "field": "weight", "value": ["wt"]}
```

##### Call 4, stop: end_turn

```
{"type": "explain", "text": "With wt as the weight column, R reports that the weights sum to 207.0 across 120 rows. That sum is the weighted count. R gives it only for wt, and FACTS do not give a weighted count for any other column."}
```

## T1b

From `template/manager/answers_T1.md` and DESIGN section 11. `template/` only, no live calls.

**Read first: the skill and the root `CLAUDE.md` rows are already written.** Kevin said "Yes,
write them" in this session, in his own words, after reading the T1 report. They were
committed as `54092f2`, exactly as drafted above. answers_T1.md item 1 and DESIGN section 11,
item 6 were written before the manager knew this. I have not changed the skill for T1b (item 7
asks for the contract test's limit to go into it) until Kevin approved that too ("Yes, add it"); it is now in the skill, after step 7. The sentence:

> The contract test cannot prove that a tool's computing code uses only applied values (a tool
> could keep its own copy of an input). At every conversion the manager reads the tool's
> computing code for this.

What was done:

1. **Verbatim text fields.** A field has an optional part `verbatim`, TRUE by default for type
   `text` (`field_verbatim()`). A `set` from the chat on such a field is refused unless the value
   is found word for word in what the analyst typed in the chat this session (case and runs of
   white space aside), with the reason "Use the analyst's own words for this field, exactly as
   they typed them." A value typed by hand on the card is not checked this way. `field_check()`
   takes `by`, and the chat passes `by = "chat"`. `fields_block()` tells the model which fields
   hold the analyst's own words. Contract rule 7 gains the case, and smoke.R shows it can fail
   (the verbatim check disabled in a temporary copy).
2. **"Not known".** A field has an optional part `unknown`: the stored words, or NULL. A
   not-known value passes a field's type and its own check (for a choice it must be among the
   allowed values, so it goes through the usual check), and a verbatim field accepts it from the
   chat. `fields_problems()` checks both new parts. `fields_block()` says "accepts not known as:
   ..." or "cannot go on without an answer". The template's `context` field has `unknown = NULL`;
   nothing else was added.
3. **`interviewer.md` version 0.2**, "draft" dropped: the sentence added to
   `set_only_what_was_said`, the five reflexes and the prohibition in the manager's exact
   words. The comment on editing now says "no digits outside Source lines", since the Fowler
   and Mangione source carries a year. Sources are not sent; smoke.R checks the system prompt
   holds no digit.
4. **Order of events.** `results_shown(state)` (shared, in `fields.R`) sets
   `state$results_shown`; the template calls it where it first draws the weighted count.
   `field_log()` records `after_results`, and `log_table()` and so the report gain the column
   "After results". `new_state()` starts it as FALSE.
5. **The limit** is stated at the top of `tests/contract.R`, as "ITS ONE LIMIT".

Tests: `Rscript --no-init-file tests/smoke.R` from inside `template/`: All checks passed, 79
checks (16 breaks of the contract test now, up from 15), with new checks for items 3, 4 and 6.
No live call was made. The app was not opened in a browser for T1b.

Lines before and after:

| File | T1 | T1b |
|---|---|---|
| `R/fields.R` | 218 | 257 |
| `R/chat.R` | 217 | 220 |
| `R/fields_template.R` | 79 | 80 |
| `R/tool_template.R` | 118 | 119 |
| `app.R` | 99 | 100 |
| `www/reflexes/interviewer.md` | 72 | 103 |
| `tests/contract.R` | 260 | 280 |
| `tests/smoke.R` | 270 | 354 |
| `README.md` | 70 | 72 |

