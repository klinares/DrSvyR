# DrSvyR: one template, one engine, every tool

Version 0.1, 2026-12-10. Written by the manager from Kevin's instruction of the same day. Built
by Claude Code one phase at a time; each phase ends with a report in `template/manager/` that
the manager reviews before the next starts. Claims about method are marked (a) consensus,
(b) defensible but contested, (c) the manager's inference.

The phase prompts, answers and reports this file names (T1 to T8) were removed on 2026-12-14, and the
last two (`answers_T5a.md`, `answers_T5b.md`) on 2026-12-26, when chaRt had moved to its own repository. Read any of them with
`git show 8858cee:template/manager/<file>`.

## 1. What Kevin asked for

Every tool follows one structure and one theme, and the template forces it. The
template is in effect a skill: how Claude builds a DrSvyR Shiny app. The engine of every tool
is a chat that acts as a survey methodologist: it interviews the analyst, fills in the fields
the work needs, and carries the project through as an expert colleague would.

Why now: svysegment, QuestionR, chaRt and SurvAI_Expert were restyled on 9 and 10 December and
none follows the template's Start here page or its cards. Found on 2026-12-10:

| Tool | Shell copy | Page built by | Start here | Lines in `R/` |
|---|---|---|---|---:|
| svysegment | same as template | `app_shell()` | its own `help_ui()`, three cards | 8,146 |
| QuestionR | 13 lines behind | `app_shell()` | `start_ui()` from a markdown file | 2,299 |
| SurvAI_Expert | 13 lines behind | `app_shell()` | `start_ui()` from a markdown file | 1,578 |
| chaRt | 13 lines behind | its own `page_navbar()` | its own | 14,596 |

Each tool also has its own `llm.R`, its own chat or none, and its own card code. A template
that is only copied from, and never checked against, does not hold.

## 2. Rulings (Kevin, 2026-12-10)

| Topic | Ruling |
|---|---|
| Scope | All tools |
| The chat | It interviews the analyst and fills the fields. R checks every value. Anything that changes an estimate waits for one confirm click by the analyst |
| Enforcement | Identical copies of the shared files in each tool, plus a contract test that fails when a copy drifts or the structure is broken. A Claude skill in the repository tells Claude how to build and check a tool |
| Order | The template first, then svysegment as the pilot, then QuestionR, SurvAI_Expert, and chaRt last |
| Model | Claude Sonnet 5.5 is the only model |
| Phone interviewer assignment | Will not be known; wording stays cautious |

## 3. What this replaces, and what it does not

Replaced (svysegment DESIGN sections 4, 5 and 8, and the standing rulings in the hand-over):

- "The chat never presses a decision button." The chat now fills fields. It still never
  confirms a decision that changes an estimate.
- "Fewer lines, not more" and "no new file unless one is deleted." The shared engine is new
  code. Each phase still reports lines before and after.
- Each tool's own start page, card code, chat and model client.

Not replaced:

- R computes every number. The model writes no number R did not supply, and every number in a
  reply is checked against the facts R gave it.
- No model sees a respondent record or a standard error.
- R decides which groups differ. Rankings stay rankings.
- `svysegment/R/engine.R` is not edited, and no estimate changes: every saved reference must be
  reproduced exactly after conversion.
- The repository's hard rules (`CLAUDE.md`): no `for` or `while`, files in `R/` hold only
  definitions and constants, no parallelism, no package, no new asset folders.

## 4. The contract

A tool is a DrSvyR tool if all of the following hold. The contract test (section 6) checks
each one it can.

### 4.1 Pages

Three, in this order, built by `app_shell()`:

1. **Start here**: the same structure and styling in every tool (section 4.2).
2. **The tool's own tab**: named by the tool. This is the one place where a tool's structure
   and styling may differ from the others (Kevin, 2026-12-10). It holds the fields the
   interview fills and what R computed from them. It may be divided inside (steps, sub-tabs,
   a canvas) as the tool needs.
3. **Methodology**: the same structure and styling in every tool (section 4.8).

Around all three, the same in every tool: the bar, the theme, and
the chat docked on the right.

One exception (Kevin, 2026-12-23), for a tool with a sub-tab that is a chat of its own (SurvAI's
Ask, whose answers hold formulas and R code the interviewer's escaping would show as plain marks).
The tool names the one `R/` file that draws it, `APP_OWN_CHAT <- "tool_<name>.R"`, and rule 9 lets
that file, and no other, call shinychat. While that chat is on screen the shared stylesheet hides
the side chat; on every other sub-tab and page the side chat is there as before. The contract test
does not check how the declared file escapes what it shows: the manager reads that file for it.

### 4.2 Start here

Built by the shared `start_page()`. Four cards, fixed headings, fixed order and layout:

| Card | Who writes it |
|---|---|
| What this tool does | The tool: one paragraph, at most 70 words |
| Your API key (the key box, with the connection check) | Shared |
| Using the tool | The tool: three steps, one sentence each |
| Who decides what | Shared, the same words in every tool (section 4.6) |

Nothing else goes on this page. Method goes on Methodology; meaning is a question for the chat.

### 4.3 Cards

The shared `app_card()` is what the template's own tab uses and what a tool should use unless
it has a reason not to: inside its own tab a tool may lay things out differently. What is not
optional, wherever a gated field is shown, is the five states and the shared Confirm button. A
card has a title, one summary line shown when it is closed, a body, and one of five states:

| State | Meaning |
|---|---|
| waiting | An earlier card must be confirmed first |
| open | Being filled |
| proposed | The chat or the analyst has filled it; a gated field awaits Confirm |
| confirmed | Decided. Closed to one line |
| stale | An earlier decision changed; what this card showed no longer holds |

The Confirm button is drawn by the shared code only. A tool cannot draw its own. (Since T8 there
is no Confirm on a card: the analyst's Approve under R's summary in the chat confirms; section 18.)

### 4.4 Fields

Each tool declares its fields in one list, `APP_FIELDS`, in `R/fields_<tool>.R`. A field has:

| Part | What it is |
|---|---|
| `id`, `card`, `label` | Where it lives and what it is called |
| `ask` | The question the interviewer puts to the analyst, in plain words |
| `type` | `choice`, `column`, `columns`, `text`, `number` or `map` |
| `choices` | A function of the state giving the allowed values, for the types that have them |
| `check` | A function of the value and the state that returns the problems R finds, or none |
| `gated` | TRUE if the value can change an estimate. A gated field needs Confirm |
| `needs` | The fields that must be confirmed first |
| `required` | Whether the work can go on without it |

The fields are the interview. The chat asks for the next required field whose `needs` are met.
Every field can also be filled by hand on its card, so a tool works with no key and when the
endpoint is down. (The manager's choice; Kevin may overrule it. See section 9.)

### 4.5 The chat engine

One shared module, docked on the right of every page. One model call per message. It opens the
conversation itself, with the first field's question. A reply is exactly one of:

| Type | What it does |
|---|---|
| `ask` | One question to the analyst, about one field |
| `set` | Proposes a value for one field, with one sentence of why |
| `explain` | A few sentences about the open card, from the facts R supplied |
| `point` | Opens a card or marks a row |
| `draft` | Prose for the analyst to accept or edit (a name, a reading) |
| `cannot` | Says what it cannot do and why |

What happens to a `set`:

1. R runs the field's `check`. A value that fails goes back to the model once with the reason;
   a second failure is shown as "could not fill this" and the analyst fills it by hand.
2. A value that passes is written to the card, marked "proposed by the chat".
3. If the field is not gated it is applied. If it is gated, nothing runs until the analyst
   presses Confirm on the card. The chat cannot press it and is told so. (Since T8: Approve under
   R's summary in the chat, section 18.)

What the model is given each turn: the fields and their state (confirmed, proposed, empty), the
open card's facts as R wrote them, and the last few exchanges. The state is its memory; there
is no long transcript. It is given column names, labels, value labels and counts, as the
svysegment recode already is. It is never given a respondent row or a standard error.

The interviewer's manner is one shared file, `www/reflexes/interviewer.md`, the same in every
tool, in the When / Say / Never / Source form svysegment's reflexes use. Each tool adds its own
reflex files for its subject.

### 4.6 Who decides what (the same words in every tool)

- **The chat** interviews you, fills in the fields and explains what R found.
- **R** checks every value and computes every number.
- **You** confirm every decision that can change a result, and you can change any field by hand.

### 4.7 The decision log and the report

Every value set is logged: field, value, who proposed it (chat or analyst), whether and when
the analyst confirmed it. The shared `report_html()` writes one HTML file: what the tool computed in the order the tool declares, the decision log, and the limits from the
Methodology page. The report is the only download.

A tool may have its report open as a dashboard (27 December 2026): it passes `tabs` to
`report_html()`, a named list giving each tab the titles of the sections it holds, the first
tab being a summary page. The shared file draws that page's parts, `dash_tiles()` (the numbers
a reader looks for first), `dash_found()` (what was found) and `dash_briefs()` (a brief on each
part with a link into its detail), and carries the styles and the script (`DASH_CSS`,
`DASH_JS`). The script only moves each section under its tab and folds the sub-sections of
every tab but the first; with no script, and in print, the document is whole and in order. A
tile reports and never says good or poor. A tool sets its own colour with `--dash-accent`.
Without `tabs` the report is the one long page it was. svymeasurement and svysegment use it.

### 4.8 Methodology

Built by `method_ui()`: what the tool is, the sources of error it addresses and does not, how
it was tested and what was not.

## 5. The shared files

The same bytes in the template and in every tool.

| File | Holds |
|---|---|
| `R/shell.R` | `app_shell()`, the theme, `start_page()`, `app_card()`, `method_ui()`, the status line, figures that answer the pointer |
| `R/fields.R` | Reading `APP_FIELDS`, the next field to ask, running checks, Confirm, the decision log |
| `R/chat.R` | The chat module, the reply types, the prompt, the checks on replies |
| `R/llm.R` | The endpoint and model, the key box, the connection check, one call, JSON reading, the number check |
| `R/report.R` | `report_html()` |
| `www/drsvyr.css` | The shared styling. A tool's own styles are in `www/<tool>.css`, scoped to its own tab |
| `www/reflexes/interviewer.md` | The interviewer's manner |
| `tests/contract.R` | The contract test |

A tool owns: the settings at the top of `app.R`, `R/fields_<tool>.R`, the code that computes,
its own reflex files, its own tests, and the text of its Start here and Methodology cards.

## 6. The contract test

`tests/contract.R`, run by each tool's smoke test and on the template itself. It fails when:

1. a shared file differs from `template/` (compared by hash; tests are not deployed, so the
   template is always beside the tool when the test runs);
2. the page is not built by `app_shell()`, or the pages are not Start here, one tab of the
   tool's own, and Methodology, in that order;
3. Start here is not `start_page()`, or a tool's text is over its limit;
4. a tool's code calls `bslib::page_navbar()`, or draws a Confirm button, outside the shared
   files;
5. a tool changes the shared styling: its own styles live in one file,
   `www/<tool>.css`, every rule in it is scoped under the tool's own tab, and it does not
   restyle the banner, the bar, the chat, Start here or Methodology;
6. a field lacks `ask`, `check` or `gated`, or a gated field can be applied without Confirm
   (driven through `shiny::testServer`, model stubbed);
7. a `set` for a value that fails its check is applied;
8. Methodology is not the last page or is not `method_ui()`.

## 7. The skill

`.claude/skills/drsvyr-app/SKILL.md`, committed. It tells Claude: when it applies (building or
changing any DrSvyR tool), to copy `template/` and never edit a shared file
inside a tool, how to declare fields, how to write a tool's reflexes, and to finish with the
contract test passing. It points at this file for the contract; it does not repeat it.

Two things to check before writing it: `.claude/` is untracked today, and
`SurvAI_Expert/build/skills.R` rewrites `.claude/skills/`. The skill must not be ignored by git
or deleted by that script.

## 8. Risks to the method, and what guards against each

1. **The analyst agrees with whatever a confident expert proposes.** People over-accept
   automated advice. (a) For a gated field the card shows R's own check results beside the
   proposal (for a design, the checks table), and the chat must name one alternative. Confirm
   is on the card, beside R's evidence, not in the chat. (c) that this is enough. (Since T8 the
   Approve is on a strip under the chat, after R's summary, which carries R's evidence in words;
   section 18.)
2. **The chat infers the sample design from column names.** A column called `strata` is not
   proof of a stratified design. The design must come from whoever produced the data. (a) The
   chat may propose columns; how the sample was drawn is asked of the analyst, and the log
   records whether the design is documented or assumed.
3. **Cheap iteration.** A chat makes it easy to try many recodes, counts and comparisons until
   one separates. (a) The existing guards stay and become fields: a hypothesis before each
   comparison is shown, the count of variables examined in the report, one round of item
   removal.
4. **Hypotheses written after the result.** (a) The chat never proposes a hypothesis for a
   comparison whose result it has been given.
5. **Different paths on different days.** The model's wording varies; R's numbers for a given
   set of confirmed fields do not. The decision log makes the path auditable. (c)
6. **What leaves the machine.** Analyst-typed context, column names, labels and counts go to
   the endpoint, as now. No respondent row does.

## 9. Costs, and questions still open

Costs Kevin should have in view:

- Four tools are rebuilt at the screen level. chaRt is 14,596 lines at version 1.0 with 678
  checks, many of which read its present screens.
- An interview is tens of model calls a session where svysegment's setup today is none. (c)
- An expert who knows the answers is slower through a chat than through a form; filling by
  hand stays for that reason.

Open, with the manager's default in brackets:

1. Must every tool work with no key, by filling fields by hand? [Yes.]
2. Answered 2026-12-10: the middle tab is the tool's own, in name, structure and styling.
3. Branch. [`template-engine`, cut from `phone-workspace`, not pushed.]
4. Is Claude Code available at work, so that the skill is used there? [Unknown.]

## 10. Phases

| Phase | Builds | Ends with |
|---|---|---|
| T1 | The shared files, the contract test, the skill, and the template as a small runnable tool with three fields (one gated) that runs the whole loop | Kevin opens the template in a browser |
| T2 | svysegment on the engine: Setup and Workspace become its one tab, the setup inputs become fields the interview fills, its chat becomes the shared one. Both references reproduced | Kevin runs the demo through the interview |
| T3 | QuestionR | Report |
| T4 | SurvAI_Expert | Report |
| T5 | chaRt | Report |

Each phase: the contract test and the tool's smoke test pass, lines before and after, a report
in `template/manager/`, then stop. A question that would change an estimate is BLOCKING.

## 11. Changes after T1 (2026-12-10)

Where this section and an earlier one disagree, this section holds.

1. **T1 is accepted.** The shared files, the contract test (eight rules, each shown to fail)
   and the template as a small tool are on branch `template-engine`.
2. **A text field holds the analyst's own words.** A field has an optional part `verbatim`,
   TRUE by default for type `text`. R refuses a chat `set` on such a field unless the value is
   found word for word in what the analyst typed. A hypothesis is always verbatim.
3. **"Not known" is an answer.** A field has an optional part `unknown`: the value stored when
   the analyst does not know, or NULL when the work cannot go on without an answer.
4. **The log records the order of events.** Each entry says whether a result had been shown
   when the value was set, and the report prints it.
5. **A limit of the contract test.** It cannot prove that a tool's computing code uses only
   applied values. The manager reads each tool's computing code for this at its conversion.
6. **The skill and the root `CLAUDE.md` rows** are written only on Kevin's own word.
7. **A refused `set` seen live** is left to T2, on svysegment's recode check.

## 12. The chat is shinychat (2026-12-10, Kevin's instruction)

Kevin: "the template carries in shinychat so that all tools thereafter have it as well as
central to the tools." The manager's earlier sections did not name it; that was the manager's
omission.

1. The shared chat in `R/chat.R` is drawn by shinychat (`chat_ui()`, messages appended whole).
   Every tool gets it by holding the shared file. shinychat is a required package of every
   tool, and "no new packages" does not apply to it.
2. Nothing else in section 4.5 changes: one model call per message, six reply types, R checks
   the whole reply before anything is shown, a `set` goes through `field_set()`, and no reply
   can press Confirm. No streaming of unchecked text.
3. shinychat draws a message as markdown with raw HTML on. Every text that reaches it (a
   reply, a label, a value from the analyst's file) passes through one shared escaping
   function first, and the contract test checks there is one append call, behind it.
4. chaRt already uses shinychat with its own escaping and tests; at its conversion (T5) it
   takes the shared ones.
5. Kevin confirms shinychat is on the package mirror at his work (2026-12-10). The version
   there is not known.

## 13. QuestionR on the engine (T3, 2026-12-11)

Since 2026-12-25 QuestionR's reviews and items are made by a team of two roles that load skills
(`QuestionR/README.md`). The prompts named below are no longer sent; what is pinned now is each
role's system prompt, each task message and each skill file. This section is kept as the record of T3.

The manager's rulings, Kevin's to overrule. The full text is `phaseT3_prompt.md`.

1. QuestionR estimates nothing. What must reproduce is every prompt, character for character
   (`QuestionR/tests/reference_prompts.rds`), and the reviewer's reflex files keep their bytes
   (now in `www/reviewer/`).
2. One gated field, `message`: the text the model is told. R assembles it, the analyst may edit
   it and confirms it, the chat cannot set it. Run is the analyst's button.
3. Rulings on the chat: (one) it does not review, rewrite or write a question; (two) it never
   sets the questionnaire or the message; (three) the research question and the construct are
   the analyst's words; (four) FACTS are what R shaped, never the key; (five) "None found" is
   not "no problems", and the tool is not a pretest; (six) it adds, removes and ranks no flag.
4. A field may have `applies`, a function of the state: a field that does not apply is not
   asked and cannot be set. Added to the shared `R/fields.R` and `R/chat.R` in T3 Part A.

## 14. SurvAI_Expert on the engine (T4, 2026-12-11)

Kevin's rulings today: the public copy is converted too; the chat hands a question to the
pipeline and never answers one. The manager's, Kevin's to overrule (full text in
`phaseT4_prompt.md`):

1. What must reproduce is every request R assembles and what the search returns
   (`SurvAI_Expert/tests/reference_requests.rds`). DuckDB stays.
2. One gated field, `question`. Confirming it is asking it: the pipeline runs on Confirm.
3. Rulings on the chat: (one) it never answers a methodology question; (two) it explains an
   answer only from what R shows; (three) it never calls an uncited or flagged sentence
   supported; (four) the survey and design are the analyst's words; (five) on the public copy
   it is the interviewer, not Kevin, and never says it is a person; (six) it is never given an
   uploaded report's text.
4. The chat uses the profile's endpoint and key, and its calls count against the call limits.
5. The AI label stays visible on every page of the public copy.

## 15. chaRt on the engine (T5, 2026-12-11)

Kevin's ruling today: one chat, charts as now. The shared docked chat is chaRt's only chat; it
interviews for the file setup, and once the dictionary is ready each message goes to chaRt's
own chart call. The manager's, Kevin's to overrule (full text in `phaseT5_prompt.md`):

1. The engine gains a tool's own turn (still one model call per message), a shared way for a
   tool's R to say something in the chat, and shared suggestions. Rule 9 stays: no tool file
   draws or appends to a chat.
2. Text sent by pressing a suggestion a model wrote is not the analyst's own words.
3. What must reproduce is every number R computes and every request of the four calls
   (`chaRt/tests/reference.rds`, invented data only).
4. What changes a number is gated: the file as read, the values entered as missing, the
   columns read as numbers. The row unit is a proposal until confirmed.
5. Rulings on the interviewer: (one) it never states a figure about the data; (two) it
   proposes no missing code, numeric column or row unit that R has not offered or the analyst
   has not typed; (three) it never says a weight or a design is applied, since chaRt applies
   none; (four) it does not interpret a chart or name a cause.

## 16. A confirmed value stays applied while a proposal waits (T6, 2026-12-11)

Kevin's ruling on question 1 of `answers_T5b.md`: "Yes, keep it applied." On a gated field, a
value written over a confirmed one is a proposal and nothing more: until the analyst presses
Confirm, `field_value()` returns the confirmed value. Confirm replaces it; a refused Confirm leaves
it; `field_clear()` empties both. A proposal on a field with no confirmed value applies nothing, as
before, and a stale confirmed value is still not used.

- The slot keeps the confirmed value beside the proposal (`applied`). `field_basis()` and
  `field_stale()` read the applied value of each need, so a proposal waiting on a need makes no
  field stale; its Confirm does.
- Setting the confirmed value again while another waits withdraws the proposal, logged as
  withdrawn (the one new kind of log entry). No other way to withdraw.
- The card says the value in use and the value waiting; the chat's FIELDS block and
  `field_next()` count the field as applied.
- Contract rule 13: a proposal over a confirmed value leaves it applied until Confirm, and a
  refused Confirm leaves it too.

A tool that relied on a proposal un-applying a value must be read for what it now shows and
computes between a proposal and its Confirm (`phaseT6_report.md`).

**The `holds` flag (T6 Part B, Kevin's ruling "Yes, as before").** A field definition may set
`holds = FALSE` (default TRUE, the rule above). On such a field a proposal over a confirmed value
takes that value out of use until Confirm, as before T6, and there is nothing to withdraw to. Rule
13 checks both. Five fields set it:

- svysegment `design` and `battery`: everything computed from them (the intervals, the search, the
  domains) is cleared when a new one is proposed, as the card and the chat tell the analyst.
- svysegment `k` and `keep_items`: kept in use, names, scores and domain estimates could be computed
  from the old count or items with nothing beside them saying a new one waits.
- QuestionR `message`: R re-proposes it when the brief changes, and Run must not send a text
  assembled from the old brief.

## 17. A tool may narrow the chat's number check (T7, 2026-12-12)

Kevin's ruling for chaRt, "Yours, not R's facts": a number in the interviewer's reply must be a
value the analyst gave, not a figure from R's facts.

- `mod_chat_server()` takes an optional `evidence` argument. With NULL, the default, the check is
  as it was before T7: a reply's numbers must be found in the system prompt, FIELDS, FACTS, the
  last messages and the analyst's message.
- With a function, `evidence(state)` returns the values a reply's numbers may be, in place of all
  of those. The prompt is the same either way. The retry and "No usable reply" are the same paths;
  only the fault sent back reads `CHAT_UNKNOWN_OWN` instead of `CHAT_UNKNOWN_NUMBERS`.
- The template's smoke test shows the default unchanged, and that its check fails on a copy of
  `chat.R` whose default leaves FACTS out.
- chaRt passes `chart_chat_evidence()`: each field's value in use, a value waiting for Confirm,
  and what the analyst typed in the chat. The other tools pass nothing.

## 18. Every tool interviews; one Approve confirms; start over (T8, 2026-12-13)

Kevin: "The chat should interview the user and fill in the fields. Once filled, it shows it to the
user for an approval." "Approve is confirm." The plan is `phaseT8_plan.md`; what was built, and
where it differs, is `phaseT8_report.md`. Where this section and an earlier one disagree, this
section holds. It is the only flow: the old Confirm button and the `interview` switch are gone.

**The flow, the same in all five tools.**
1. The tool's tab shows its results, its report and the boxes for the analyst's own material
   (`own_box` fields). Every other card is behind one **Fill in by hand** link (`hand_route()`).
   With no key the tab says so first, above the link.
2. The chat interviews, one field at a time, and its `set` replies fill the fields. A gated field
   is only proposed. `field_next()` skips a field whose proposal waits for Approve.
3. When a stage's required fields are filled, R posts one summary in the chat, through
   `chat_tell()`, with no model call and with or without a key: each field's label and its value
   ("waiting for your Approve: Y" for a proposal; an empty optional field is left out), with who set
   it only when the tool did, the proposals last, then what the tool adds (`summary_extra`). A field
   with `composed` is shown as that sentence.
4. Under the conversation a strip holds **Approve** and **Change something**. Approve confirms
   every proposal of the stage and records the approval; the stage's next step needs it to hold.
   Any later change to a value in use ends it, and R posts a new summary that begins "Since your
   last Approve:" and names, without old values, what was added, changed or removed.
5. **Start over** is in the chat's header, and a message that says "start over", "start again",
   "restart", "go back to the beginning" or "begin again" (whole words) brings the same question.
   R asks first; only the strip's Start over resets. Results already shown stay, marked stale.
6. No reply type, `chat_send()` or `chat_tell()` can approve, confirm or start over. There is no
   new reply type; the six stay.

**Field parts (optional), in `R/fields.R`.**
- `own_box = TRUE`: the analyst's own material, in a box that stays on the tab. FIELDS tells the
  chat to point to the box.
- `composed = function(state)`: the tool writes the field from the others. The summary shows the
  sentence it returns in place of the value, FIELDS does not give the value to the chat, Change
  something does not offer the field, and the change line and `approval_missing()` name it only
  when nothing else is listed. An Approve still covers the full value.
- `stage = "<name>"`: which approval the field belongs to; `"all"` by default. Stages come in the
  order they first appear in `APP_FIELDS`, and a stage's summary waits until the stages before it
  are approved and still hold.

**New functions, `R/fields.R`.**
- `approval_rows(fields, state, stage, summary_extra = NULL)`: the summary's rows (id, label, value,
  by, waiting). An element of `summary_extra(state, stage)` named with a field id replaces that
  field's value (what R found in an own box); the rest are rows labelled "R found".
- `approval_ready(fields, state, stage)`: the earlier stages hold, nothing in the stage is stale,
  and each required field that applies is in use or a proposal waiting.
- `approval_snapshot(fields, state, stage)`: the stage's values in use, through `field_value()`.
- `approval_holds(state, fields, stage)`: approved, the snapshot unchanged, and every earlier stage
  holds. Nothing is written when a field changes; the approval just stops holding.
- `approval_pending(fields, state, stage)`: ready, and not approved or with a proposal waiting.
- `approval_changes(fields, state, stage)`: up to three strings, "Added: ...", "Changed: ..." and
  "Removed: ...", of the labels changed since the approval; a field with a proposal waiting is changed.
- `approval_shown(state, stage, rows)`: what the chat module records when it posts a summary.
- `field_approve(state, fields, stage, summary_extra = NULL)`: the analyst's Approve. Refused
  unless the stage is ready and its rows are those of the last summary shown, so an old Approve
  never approves new values. It checks every waiting proposal first and confirms none if one fails;
  else it confirms each through `field_confirm(..., event = "confirmed by Approve")`, stores the
  snapshot and logs "(approval) approved".
- `approval_keep(state, fields, stage)`: after the stage's own step has run on an Approve, the values
  in use are kept as the approval's again (svysegment's recode empties the next comparison's
  fields). It confirms nothing; called only by `chat.R` (rule 14).
- `fields_restart(state, fields)`: every field cleared ("cleared: start over"), every approval and
  summary gone, `state$chat_from` set past the last message, `state$restarts` raised by one,
  "(start over)" logged.
- `hand_route(ns, state, cards, has_key, no_key = HAND_NO_KEY)`: closed, the no-key line (when
  `has_key` is not TRUE) and the link; open, "Back to the interview" and the cards.
  `mod_fields_server()` keeps `state$hand_open`. A tool with no key box gives its own `no_key`
  (SurvAI's public copy).
- Changed: `field_ui(ns, f, state, evidence = NULL, control = NULL)` only proposes, with "Waiting for
  your Approve, in the chat."; `field_confirm(state, fields, id, by = "analyst", why = NULL,
  event = NULL)` stays, for Approve and for chaRt's upload; `analyst_words(state)` reads from
  `chat_from`; `field_next(fields, state)` skips a waiting field.

**`R/chat.R`.**
- `mod_chat_ui(id)`: the header with Start over, the shinychat box, and the strip (`uiOutput`).
- `mod_chat_server(id, state, fields, facts, ask = NULL, max_exchanges = 3L, own = NULL,
  evidence = NULL, stages = NULL, approved = NULL, summary_extra = NULL, gate = NULL,
  box_asks = NULL, go_to = NULL)`. `stages` names each
  stage for the summary's heading and must be named by the stages in order. `approved(stage, state)`
  is the tool's step after an Approve and returns R's line ("Approved." when NULL or empty); if it
  does not fail, `approval_keep()` follows. On a refused Approve the stage's summary is dropped, R
  says why, and the summary is posted again.
- A `set` reply's text is a short acknowledgement: R adds no "Applied to" note, and ends the text
  with the next question unless the reply asks one itself. A refusal, a value already applied and a
  gated proposal still get R's note.
- `go_to(state)` returns NULL or `list(label, tab)`. When nothing waits for Approve and nothing is
  missing, the strip draws that button; pressing it selects the tab and does nothing else.
- Change something asks "Which value do you want to change?" with the stage's labels as
  suggestions; the next message reaches the interviewer with a CHANGE line in FIELDS, and skips the
  tool's own turn.
- The start-over question comes before the tool's own turn and the key check. LAST is built from
  `chat_from` on. FIELDS gains an APPROVAL line per stage and the own-box line; `CHAT_FORMAT`'s
  gate sentence names Approve. `chat_system_prompt(rx = read_reflexes())`.
- Kept from before: `CHAT_NEEDS_KEY` (chaRt's own turn says it), `CHAT_UNKNOWN_OWN`'s wording
  ("waiting for Confirm"), and the helper names.

**Approve and the T6 holds rule (section 16).** The approval is over the values in use. A proposal
waiting on a field that holds leaves the approved value in use, so the approval holds, and R posts a
new summary with the proposal waiting. A proposal on a field with `holds = FALSE` (QuestionR's
`message`; svysegment's `design`, `battery`, `k`, `keep_items`) takes the value out of use, so the
approval ends and the step waits. `field_value()`, `field_set()` and `field_confirm()` are unchanged.

**Each tool's step after Approve.** template: the weighted count. QuestionR: Run is enabled
(Approve confirms `message`; R says where things stand; Run stays the analyst's button, and `go_to`
opens its tab). SurvAI_Expert: the question is asked.
chaRt: what one row is reaches the dictionary, and the charts open. svysegment, four stages
(survey, count, items, groups): the search, the profiles, the refit or the accepted model, the
comparison and the report, each through the same `apply_fields()` and `run_search()` the Fit and
Confirm buttons called; the search is not run again when it is current.

**The contract (`tests/contract.R`), seventeen rules, every one for every tool.**
- Rule 4: no Confirm, Approve, Change something or Start over button outside the shared files.
- Rule 6: a gated field is not applied before Approve on the strip, and is after it.
- Rule 13: the three T6 cases, pressing Approve.
- Rules 6 and 13 skip a gated `own_box` field that another field of its stage needs: chaRt's
  `file`, confirmed by the analyst's own upload.
- Rule 14, the approval is the analyst's: one summary per ready stage, from R, with no model call
  and escaped; no reply, `chat_send()` or `chat_tell()` approves; Approve confirms each proposal
  shown and is logged; a later change ends the approval (the change is made on a field no other
  field needs, so the stage stays ready); a waiting proposal on a field that holds does not; an old
  Approve is refused; a later stage waits for an earlier one. No tool file calls `field_approve()`,
  `approval_shown()` or `approval_keep()`.
- Rule 15, start over is R's: the button and the phrases bring R's question with no model call;
  Keep going changes nothing; Start over empties every field and approval, raises `restarts`, is
  logged, and leaves out of LAST and of the verbatim check everything said before; `chat_send()`
  cannot reset; no tool file calls `fields_restart()`.
- Rule 16, interview first: with a key and the hand route closed, the tab draws no field input
  except `own_box` fields, and again once the analyst's own material is given; that material is
  given before the hand route is opened, so the cards that wait for it draw their fields. With no
  key the tab says so, the shared line or the tool's own, before the link.
- Rule 17, the endpoint: `APP_LLM` is assigned once in `R/llm.R` and at most once in `app.R`, with
  the same parts; `key_var` names a variable; no value looks like a key. The test prints each tool's
  endpoint.

The template's smoke test breaks each new or changed rule on a copy to show it fails.
