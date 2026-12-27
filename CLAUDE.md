# DrSvyR

A repository of Shiny apps for complex survey data. Each app is a
self-contained folder at the top level; `svysegment/` is the first and
`QuestionR/` the second. There is no R package any more.

## Layout

| Path | What it is |
|---|---|
| `README.md` `.gitignore` | Shared by every app |
| `svysegment/app.R` | Settings, `library()` calls, masking checks, sources `R/`, state (`new_state`), `ui`, `server`, `shinyApp(ui, server)` |
| `svysegment/R/` | 20 files of function definitions only, plus the empty `_disable_autoload.R`: the shared chat, fields, llm, report and shell, and svysegment's own ai_reflexes, apply_svysegment, core, data, engine, fields_svysegment, interview_svysegment, llm_svysegment, model, plots, report_bundle, results, ui_data, ui_help, ui_workspace. Sourced flat, alphabetically, by `app.R` |
| `svysegment/R/ui_help.R` | The "Start here" tab, in cards, and the content of the Methodology tab |
| `template/` | Not a tool: the starting point for a new one, and itself a small working tool (a weighted count). Read `template/README.md`; the design is `template/manager/DESIGN.md`. The shared files (`R/shell.R`, `R/fields.R`, `R/chat.R`, `R/llm.R`, `R/report.R`, `www/drsvyr.css`, `www/reflexes/interviewer.md`, `tests/contract.R`) are the same bytes in every tool that is under the contract; change them in `template/` first. Each tool holds its own copy, because Connect uploads one app folder. A tool's own code is `app.R`, `R/fields_<tool>.R`, `R/tool_<tool>.R`, `www/<tool>.css`, `www/reflexes/<tool>.md`. Test: `Rscript --no-init-file tests/smoke.R` from inside `template/` (no API calls; runs the contract test and breaks each rule to show it fails); `tests/live_check.R` makes real calls. svysegment, svymeasurement, QuestionR and SurvAI each hold a copy of the shared files; SurvAI_Expert holds only `R/shell.R`, `R/llm.R`, `www/drsvyr.css` and `tests/contract.R`, because its page is a chat of its own with no fields and no interview |
| `svysegment/www/reports/` `svysegment/www/logo/` | Method report PDF and office logo. Shiny serves `www/` at the site root |
| `svysegment/data/` | LAPOP Ecuador 2023 demo `.sav`, found by `demo_survey_path()` |
| `svysegment/tests/smoke.R` | Smoke test, kept out of the bundle by `.rscignore` |
| `svymeasurement/` | The confirmatory factor analysis tool, built from svysegment and laid out the same way: `app.R`, `R/` (the shared files and its own ai_reflexes, apply_svymeasurement, core, data, engine, fields_svymeasurement, interview_svymeasurement, llm_svymeasurement, model, plots, report_bundle, results, ui_data, ui_help, ui_workspace), `www/`, `data/` (the same demo `.sav`), `tests/`. Read `svymeasurement/README.md`; the design is `svymeasurement/manager/DESIGN.md`. Settings at the top of `app.R` are svysegment's (`APP_CLASSIFICATION`, `APP_MAX_UPLOAD_MB`, `APP_LOGO`, `APP_OFFICE`, `APP_SOURCE_URL`); `SVYMEASUREMENT_MODEL` names another model for every call. Tests, from inside the folder: `tests/smoke.R` (no API calls, runs the contract test; rule 13 is a known failure), `tests/state_check.R`, `tests/pages_check.R`, `tests/engine_check.R` (13 minutes). On this machine they need `R_LIBS=C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix`, because the main library's S7 is too old for shinychat |
| `QuestionR/` | An AI reviewer and item writer for questionnaires: Evaluate questions and Write questions, done by a team of two roles (`www/roles/postdoc.md`, `faculty.md`, `R/roles_questionr.R`) that load agent skills with btw. Read `QuestionR/README.md` first. The reviewer's rule files, `www/reviewer/*.md`, are checksummed in `tests/smoke.R` and are edited in the Claude project, not by code. The skills in `www/skills/` are generated from them by `Rscript --no-init-file build/make_skills.R` (from inside `QuestionR/`) and never edited by hand; the app stops at start when they differ. The other tests are `tests/test_skills.R`, `test_roles.R`, `test_write.R` and `test_review.R` (no API calls). At home, `QUESTIONR_MODEL=claude-haiku-5-5` sets every role's model. `tests/` is home only. Test: `Rscript --no-init-file tests/smoke.R` from inside `QuestionR/` (no API calls); `tests/llm_check.R review30` or `gold` make live calls |
| `SurvAI/` | Surv_ExpeRt: one page and one chat that answers survey methodology questions from the store and computes design-based estimates from a survey file, with a team of roles (`www/roles/`, `www/skills/`, `R/roles.R`) and one Approve. Read `SurvAI/README.md` first. It holds a copy of every shared file. Its library is `data/store`, made from `store/` by `Rscript --no-init-file build/copy_store.R` (from inside `SurvAI/`) and not in git; run it once before the tests. Test: `Rscript --no-init-file tests/smoke.R` from inside `SurvAI/` (no API calls; the README lists the other tests). Live calls at home use Haiku 5.5, or Sonnet 5.6 when needed, on the Claude API only |
| `store/` | Not a tool: the survey methodology library the tools read. Read `store/README.md`. Its search code (`R/retrieve.R`, `memory.R`, `embed.R`, `library_search.R`, `design_facts.R`, `support.R`, `search_log.R`) is copied byte for byte into `SurvAI/R/`; change it in `store/` first. Rebuilding it still reads `SurvAI_Expert/` |
| `SurvAI_Expert/` | The earlier question-answering app, replaced by `SurvAI/`. Kept only because `store/` is rebuilt from its documents and three of SurvAI's tests (`test_read`, `test_roles`, `test_voice`) open `../SurvAI_Expert`. Do not build on it. At work, read `SurvAI_Expert/WORK_GUIDE.md` |

## svysegment settings (top of app.R)

- `APP_CLASSIFICATION`: the default answer to the chat's "Report classification" question. No banner is drawn on the screen or in the report.
- `APP_MAX_UPLOAD_MB`: largest upload; sets `shiny.maxRequestSize`.
- `APP_LOGO`, `APP_OFFICE`: logo file in `www/logo/` and optional office name.
- `options(bitmapType = "cairo")`: Connect has no X11.
- `APP_PACKAGES`: packages used as `pkg::fn()`; a missing one stops startup.
- The LLM endpoint is `WISE_LLM` in `R/llm.R`; what the writing model knows, may say and how it words the report is `www/ai_reflexes.md` (markdown, parsed by `R/ai_reflexes.R`).

## Hard rules

1. R code is tidyverse style. NEVER use `for` or `while` loops. Use purrr
   (`map`, `map_dbl`, `walk`, `imap`, `reduce`, `detect`, `keep`/`discard`).
2. Files in an app's `R/` contain only function definitions and constant
   assignments. No top-level calls, no `library()`. No two files may define
   the same name: alphabetical sourcing would silently pick a winner. `R/` is
   sourced into the global environment but `runApp()` runs `app.R` in its
   own, so `R/` cannot see objects made in `app.R` unless `app.R` assigns
   them to `globalenv()` (as it does `APP_CLASSIFICATION`). Test by loading
   with `shiny::shinyAppDir()`, not `source("app.R")`, which hides this.
   `R/_disable_autoload.R` stops Shiny auto-sourcing `R/` as well, which
   would load every function twice and run the server on the other copy.
3. No parallelism: no future, furrr, parallel, mirai. (Exception, for QuestionR's model calls only: several HTTP requests may be in flight at once inside the one R process, with no extra R processes and no new package.)
4. No package scaffolding: no DESCRIPTION, NAMESPACE, `system.file()`, or
   installed-package assumptions.
5. Assets go in the app's `www/` (served) or `data/` (read from
   `getwd()/data`). No `addResourcePath()`, no new asset folders.
6. Do not change statistical behaviour (EM, start sets, replicate variance,
   design handling) unless asked. If a change could move an estimate, stop
   and say so.
7. Do not invent package functions or arguments. Check the installed help or
   say you are unsure.
8. Small focused commits with clear messages. Never force-push, never delete
   branches, ask before pushing.
9. Building or changing a tool: follow `.claude/skills/drsvyr-app/SKILL.md`, and do not edit a shared file inside a tool.

## Run, test, publish (from the repository root)

```r
shiny::runApp("svysegment")
rsconnect::deployApp("svysegment", appName = "svysegment")
```

Headless: `Rscript --no-init-file -e "shiny::runApp('svysegment', port = 8765, launch.browser = FALSE)"`.
`--no-init-file` keeps a personal `.Rprofile` out, as on Connect.

Smoke test, run from inside `svysegment/`: `Rscript --no-init-file tests/smoke.R`.
It sources `app.R`, runs a small `search_sizes()` on the demo data, checks
`plot_data_uri()`, then times a full-size search (about 3 minutes).

Publishing uploads everything in the app folder that its `.rscignore` does not
list. The full search blocks its R process, so in Connect's Runtime settings
set Max connections per process = 1 and size Max processes to memory.
ExtendedTask would need mirai (rule 3), so it is not used.
