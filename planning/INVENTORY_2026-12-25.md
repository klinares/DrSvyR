# Repository inventory, 25 December 2026

Taken on branch `harness-build` at `b25301f`, before the removals in section 1. Counts are tracked files.

## What each folder is

| Folder | Files | R scripts | Lines of R | Status |
|---|---|---|---|---|
| `SurvAI/` | 145 | 73 | 23,577 | **Kept.** The one tool, shown as Surv_ExpeRt |
| `svysegment/` | 42 | 28 | 12,444 | Kept |
| `QuestionR/` | 70 | 17 | 6,493 | Kept, in development |
| `template/` | 24 | 12 | 4,189 | Kept: the starting point for a new tool, and the home of the shared files |
| `store/` | 35 | 24 | 2,885 | Kept: builds the library `SurvAI/` reads |
| `Surv_estimatoR/` | 108 | 53 | 17,706 | **Removed**: superseded by `SurvAI/` |
| `SurvAI_Expert/` | 587 | 29 | 10,526 | App **superseded**; its `data/` (492 files) is still the source of the library |
| `planning/` | 181 | | | Mostly finished history |
| `home/`, `images/` | 10 | | | Kept |

## 1. Removed on 25 December (260 files)

| What | Files | Evidence |
|---|---|---|
| `Surv_estimatoR/` and its banner image | 109 | No file outside it and `planning/` read it. Of its 105 files in `R/`, `tests/` and `www/`, 69 are in `SurvAI/` byte for byte and 35 are there in a later version. The one not carried over is `www/estimator.css`, replaced by `www/survai.css` |
| `planning/checks_2026-12-22/`, `planning/r_checks/`, `planning/NEXT_CHAT_BRIEF.md` | 134 | Checks for work that is finished; the 23 December brief replaced the 22 December one |
| `template/manager/phaseT5b_report.md`, `phaseT5c_report.md` | 2 | Finished phase reports, named by no other file |
| `SurvAI_Expert/manager/` and `SurvAI_Expert/WORK_LAUNCH.md` | 8 | Phase reports and a launch note for the old app |
| `SurvAI_Expert/inbox/done/*.pdf` | 7 | About 20 MB. The text of each is already in `data/markdown` |
| Function `md_page()` in `QuestionR/R/ui.R` | | Called nowhere. QuestionR's smoke test passes after (109 checks) |
| Five entries in `.claude/launch.json` | | They started the old expert app, chaRt and two scratch folders that no longer exist |

Kept after a second look:

- `planning/earlier_plan/` (10 files): `planning/MAP.md` and two `SurvAI/R/` files point to it for the
  report rules and the specification.
- `app_plot_colours()` in the shared `R/shell.R`: `svysegment/R/plots.R` uses it.
- `store_private_docs()` in `R/retrieve.R`: `SurvAI_Expert/` still calls it, and the copies in `store/`
  and `SurvAI/` are held identical by a test. It goes when `SurvAI_Expert/` goes.

All of it is in git history at `b25301f` and before.

On disk but not in git, left alone: `chaRt/tests/live_replies.rds` (already copied to `D:\repos\chaRt`),
`SurvAI_Expert/.Rhistory`, `svysegment/.Rhistory`, `SurvAI_Expert/rsconnect/`.

## 2. Can go after one small change

**`SurvAI_Expert/`** (587 files, 790 MB on disk). Three things still read it:

- `store/build/migrate.R` and `store/build/build.R` copy its `data/markdown`, `data/catalog` and the
  search vectors in `data/store/mem/full`.
- Eight `store/tests/` scripts compare the store with it.
- `SurvAI/tests/test_read.R`, `test_roles.R` and `test_voice.R` open it.

The change: track the documents and catalog in `store/` itself (they are ignored there today), point the
three `SurvAI/` tests at `SurvAI/data/store`, and retire the store tests that only prove the migration
was faithful. After that the whole folder goes.

## 3. Out of date, to fix and not delete

- `README.md` at the root lists `SurvAI_Expert` and has no row for `SurvAI/`.
- `CLAUDE.md` and `.claude/skills/drsvyr-app/SKILL.md` still name `SurvAI_Expert` as a tool.
- `images/make_banners.py` still draws a banner for `SurvAI_Expert`.
- `.gitattributes` names `SurvAI_Expert/data/...`; it moves with the documents.

## 4. Looked unused but is not

- The 27 `tests/cases/*.yaml` in `SurvAI/` are read by folder, not by name.
- Test scripts such as `SurvAI/tests/test_find.R` and `svysegment/tests/llm_check.R` are run by hand.
- `chat_send()` and `start_words()` in the shared files are called only by tests; they are part of the
  contract the tests hold, so they stay.
- `planning/research/` (32 files) is background reading for the design, not finished checks. Kevin's call.

## 5. Branches

`harness-build` is 73 commits ahead of `main`, and `main` has nothing `harness-build` lacks, so `main`
can be moved forward without a merge commit. GitHub's `main` is at `07c3490`, the same as the local one.

Already inside `harness-build`, so deleting them loses nothing: `phone-workspace`, `repo-cleanup`,
`survai-chat-first`, `survai-hybrid`, `survai-memory-store`, `template-engine`.
Not inside it: `survai-expert` (`c7b0245`, "drop local models; tagging moves to OpenRouter").
