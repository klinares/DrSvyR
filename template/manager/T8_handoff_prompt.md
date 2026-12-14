# Prompt for a new chat: build DrSvyR phase T8 (every tool interviews, one Approve, start over)

Paste everything below the line into a new Claude Code chat opened in `D:\repos\DrSvyR`.

---

You are building phase T8 of DrSvyR, my repository of Shiny tools for complex survey data, in
`D:\repos\DrSvyR`, on the branch `template-engine`. I am Kevin, the analyst and owner. The plan is
written and agreed; your job is to build it, test it, and report. Read this whole prompt before you
touch anything.

## 1. The goal, in my words

> "The chat should interview the user and fill in the fields. Once filled, it shows it to the user
> for an approval. The tool chat should also be able to go back at any time to restart the process.
> The goal for all tools is to have the chat interview the user, act as a survey methodologist, and
> collaborate with the human to create outputs."

> "I tested all of the tools and they still show fields and the user is not being interviewed like I
> have requested. Approve is confirm."

> "I want to change out all the tools at once. Only SurvAI_expert uses openrouter as I will host this
> on shiny.io. Again, the chat is there to interview the user and advise them as a survey
> methodologist expert. The interview leads to filling the fields so that users do not have to unless
> needed. The user still confirms plans."

> "SurvAI_expert will use sonnet-5-5 at work." / "lets use llama4" (for the shinyapps.io copy)

What that means on screen, in every tool:

1. **Interview first, no field form.** The tab shows results, the report, and boxes for the analyst's
   own material only. The chat asks for one thing at a time and advises like an expert survey
   methodologist; what I answer fills the fields behind it. R checks every value and computes every
   number.
2. **One summary, one Approve.** When a stage's required fields are filled, R (not the model)
   posts a read-only summary in the chat: each field's label, its value, and who set it. Under the
   conversation, a strip holds **Approve** and **Change something**. **Approve is the Confirm**: one
   click confirms every proposal in the summary, and the stage's next step (Run, the search, the
   answer, the charts) needs an approval that still holds. Any later change ends the approval, and R
   posts a new summary showing what changed.
3. **Start over** in the chat header on every page, and when I type "start over", "restart", "go back
   to the beginning" and the like. R asks me to confirm, with no model call; on yes it clears every
   field, approval and the chat history the model sees. Results already on the page stay, marked
   stale, and stay in the report.
4. **Fill in by hand** stays as one link on the tab, for when I want it, and first when there is no
   key. Filling by hand ends in the same summary and the same Approve.
5. No model reply, `chat_send()` or `chat_tell()` can approve, confirm or start over. Only my click.

## 2. Read these first, in this order

1. `CLAUDE.md` (repo root): the hard rules. Its layout row about `ui_shell.R` is out of date: every
   tool is now on the shared `app_shell()`.
2. `.claude/skills/drsvyr-app/SKILL.md`: how a tool is built or changed.
3. `template/manager/phaseT8_plan.md` (commit `7d0c3d0`): **the plan you are building.** Sections:
   §1 the flow, §2 the shared engine, §3 endpoints, §4 each tool, §5 Approve and the T6 holds rule,
   §6 start over, §7 proposed reflex text, §8 contract and smoke tests, §9 order of work.
4. `template/manager/DESIGN.md` and `template/README.md`: the shared engine.
5. Each tool's README and STATUS before you change that tool.

## 3. Hard rules (from CLAUDE.md, restated because they bite)

- R is tidyverse style. **No `for` or `while` loops**: use purrr.
- Files in an app's `R/` hold function definitions and constants only. No top-level calls, no
  `library()`, no name defined twice. Test with `shiny::shinyAppDir()`, not `source("app.R")`.
- No parallelism (QuestionR's in-process HTTP calls are the one exception).
- No package scaffolding. Assets in `www/` or `data/` only.
- **Do not change statistical behaviour.** svysegment's EM, start sets, replicate variance and design
  handling stay exactly as they are; Approve calls the same `apply_fields()` and `run_search()` that
  Fit and Confirm call today, in the same order. If a change could move an estimate, stop and tell me.
- Do not invent package functions or arguments; check the installed help.
- **Shared files** (`R/shell.R`, `R/fields.R`, `R/chat.R`, `R/llm.R`, `R/report.R`,
  `www/drsvyr.css`, `www/reflexes/interviewer.md`, `tests/contract.R`) change in `template/` first,
  then are copied byte for byte into each tool. Never edit a shared file inside a tool.
- **Reflex files (`www/reflexes/*.md`) are mine.** I edit them in my Claude project, not by code.
  Section 7 of the plan has proposed text: show it to me, do not write it into the files.
- Small focused commits with clear messages, ending with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Never force-push, never delete
  branches, **ask before pushing**, no merge into `main`, no deploy.
- **No live model calls without my yes**, and say the cost first. Smoke tests make no calls.
- **No key in any file, ever.** Keys come from `.Renviron` (gitignored) or the key box.

## 4. Decisions already made

| Question | Decision |
|---|---|
| Fields on the screen | Hidden behind "Fill in by hand"; the interview fills them |
| Approve vs Confirm | Approve **is** Confirm; one click per stage confirms every proposal shown, including gated fields such as QuestionR's `message` |
| Which tools | All five at once in T8: template/, QuestionR, SurvAI_Expert, chaRt, svysegment |
| Endpoints | svysegment, QuestionR, chaRt, template keep `APP_LLM` (Anthropic, `claude-sonnet-5-5`), unchanged |
| SurvAI_Expert at work | `SURVAI_PROFILE` unset (`work`): Sonnet 5.5 on the work server's OpenAI-compatible route; key in `.Renviron` at work or the key box |
| SurvAI_Expert on shinyapps.io | `SURVAI_PROFILE=public`: OpenRouter, **`meta-llama/llama-4-maverick`** for `worker` and `adviser`, `price = c(input = 0.35, output = 1)`; `embed` stays `openai/text-embedding-3-large` (the public store was built with it); `OPENROUTER_API_KEY` in an `.Renviron` in the staged deploy folder; no key box |
| SurvAI_Expert at home | `SURVAI_PROFILE=test`: `anthropic/claude-sonnet-5.5` on OpenRouter, for comparing |
| Start over and results | Results stay, marked stale, and stay in the report |
| Approve and the T6 holds rule | A proposal waits until Approve. On a field that holds, the confirmed value stays in use until a new Approve. With `holds = FALSE`, the proposal takes the value out of use until Approve |
| Buttons | A strip under the conversation (a chat message cannot hold a button: everything passes `md_text()`) |
| New reply type | None. The six types stay; none can approve, start over or clear a field |

## 5. Open questions: my defaults; ask me to confirm them before the step that needs each

1. **svysegment's search**: it starts on the survey stage's Approve, with the time estimate in the
   summary (the summary is the plan I approve). Ask before step 6.
2. **SurvAI live check** (plan §3, about USD 0.15 to 0.25 on Maverick; the optional Sonnet comparison
   about USD 1 to 1.50 more): write it and dry-run it (`LIVE_DRY=1`); do not run it live until I say
   yes.
3. **Call caps on the hosted SurvAI copy** (`CALLS_PER_WINDOW`, `CALLS_PER_DAY`): leave them; the
   live check's turn count will tell me how much to raise them.
4. **Reflex text** in plan §7 and the rewording of `confirm_is_the_analysts`: show it to me at the
   end; I add it in my Claude project.
5. **The work server**: does it offer both the Anthropic `/messages` route and the OpenAI
   `/chat/completions` route? I answer at work; nothing in T8 depends on it. Making `llm.R` read
   `base_url` from an environment variable (to end the home/work edit for the other tools) is not in
   T8 unless I ask.

## 6. Order of work (plan §9): each commit passes its own tests

1. **Engine and contract in `template/`**: `fields.R` (`own_box`, `stage`, `approval_rows`,
   `approval_ready`, `approval_snapshot`, `approval_holds`, `approval_changes`, `field_approve`,
   `fields_restart`, `analyst_words` from `chat_from`, `hand_route`, `field_ui` proposing only),
   `chat.R` (`mod_chat_ui(interview =)`, the strip, Start over, the summary observer, Change
   something, LAST from `chat_from`, the APPROVAL/CHANGE/own-box lines, `CHAT_FORMAT` naming
   Approve), the css, `contract.R` rules 4, 6, 13 updated and new rules 14 to 17, the template tool
   moved, `template/tests/smoke.R` breaking each new rule to show it fails. While `interview` is off,
   `field_ui()` still draws Confirm, so tools not yet moved still pass.
2. **Copy the shared files into all four tools**, interview off; every tool's smoke test passes. One
   commit.
3. **QuestionR** moved (plan §4.1).
4. **SurvAI_Expert** moved, and the `public` profile switched to Llama 4 Maverick, with README and
   `app.R` comments updated (plan §4.2 and §3).
5. **chaRt** moved (plan §4.4): expect 60 to 100 smoke checks rewritten to press Approve; T7-1 to
   T7-4 unchanged; `reference.rds` rebuilds identically; then the heavy run.
6. **svysegment** moved (plan §4.3): four stages (survey, count, items, groups); read
   `apply_svysegment.R` and `ui_workspace.R` in full first to fix the stage boundaries; the
   documented reference and P2-2 reproduce; P4c-2 and T2a-6 rewritten to press Approve; the full
   search (about three minutes) runs in the background and gives the same result.
7. **Engine cleanup**: remove the old Confirm path and the `interview` switch, copy the shared files
   to all five, run all five smoke tests.
8. **Report**: `template/manager/phaseT8_report.md`, DESIGN §18, and each tool's README/STATUS
   wherever it describes Confirm. Update CLAUDE.md's out-of-date layout row only if I agree.

Run each smoke test from inside the tool's folder: `Rscript --no-init-file tests/smoke.R`. Run long
tests in the background, never in a way that times out.

## 7. Done means

- In each of the five tools, with a key: the tab shows no field input except own-material boxes; the
  chat interviews; R's summary appears; Approve unlocks the next step; a change ends the approval and
  a new summary shows it; Start over clears fields and approvals, keeps results stale and in the
  report, and the chat asks the first question again.
- With no key: the tab says so and offers Fill in by hand first; that route reaches the same summary
  and Approve.
- All five smoke tests and the contract pass; every kept reference reproduces character for
  character; svysegment's estimates are unchanged.
- Nothing pushed, merged or deployed; no live call made without my yes; no key in any file.

## 8. How to report to me

Plain words, short. After each step: what changed, which tests ran and their results (with numbers),
anything that failed or was skipped, and the next step. At the end: what I can try (how to run each
tool), the reflex text for my Claude project, the open questions still waiting on me, and ask before
pushing `template-engine`.
