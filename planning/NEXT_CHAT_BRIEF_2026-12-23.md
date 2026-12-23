# Brief for the next chat: combine ExpeRt and EstimatoR into one tool, SurvAI

Written 23 December 2026, at the end of the build chat. Paste this whole file as the first message of a new chat opened in `D:\repos\DrSvyR`. It is written to the assistant. It replaces `NEXT_CHAT_BRIEF.md` of 22 December, which is kept for its background.

## Who you are working with

Kevin is a survey methodologist and the sole maintainer. Act as an expert survey methodologist and data scientist who advises him. Give a frank read early, play devil's advocate, state limits without being asked, never invent a function or a citation, label what you verified against what is your judgement, and write plainly. His advice style is in `D:\repos\project_instructions.md`.

Rules he has had to repeat. Do not make him repeat them:

1. **The means are fixed.** Use the R packages `commons` and `btw`, agent skills, and `ellmer`. If a named tool hits an obstacle, stop and ask. Never plan around it silently.
2. **The store is all his**, including the purchased textbook. Do not ask about ownership and do not add "private" labels. The tools use the materials to inform agents and do not show book passages to users.
3. **Do not burn tokens on side specifications.** Build a working slice, test it, then decide what is next.
4. **Prefer the simple solution.** In the build chat the assistant proposed a REST service for the store on Posit Connect, with a database question behind it. Kevin's answer: only two tools need the store, so make them one tool. Look for that kind of answer first.
5. **Models at home.** Tools use only `claude-haiku-5-5` for testing and, when needed, `claude-sonnet-5-6`, through the Claude API directly (`ANTHROPIC_API_KEY`). Never a Claude model through OpenRouter: it is expensive and he already has the API. The judge at home is Haiku 5.5. No paid call by the assistant without his explicit yes; tests at home run on scripted or recorded replies.
6. **Voice.** Nothing a user sees, and nothing the model is told that it may repeat, mentions his coursework, the University of Maryland, UMD, JPSM, Michigan, course codes or assignment names. Analysts at work will not want to see that. The voice is a survey methodology expert who is eager to help while being accurate. The Methodology tab is the one place that may say where the materials come from.
7. **Build workers** are Opus 5.6 (faculty: plans and reviews) and Sonnet 5.6 (postdoc: builds). No Haiku workers.

## The decision that shapes this chat

**Surv_expeRt and Surv_estimatoR become one Shiny tool, in a new folder `SurvAI/`, reading one store bundled in that folder.**

- Two tabs: **Ask** (the expert chat, from `SurvAI_Expert/`) and **Estimate** (design-based estimates and the HTML report, from `Surv_estimatoR/`). Start here and Methodology cover both.
- One copy of the store in `SurvAI/data/store`, loaded once per process. No REST service, no `plumber`, no pin, no second database. The service work was stopped and its files removed.
- Build it as a **new folder**. `SurvAI_Expert/` and `Surv_estimatoR/` stay untouched until the combined tool passes both of their test suites; Kevin then decides when to retire them.
- **No public profile.** SurvAI_Expert must not be connected to Kevin's website. The website has its own separate chat that only answers questions about the project; that belongs to the Home site, not to this tool. Leave out `GREETING_PUBLIC`, `PUBLIC_LABEL`, `PUBLIC_ANSWER_LINE`, `START_WHAT_PUBLIC`, `www/pipeline/voice.md`, the `public` model profile (Llama on OpenRouter) and the public store build.
- Surv_questionR and Home are separate and do not read the store.

Frank limits of this choice, told to Kevin and accepted by his decision:
- One R process now carries both jobs. An estimation run blocks its process (no parallelism, rule 3 of `CLAUDE.md`), so on Connect set Max connections per process to 1. Each process holds the store in memory (about 540 MB by the earlier report; re-measure with the new export).
- If Surv_questionR later needs the measurement shelf of the store, the sharing question comes back.

## What exists now (branch `harness-build`, local, nothing pushed)

| Commit | What |
|---|---|
| `3be2786` | `store/`: the shared store, migrated from SurvAI_Expert without the `private_` split, with the theme tree, aliases, parent sections, design facts, a support signal and a retrieval log |
| `a0a6c54` | `Surv_estimatoR/`: first slice, a mean and a proportion under the declared design |
| `625bcae` | `planning/MAP.md` (draft, not yet approved by Kevin), `planning/checks_2026-12-23/api_notes.md` (verified `commons`, `ellmer`, `btw` calls), the first faculty close |
| `0e611e2` | Estimator fixes: the event of a proportion is honoured and named, the few-clusters caution, the new store is read |
| `d7bccd3` | `SurvAI_Expert/`: new expert voice, source text cleaned of course names before it reaches the model, home profiles moved to the Claude API (reviewed, smoke test passes, never run live) |
| `788ae95` | `embed.R` copied again into `store/R` and `Surv_estimatoR/R` after it changed in SurvAI_Expert, so the md5 guards hold |

`origin/main` is level with local `main` at `07c3490` (pushed 22 December at 23:22, by the local git record). `harness-build` has no upstream. Ask before pushing.

Read first: `CLAUDE.md`, `planning/MAP.md`, `planning/checks_2026-12-23/faculty_close_fix_round.md`, `store/README.md`, `Surv_estimatoR/README.md`, `SurvAI_Expert/README.md`.

### The store (`store/`)
- 473 documents, 10,364 passage ids. Sources (`markdown/`, `catalog/`) and the export (`export/`) are on disk and ignored by git until Kevin decides whether to commit them.
- Test: `Rscript --no-init-file tests/run_all.R` from inside `store/` (9 of 9 pass, about 2.5 minutes, no model).
- Keyword retrieval is identical before and after the migration: right document in the top five for 0.816 of 103 questions (hit@1 0.602, hit@10 0.932, MRR 0.710).
- **Weak point:** finding the right *section*. Formula questions: 0.68 in the top six (n = 31). Plain written questions: 0.17 (n = 36). Design facts added to the query did not help (0.17 against 0.21, not significant), so they are logged but do not widen the search. The support signal does not separate answerable from unanswerable questions (AUC 0.59). The 36 written questions and their labels were drafted by a model and Kevin has not checked them, so these figures could be better or worse than they look.
- Vectors are reused from the old store (`openai/text-embedding-3-large`). The builder never embeds.

### Surv_estimatoR
- R computes every number through `commons` measures in trusted-only mode. Postdoc and faculty roles are plain `ellmer` chats with explicit tool lists; R calls the faculty review and it returns a structured verdict. Skills are in `www/skills/` in btw's folder format. A microdata gate covers results and errors.
- Tests, from inside `Surv_estimatoR/`: `tests/smoke.R` (includes the 17 contract rules), `tests/run_cases.R --out <folder>` (the one command), and 14 `tests/test_*.R`. All pass.
- **Real evidence (scored by R):**
  - NHANES 2015-2016 against NCHS Data Brief 290: all 18 published percentages and all 18 standard errors reproduced at printed precision. With weights only, the percentages still match and 1 of 18 standard errors does.
  - School samples (`survey::api`): mean, SE and margin equal direct `survey` results (stratified 662.29, 9.41; 15 districts 644.17, 23.54; two-stage 670.81, 30.10).
  - 21 planted wrong designs, caught by R alone: 19 when the document gives counts and published figures are typed in; with neither, 13 are missed and wrong numbers are shown for 11. No right design was stopped.
  - Interval coverage (95% nominal, 1,000 samples): stratified 93.6%; 15 districts under the right design 82.8% for a mean; clusters left out 41.6%.
- **Only plumbing:** everything about the postdoc and the faculty reviewer. No model ran. Whether an agent reads a technical report correctly, asks when it should, or catches a wrong design is unknown. `run_cases.R --replies live` exists and has never been run live.
- Nobody has watched the app in a browser. Nothing was tried on Posit Connect.

### SurvAI_Expert (as changed on 23 December)
- Greeting and prompts speak as an expert methodologist; course paths, course codes and assignment names are stripped from the source text before it is sent to the model (pattern-based, so other names can slip through).
- `SHOW_SOURCES` is FALSE. If it is turned on, source windows show stored text unfiltered, including course names. Do not turn it on at work without cleaning the store text.
- Home profile `test` (the default) is Haiku 5.5 and `sonnet` is Sonnet 5.6, on the Claude API with `ANTHROPIC_API_KEY`. `R/pipeline.R` refuses any Claude id on an OpenRouter address. Query embeddings need a separate `SURVAI_EMBED_API_KEY` (an OpenRouter key used only for the OpenAI embedding model the vectors were made with); without it the search runs on keywords. Keywords with re-ranking, which these profiles now run, was never measured.
- **Before rebuilding the store with `SurvAI_Expert/build/store.R` at home, set `SURVAI_EMBED_API_KEY`**, or the new store is likely to come out without its vectors.
- `tests/models.R` and `tests/eval.R` still hold OpenRouter-style Claude ids and are only annotated; repoint them before any paid comparison.
- The changed `embed.R` calls `role_key()`, which is defined in SurvAI_Expert's `R/pipeline.R` only. The copies in `store/` and `Surv_estimatoR/` never reach that line (they search with no key), but the combined tool must carry one definition.
- Kevin's small live check (3 calls on Haiku 5.5, well under a cent by the worker's estimate), from PowerShell with `ANTHROPIC_API_KEY` set: `Set-Location D:\repos\DrSvyR\SurvAI_Expert; $env:SURVAI_PROFILE='test'; & "C:\Program Files\R\R-4.6.1\bin\Rscript.exe" --no-init-file build/ask.R ask "What is the design effect from unequal weighting?"`. It settles whether the compatibility route accepts the requests, whether the key needs a workspace header, and whether the token limits leave room for the model's thinking.
- Unverified by a live call: that the pipeline's OpenAI-style requests are accepted by the Claude API's compatibility endpoint. Anthropic describes that endpoint as a testing layer. The estimator already calls Claude through `ellmer::chat_anthropic`, which is the native route.

## What the merge has to solve (checked on 23 December)

- `R/shell.R` and `R/llm.R` are byte-identical in the two tools. `Surv_estimatoR/R/` also holds byte copies of the store's `retrieve.R`, `memory.R`, `embed.R`, `library_search.R`, `design_facts.R`, `search_log.R`, `support.R`, guarded by an md5 test.
- 78 function names are defined in both tools' `R/` folders, mostly because of those identical copies. `CLAUDE.md` rule 2 forbids two files defining one name, so the combined folder needs one copy of each and a check for the rest.
- **Two search paths.** Ask uses the older `search_library()` with model planning, rank fusion and re-ranking. Estimate's agents use `library_search()` from the new store (sections, design facts, support, log). Decide which Ask uses, and measure before switching: the gold set and `tests/eval.R` exist for that.
- **Two model paths.** Ask sends OpenAI-style requests from its own pipeline. Estimate uses `ellmer` chats. One tool should have one way to reach a model, one key box and one profile setting. `ellmer` is the fixed means.
- **Two page styles.** Ask is a chat page with no fields. Estimate follows the full template (fields in three stages, the interview, the report). SurvAI_Expert is under a reduced contract (shell, llm, css, contract test); the combined tool should be under the full one. Follow `.claude/skills/drsvyr-app/SKILL.md` and copy shared files from `template/` unchanged.
- **One store folder.** `SurvAI/data/store` is filled from `store/export/full` by a copy step and checked by version. `data/` is ignored by git at the root (`/*/data/*`).
- **Both test suites must pass in the new folder**, with no number moved: compare `run_cases.R` results with the build chat's and SurvAI_Expert's `tests/reference_requests.rds`.
- Line endings: git here has `autocrlf=true`. QuestionR and chaRt already fail contract rule 1 because their working copies of `fields.R` and `chat.R` have Windows line endings. A `.gitattributes` rule for the shared files would prevent this in the new tool. It is a root file, so it needs Kevin's yes.

## Order of work

1. **Confirm the ground.** Read the files above. Run the three test suites. Check `git status`.
2. **Show Kevin a one-screen plan for the merge** (tabs, which search Ask uses, the one model path) and get his yes before building. Keep it short.
3. **Build `SurvAI/`** from `template/`, moving Estimate in first (it is already under the contract), then Ask. One store folder, one key box, one set of model profiles (`home`: Haiku 5.5, with Sonnet 5.6 selectable; `work`: filled in at work).
4. **Apply the voice rule** to everything moved, including the estimator's four skill files, which still end with lists of course-named passage ids and are served publicly from `www/`. Move those lists to a test fixture.
5. **Test.** Both suites, the contract, and one browser session of each tab.
6. **Review with Kevin**, then the live test at work.

## Decisions waiting for Kevin

- Approve `planning/MAP.md`, now that two of its tools are one.
- The few-clusters caution fires below 30 design degrees of freedom and says "the margin of error is likely too small". NHANES 2015-2016 has 15, so every NHANES estimate carries it, though coverage was simulated only at about 14 and 197. Choose the threshold and "likely" against "may be". A simulation at 20, 30, 40 and 60 would settle it.
- For a 0/1 column the app now requires the analyst to say which value counts, and does not default to 1.
- A proportion's margin of error is the larger distance to a Korn-Graubard limit, a little larger than many agencies print.
- When a published figure is not reproduced, no estimate is shown until the design is corrected, the figure is corrected, or it is withdrawn with a reason; failed attempts are printed in the report.
- Without a model key the analyst can enter a design by hand and see estimates marked "Not reviewed", but gets no report.
- May the store's sources (markdown and catalog, with the textbook) be committed to the private repository?
- May the NCHS sample-design report (Series 2, No. 184) be downloaded to replace the stand-in design note used in the NHANES tests?
- Will he check the 36 written retrieval questions?
- The "Source code" link in the page header points to `github.com/klinares/drsvyr`. Keep it at work?
- May `harness-build` be pushed?
- At work: base address and model ids, whether those models accept tool calls and structured replies, and a live test of about 6 cases, three times each, reviewer on and off, starting with documents that give no counts.

## This machine

- Rscript is at `C:\Program Files\R\R-4.6.1\bin\Rscript.exe` and is not on the Git Bash PATH. Run with `--no-init-file`.
- The main library still has S7 0.2.2, so `shinychat` and `btw` fail to load there and the apps stop with "Not installed, so the app cannot start: shinychat" (the message is misleading: it is a load failure). Kevin's `install.packages("S7")` on 23 December did not take, because six `Rscript` processes started on 15 December hold `S7.dll`. Until he stops them and reinstalls, start R work with `R_LIBS=C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix`, or in a session:

```r
.libPaths(c("C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix", .libPaths()))
```

- `plumber` 1.3.3 was installed into that side library for the service that was then dropped. It is unused.
- Never stop an R process you did not start.

## Safety rules that always hold

- Never open or print keys, `.Renviron`, `.env`, `api-keys.csv` or `hf_token.txt`.
- Respondent-level data never enters a repository, a log, an error message or a model.
- Never push, force-push, merge to `main` on GitHub or delete a branch without Kevin's yes.
- Never overwrite a file Kevin already has; save a new version under a new name.
- No paid model call at home without Kevin's explicit yes.
