# DrSvyR: one template, one engine, every tool

Version 0.1, 2026-12-10. Written by the manager from Kevin's instruction of the same day. Built
by Claude Code one phase at a time; each phase ends with a report in `template/manager/` that
the manager reviews before the next starts. Claims about method are marked (a) consensus,
(b) defensible but contested, (c) the manager's inference.

## 1. What Kevin asked for

Every tool except inteRn follows one structure and one theme, and the template forces it. The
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
| Scope | All tools except inteRn |
| The chat | It interviews the analyst and fills the fields. R checks every value. Anything that changes an estimate waits for one confirm click by the analyst |
| Enforcement | Identical copies of the shared files in each tool, plus a contract test that fails when a copy drifts or the structure is broken. A Claude skill in the repository tells Claude how to build and check a tool |
| Order | The template first, then svysegment as the pilot, then QuestionR, SurvAI_Expert, and chaRt last |
| Model | Claude Sonnet 5.5 is the only model |
| Phone interviewer assignment | Will not be known; wording stays cautious |
| Classification | Set at work through `APP_CLASSIFICATION` |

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

Around all three, the same in every tool: the classification banner, the bar, the theme, and
the chat docked on the right.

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

The Confirm button is drawn by the shared code only. A tool cannot draw its own.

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
   presses Confirm on the card. The chat cannot press it and is told so.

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
the analyst confirmed it. The shared `report_html()` writes one HTML file: the classification
above and below, what the tool computed in the order the tool declares, the decision log, and the limits from the
Methodology page. The report is the only download.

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
changing any DrSvyR tool except inteRn), to copy `template/` and never edit a shared file
inside a tool, how to declare fields, how to write a tool's reflexes, and to finish with the
contract test passing. It points at this file for the contract; it does not repeat it.

Two things to check before writing it: `.claude/` is untracked today, and
`SurvAI_Expert/build/skills.R` rewrites `.claude/skills/`. The skill must not be ignored by git
or deleted by that script.

## 8. Risks to the method, and what guards against each

1. **The analyst agrees with whatever a confident expert proposes.** People over-accept
   automated advice. (a) For a gated field the card shows R's own check results beside the
   proposal (for a design, the checks table), and the chat must name one alternative. Confirm
   is on the card, beside R's evidence, not in the chat. (c) that this is enough.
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
