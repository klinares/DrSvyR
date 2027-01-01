# QuestionR's skills

Each folder here is one agent skill, and its `SKILL.md` is the one home of that skill's rules for
reviewing and writing questions. The expertise lives here, not in the model. There is no second copy
and nothing to run after a change: the app reads these files when it starts.

A `SKILL.md` opens with front matter: `name` (the folder's name), `description` (what the role is
told the skill is for) and `use` (the first line of the skill as a role loads it). The rules follow,
in the format below.

A role does not load the file as written. When the app starts it writes a rendering of each skill to
a temporary folder: the rules as one line each, with no Check, Label, Applies or Source line and no
comment. btw reads the skills from there. The Check lines reach a model only as the CHECKLIST of a
task; Label and Source lines are for people.

The code knows each skill's rules by a short name, used below: `core.md` is `question-rules`,
`evaluate.md` is `review-questions`, `generate.md` is `write-items`, `refine.md` is `edit-items`,
`mode.md` is `survey-mode`, `scales.md` is `response-scales`, and `attitudinal.md`, `behavioral.md` and `sensitive.md` are the three
`-questions` skills.

## Format (the parser is `R/reflexes.R`)

- `# Title` and a `Version:` line near the top.
- `## Persona` (core.md only): one paragraph. Its first sentence opens the message the analyst sees
  and can edit; the rest goes into the `question-rules` skill.
- `## Guidelines`: an optional heading line, then one-line bullets. core.md's go into the message
  the analyst sees; a kind file's (attitudinal, behavioral, sensitive) are added after it for a
  draft. Never in a skill: the Reflexes are the rules, the Guidelines only remind.
- `## Reflexes`: one `### id` per reflex (lower case, underscores), each with one-line fields:
  - `- **When:**` the situation the rule applies to.
  - `- **Say:**` what to do.
  - `- **Never:**` optional, what not to do.
  - `- **Check:**` optional. A yes/no question; the Check lines in force are the CHECKLIST a
    review is given, and a flag must cite one of them.
  - `- **Label:**` optional, at most 6 words, the plain name of the fault the Check finds. Shown to
    the analyst (the bottom line, Criteria applied, the Methodology table). Never sent to a model.
  - `- **Applies:**` optional, a comma list from `attitudinal, behavioral, sensitive, any`. With
    none, a reflex of a kind file applies to that kind and any other reflex to any question.
  - `- **Source:**` optional. Shown on the Methodology page. Never sent to a model.
- `## Instrument checks` (evaluate.md only): reflexes in the same form, whose Check lines go only to
  the turn that reviews the questionnaire as a whole, and to the faculty reviewer.
- `## Prohibitions`: one bullet each.
- `## Output format`: the reply format, sent as written (generate.md, evaluate.md, refine.md).
- HTML comments are notes for people and are stripped before anything is sent.
- No real numbers or real survey items in examples. Use [placeholders].

## Skills, and what each job is sent

The tool writes every message in a fixed order; no model writes one, so the same form gives the same
messages. Blank form fields are left out, not guessed. A role's chat loads its skills with btw's
`btw_tool_skill`. What it loads holds no Source line, no Label and no comment. In the three kind files,
rules with no Check line are set apart as for writing only.

| Skill | Short name |
|---|---|
| `question-rules` | core.md |
| `review-questions` | evaluate.md |
| `write-items` | generate.md |
| `edit-items` | refine.md |
| `attitudinal-questions`, `behavioral-questions`, `sensitive-questions` | the file of that kind |
| `response-scales` | scales.md |
| `survey-mode` | mode.md |

| Job | Skills | CHECKLIST in the message |
|---|---|---|
| Write: the postdoc drafts | question-rules, survey-mode, response-scales, write-items, the kind's | none |
| Write: the faculty reviewer edits | question-rules, survey-mode, response-scales, edit-items, the kind's | Check lines of core, generate, the kind's file, the scales and the modes, with the draft as JSON |
| Evaluate: the postdoc, a part | question-rules, survey-mode, response-scales, review-questions, the kinds' | every Check line in force but the instrument checks |
| Evaluate: the postdoc, the whole | the same | the instrument checks only |
| Evaluate: the faculty reviewer | the same | both |

With one or two kinds of question ticked, their skills are required; with all three (or none), the
role loads those the questions call for. A role loads the whole `survey-mode` skill, and is told to
use `any_mode`, the modes in the brief, and `mixed_mode` when there is more than one. The CHECKLIST
is still filtered by the tool to the modes and kinds in force.

## Adding a skill

A new skill is one folder with one `SKILL.md`, and six places in the code that must learn its name.
Draw the rules from the library (`store/`), and cite each source as `Library Dxxx, title`.

1. `www/skills/<name>/SKILL.md`: front matter, then the rules in the format above.
2. `R/reflexes.R`: add it to `SKILLS` with a short file name, and to the files a step reads.
3. `R/roles_questionr.R`: add it to `skills_for()`, as required or as one a role may load, and
   raise `ROLE_MAX_LOADS` if a job can now load more.
4. `R/ui.R`: give it a plain name in `REFLEX_GROUP_NAMES`, for the Methodology page.
5. `www/methodology.md`: say what the new rules are and where they come from.
6. `tests/smoke.R`: add its checksum to `REFLEX_SHA`. Then run `tests/make_reference.R write`,
   and the five test files.

A new skill changes what the reviewer is sent, so measure it before relying on it
(`tests/GOLD_COMPARISON.md`).

## Planned

- **Sensitive questions by country.** What is sensitive differs by country, so this skill would be
  loaded by the Country field of the brief, not by the kind of question. Two things to settle first:
  whether it is one skill with a rule set per country or one skill per country, and what a role
  loads when the country is "not known". A rule here states a fact about a country, which the
  other skills never do, so every rule needs a source in the library and a date.
- **Item bank.** Once the database exists, the roles get one more tool beside `btw_tool_skill`: a
  search of the bank for questions already fielded on the construct. A review can then say that a
  question matches or departs from a fielded one, and a draft can start from one. The bank's rows
  are questions, never respondents' answers. `write-items` already reminds the analyst to look for
  earlier questions; the tool would do that search.
