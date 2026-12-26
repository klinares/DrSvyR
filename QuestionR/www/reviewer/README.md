# QuestionR reflexes

Text files that hold QuestionR's rules for reviewing and writing questions. QuestionR is the AI
tool; these files are its AI reflexes. The expertise lives here, not in the model. They are the only
home of the rules: the agent skills in `www/skills/` are made from them. After a change here, run
`Rscript --no-init-file build/make_skills.R` from inside `QuestionR/`; the app will not start while
the skills differ from these files.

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
`btw_tool_skill`. A skill holds no Source line, no Label and no comment. In the three kind files,
rules with no Check line are set apart as for writing only.

| Skill | Made from |
|---|---|
| `question-rules` | core.md |
| `review-questions` | evaluate.md |
| `write-items` | generate.md |
| `edit-items` | refine.md |
| `attitudinal-questions`, `behavioral-questions`, `sensitive-questions` | the file of that kind |
| `survey-mode` | mode.md |

| Job | Skills | CHECKLIST in the message |
|---|---|---|
| Write: the postdoc drafts | question-rules, survey-mode, write-items, the kind's | none |
| Write: the faculty reviewer edits | question-rules, survey-mode, edit-items, the kind's | Check lines of core, generate, the kind's file and the modes, with the draft as JSON |
| Evaluate: the postdoc, a part | question-rules, survey-mode, review-questions, the kinds' | every Check line in force but the instrument checks |
| Evaluate: the postdoc, the whole | the same | the instrument checks only |
| Evaluate: the faculty reviewer | the same | both |

With one or two kinds of question ticked, their skills are required; with all three (or none), the
role loads those the questions call for. A role loads the whole `survey-mode` skill, and is told to
use `any_mode`, the modes in the brief, and `mixed_mode` when there is more than one. The CHECKLIST
is still filtered by the tool to the modes and kinds in force.
