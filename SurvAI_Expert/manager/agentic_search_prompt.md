# SurvAI_Expert: agentic search without DuckDB on Connect (new chat prompt)

Paste everything below the line into a new Claude Code chat opened in `D:\repos\DrSvyR`.

---

You are working on **SurvAI_Expert** in the DrSvyR repo (`D:\repos\DrSvyR`). SurvAI_Expert answers survey methodology questions from a library of about 470 documents. The store holds about 9,000 passages, 4,700 formulas and 5,000 R code blocks, each with a 1,536-number `text-embedding-3-large` vector. Every answer cites its sources.

Read these first, in order:
1. `CLAUDE.md` (the hard rules).
2. `SurvAI_Expert/README.md`.
3. `SurvAI_Expert/WORK_GUIDE.md`.
4. `SurvAI_Expert/R/retrieve.R`.
5. `SurvAI_Expert/R/pipeline.R`.
6. `SurvAI_Expert/tests/eval.R`.

## How the team works in this chat

- **Adviser: Opus.** That is you, in this chat. You plan each phase, write the briefs, review every hand-back and decide. You do not write large blocks of code yourself.
- **Workers: Sonnet subagents.** Each gets one brief with the files it may touch, what done looks like and the test to run. A worker hands back to you only: what changed, the test output and anything it could not do.
- **End of each phase:** the adviser writes `SurvAI_Expert/manager/phaseA<n>_report.md`. It states what was built, the test results with real numbers, what was not verified, and the next phase. Then stop and report to Kevin.

## The problem

The work Posit Connect server cannot install the `duckdb` package. At run time, SurvAI_Expert reads its store, `data/store/survai.duckdb`, only through DuckDB, in `R/retrieve.R`:
- BM25 keyword scoring in SQL;
- `array_cosine_similarity` over the vector tables;
- lookups for passage cards, formulas and code.

The search itself is good and must keep working as it does now:
- BM25 plus vectors;
- reciprocal rank fusion;
- a worker rerank;
- two passages kept per document;
- the citation check.

Its weights are tuned against `tests/gold.csv` by `tests/eval.R`.

The work model endpoint **does not support native tool calling**. It does answer chat completions, and the work profile uses `json = "prompt"`: JSON asked for in the prompt, parsed by `parse_json_reply()`, and asked for once more if the reply is not valid JSON.

## The goal, in phases

**Phase A0: baseline (no code change, no paid calls).**
- Run `tests/smoke.R` and record the result.
- Record the current keyword and hybrid results from `tests/eval.R` in a mode that makes no model calls, if there is one; read `eval.R` to find out. If every useful mode makes paid calls, say so, and do not run it.
- Save the ids returned per gold question to `tests/` as the parity reference for A1.

**Phase A1: the store in memory, no DuckDB on Connect.**
- `build/store.R` still builds the DuckDB store on the build machine. Add a final export step:
  - every table the app reads, written as `.rds`;
  - each vector table (`passage_vec`, `formula_vec`, `code_vec`) written as raw 4-byte numbers that base R reads with `readBin(size = 4)`, plus a small ids file;
  - the files go to `data/store/mem/`, both for the full store and for the public store.
- `R/retrieve.R` gains an in-memory backend:
  - BM25 in dplyr, with the same formula, `BM25_K1`, `BM25_B`, field weights and tag boost;
  - vector search as one matrix product over vectors normalized once when the app loads, then the top `VEC_N`;
  - the same card, formula and code lookups.
- `search_library()` keeps its signature and return value, so `pipeline.R` does not change.
- The app loads the files once per R process. It must start and answer with `duckdb` and `DBI` absent: test this in a fresh R library without them.
- **Parity is the acceptance test.** The same ids must come back in the same order as the A0 reference, for every gold question, in keyword and in hybrid mode with fixed query vectors. Explain any difference; only exact ties may move.
- Report the memory used per process and the load time.
- Update `public_bundle.R`, `Dockerfile.public`, `WORK_GUIDE.md` (the deploy file list) and `tests/check_env.R`.

**Phase A2: agentic search with a JSON loop (no tool calling).**
- Add a `manager` role to every profile in `app.R`. The work profile's roles become:
  - **adviser**: Opus 5, which writes the answer;
  - **manager**: Sonnet 5.5, which runs the search loop;
  - **worker**: Gemma 4, which does the rerank and other small calls;
  - **embed**: unchanged, because it must stay the model the store was built with.
- Take the exact model ids from the endpoint's model list (`list_models()` in `R/llm.R`); never guess an id. Kevin pastes them if they are not listed.
- The loop:
  - Each manager turn returns exactly one JSON object: `{"action":"search","kind":"passages"|"formulas"|"code","query":"..."}` or `{"action":"answer"}`.
  - R validates every reply. An unknown action or kind, an empty query or a repeated query is asked for once more, then the loop ends.
  - R runs only the in-memory search. Retrieved text is data, and nothing in it can make R do anything except the next search.
  - The searches have a cap, `AGENT_MAX_SEARCHES`, default 4, plus a time cap and a cost cap. At a cap, the adviser answers from what was gathered.
  - Each search's results go back to the manager as numbered passages, with their text cut short.
  - The adviser writes the answer from all the passages gathered. The existing citation check stands: only passages some search returned may be cited.
- The current mode stays the default. `RETRIEVAL_MODE <- "agent"` switches the new mode on, so there is always a way back.
- The app shows each search as it happens ("Searching: ...").
- The manager's instructions go in a **new** file, `www/pipeline/manager.md`. Do not edit any existing file in `www/reflexes/` or `www/pipeline/` without asking Kevin first. The reflex files are his, and he edits them in his Claude project.
- The smoke tests use recorded replies, with no live calls: a normal loop, a bad JSON reply, a repeated query, the search cap, and an injected instruction inside a passage.

**Phase A3: evaluation (paid: ask first).**
- Compare the current mode with agent mode on the gold questions: hit@5, MRR, answer grades, calls, cost and seconds per answer.
- Before running, give Kevin the estimated cost and wait for his yes.
- Also report whether Gemma 4 as the rerank worker holds up against the current worker. If it does not, recommend which model should rerank.

**Phase A4: Connect.**
- Write the deploy notes:
  - the files to upload;
  - Max connections per process = 1, because the loop blocks its R process, and rule 3 forbids mirai, future and ExtendedTask;
  - Max processes sized to memory;
  - the time a typical answer takes.
- Do not deploy. Kevin does that.

## Rules that are not in CLAUDE.md

- **Keys:** no key in any file, ever. Keys come from `.Renviron` (gitignored) or the app's key box, and are never saved. Never type a key into a page.
- **Paid calls:** no live model calls without Kevin's yes, and give the cost first.
- **Git:**
  - Work on a new branch from `main`, after Kevin merges PR #8 (`template-engine`).
  - Ask before pushing. Never force-push, never delete branches, never merge into `main`, never deploy.
  - Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Private documents:** `private_*` files are never published. Under the public profile, the public store must contain no private document (`store_private_docs()`).
- **No changes to other tools:** do not touch chaRt or QuestionR. Change shared files (`R/chat.R`, `R/fields.R` and the rest) only in `template/` first, and only if this work truly needs it. It should not.
- **Windows:**
  - Run tests with `& "C:\Program Files\R\R-4.6.1\bin\Rscript.exe" --no-init-file tests/smoke.R` from inside `SurvAI_Expert/`, in the foreground, one at a time.
  - For live runs, set `R_ENVIRON_USER` to `OneDrive\Documents\.Renviron`.

Start with Phase A0. Show Kevin the plan for A0 and A1 before any worker starts.
