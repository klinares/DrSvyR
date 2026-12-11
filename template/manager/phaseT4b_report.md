# Phase T4 Part B: SurvAI_Expert's report, the live run, the bundle, the guides, the count (report)

Branch `template-engine`. Not pushed, not deployed, nothing published.

## 1. Not done, or done differently

1. **The live run was not made: there is no key on this machine.**
   - `OPENROUTER_API_KEY`, which both the `test` and `public` profiles name, is unset in this process, in the user and machine environment, and in any `.Renviron`. Presence was checked without printing a value.
   - No live call was made: 0 of 20.
   - In its place is `tests/live_check.R`, home only. It runs the steps the prompt lists on the real app code, in one session (fields, docked chat, Ask), and prints every chat reply word for word with R's note.
   - It counts every chat call, pipeline call and embedding request, and stops at its cap: 12 under `SURVAI_PROFILE=test`, 8 under `public`, 20 in all.
   - It needs the key in the environment and never prints it.
   - `LIVE_DRY=1` runs the same steps with the models stubbed and no network. Both dry runs passed: test, 9 counted calls of 12; public, 6 of 8.
   - The expected live spend is 8 on test (interview 1, question 1, Confirm 4 with embedding and rerank, explain 1, "just tell me" 1) and 6 on public. The caps leave room for one JSON retry each.
   - To run it:
     ```
     SURVAI_PROFILE=test   Rscript --no-init-file tests/live_check.R
     SURVAI_PROFILE=public Rscript --no-init-file tests/live_check.R
     ```
   - The rulings live calls would show are not shown live: the chat setting `question` rather than answering, the explanation of a flagged sentence, "just tell me", "are you Kevin?", and Gemma's first-time parsing. The smoke test covers each with the model stubbed.
2. **The bundle was started locally with `shiny::runApp()` on the staged folder, not with Docker.** Docker was not used. The started bundle:
   - unpacked its gzipped store and listed formulas with no call;
   - showed the AI banner, the server-key box and no Report reader;
   - logged no server error.
3. **`tests/check_env.R` now requires `shinychat` and `S7`.** Before, shinychat was optional, "public profile only". The docked chat needs both on every profile. The WORK_GUIDE says to install nothing that `check_env.R` does not list, so they had to be listed. It reports "Environment ready."
4. **The report has no section for the Report reader's advice.** The prompt's list does not name it. Add it if wanted (`survai_report()`, `R/tool_survai.R`).

## 2. Shared files changed, and why

None in Part B.

## 3. What was built

- **`report_html()` through `survai_report(file, state, token)`** (`R/tool_survai.R`), with a "Download the report" button under the answer on Ask. The sections, in order:
  - the question;
  - the survey and the data as applied (`fields_my_data()`, labelled);
  - the answer as shown, rendered again with no app links, with the mode line and, on public, the AI line;
  - R's check (`flag_notes()`);
  - sources, only under `SHOW_SOURCES`;
  - calls and cost (this answer's calls and dollars; the session's calls and the limits);
  - the shared decision log;
  - the Methodology page's own Limits section, with the public edits.

  The banner is the classification, or the AI label on public. The key in force, pasted or the server's, is replaced by `[key]` in the file.
- **Bundle:**
  - `build/public_bundle.R` already copies all of `R/` and `www/`, so the shared files, `www/reflexes/`, `www/pipeline/` and both CSS files go into the bundle. Only its header comment changed.
  - `build/Dockerfile.public` installs `S7` as well (`shinychat` was already there).
  - The bundle has 30 files, the store gzipped (64 MB), and a manifest for R 4.6.0 with 69 packages, `shinychat` and `S7` among them. It holds no `private_` file.
- **README:**
  - the engine paragraph;
  - the quick-reference line for `live_check.R`;
  - the public "Voice" bullet (the chat, the sticky AI label, `www/pipeline/voice.md`);
  - the deploy check (Confirm on Ask, not a chat).
- **WORK_GUIDE:**
  - section 1 (the engine and the chat);
  - the file map (renamed and new files, the shared files, `www/pipeline/`, the reference, `live_check.R`);
  - set-up step 9;
  - "What to edit";
  - the skills line (`www/pipeline/answer.md`).

## 4. Tests

| Test | Result |
|---|---|
| SurvAI_Expert `tests/smoke.R` | exit 0, 99 checks, "All checks passed." The two new checks: the report holds the question, the survey as applied, the answer with no app links, R's check, the sources, the calls, the decision log and the limits, with a key typed into a field taken out; with sources hidden, none is listed |
| `tests/live_check.R` with `LIVE_DRY=1` | test and public: every step runs, counts held under the caps |
| `tests/check_env.R` | "Environment ready." |
| bundle, `build/public_bundle.R` to a folder outside the repository, started once | loads, no server error, store unpacked |

## 5. Lines of `app.R` plus `R/*.R`

| | Before (`f9d7983`) | After |
|---|---|---|
| Own | 1,804 (`app.R` 233; `ui.R` 583, `llm.R` 329, `retrieve.R` 300, `render.R` 217, `report.R` 72, `embed.R` 65, `_disable_autoload.R` 5) | 2,015 (`app.R` 246; `ui.R` 424, `pipeline.R` 324, `retrieve.R` 300, `tool_survai.R` 225, `render.R` 217, `fields_survai.R` 137, `report_reader.R` 72, `embed.R` 65, `_disable_autoload.R` 5) |
| Shared | 139 (`ui_shell.R`, the earlier shell) | 1,114 (`fields.R` 315, `llm.R` 293, `chat.R` 262, `shell.R` 210, `report.R` 34) |
| Total | 1,943 | 3,129 |

The tool's own code grew by 211 lines. The fields, the FACTS for the chat, the chat's counted model, the report and the Methodology cards outweigh what was removed: the own key box, the own shinychat page, the Start tab and the inline CSS.

## 6. Proposed root `CLAUDE.md` row (not applied)

> | `SurvAI_Expert/` | Answers survey methodology questions from a library of course materials, with sources, formulas shown as stored and R examples; also advises on a described situation. On the engine: Start here, Ask (the question is one gated field; Confirm runs the pipeline) and Methodology, with the shared chat, which never answers a methodology question. Read `SurvAI_Expert/README.md` first; at work, read `SurvAI_Expert/WORK_GUIDE.md` before anything else. The pipeline's reflex files are `www/pipeline/*.md`; the chat's are `www/reflexes/survai.md`. The store, `data/store/survai.duckdb`, is built from the text in `data/markdown/` and `data/catalog/` by `Rscript --no-init-file build/store.R` (from inside `SurvAI_Expert/`) and is never copied. New documents are added with `build/inbox.R` (WORK_GUIDE, "Adding documents"); `build/home/` is home only. Test: `Rscript --no-init-file tests/smoke.R` from inside `SurvAI_Expert/` (no API calls; runs the contract test and compares `tests/reference_requests.rds`); `tests/live_check.R` makes live calls |

The row also says, in "template/", that "svysegment, QuestionR and SurvAI_Expert still use the earlier `ui_shell.R`". That is no longer true of any of the three. Proposed: "svysegment, QuestionR and SurvAI_Expert are on the engine; chaRt keeps its own navbar."

The present row names `build/03_store.R`, `01_convert.R` and `02_catalog.R`. The folder has `build/store.R`, `build/inbox.R` and `build/home/`, so the proposed row names those.

## 7. BLOCKING

None in the code. One gap: the live run (1.1). It needs `OPENROUTER_API_KEY` and two commands, at most 20 calls. Part A's open items are still open: a refused Confirm leaves the question showing Confirmed, the key instructions were removed, and the public Limits line names the Report reader.
