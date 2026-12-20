# Launching SurvAI Expert on the internal Posit Connect: instructions for Claude Code

Kevin will paste or point you to this file at work. It takes an old checkout of this repository, with a DuckDB
store already built from it, to the current app running on the office's internal Posit Connect. Work through the
parts in order. Stop at the first step that fails and report it to Kevin with the exact error. Log each step's
outcome in `SurvAI_Expert/WORK_STATUS.md`, one dated line per step (create the file if it is not there; it is
not committed).

`WORK_GUIDE.md` is the full guide and has more detail on every step. Where the two differ, this file is newer.

## Rules

- **Keys and passwords.** Never print, log, echo or write a key, a password or a Connect API key, in a file, a
  commit or a command. Check a key only with `nzchar(Sys.getenv("NAME"))`. Kevin types every key and password
  himself: in `.Renviron`, in the app, or in Connect's Variables panel.
- **Paid calls.** Steps that call a model are marked "(paid)". Before each one, tell Kevin how many calls it makes,
  from the table in `WORK_GUIDE.md`, and wait for his yes. Never loop a paid step.
- **Deploying.** Deploy only after Kevin says yes, and only to the server he names.
- **Git.** Work on the branch `survai-chat-first`. Never push, force-push, merge into `main` or delete a branch
  without Kevin's yes. Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Private documents.** Files named `private_*` and the folder `data/store/mem/full/` hold private documents. Never
  commit them, never paste their text anywhere, and keep the deployed app's access list to people allowed to read them.
- **System software.** Do not install system libraries or change machine settings. Tell Kevin what is missing.
- **Commands.** Run every command from inside `SurvAI_Expert/`, one at a time, in the foreground:
  `Rscript --no-init-file <script>`. Use `=` inside functions and `<-` at the top level, tidyverse style, no
  `for` or `while` loops, if you change any R code.

## Part A. Get the current code (no model calls)

**A1. Save the work settings of the old checkout.** Run `git status` and `git stash list`. If `app.R` has local
edits (the old work profile filled in: base URL, model ids, office name, logo), copy `app.R` to
`app.R.work-backup` outside git's view (`SurvAI_Expert/app.R.work-backup`; do not commit it) and note in
`WORK_STATUS.md` which values were filled in, never a key. Keep the data folders as they are: `data/markdown/`,
`data/catalog/`, `data/store/survai.duckdb` and `data/build/` (its `embed_cache/` saves the embedding cost of a
rebuild). If there are other uncommitted changes, show them to Kevin and ask before going on.

**A2. Get the branch.**

```
git fetch origin
git checkout survai-chat-first
git pull
```

If checkout refuses because of local changes in `app.R`, run `git checkout -- app.R` only after A1 saved them.
*Pass:* `git log --oneline -1` shows the newest commit of `origin/survai-chat-first`.

**A3. What changed since the old version** (tell Kevin in two or three lines):
- The app no longer reads the DuckDB file. It reads an export of it held in memory, the folder
  `data/store/mem/full/`. DuckDB is still needed to build the store and for some tests, but not on Connect.
- The Ask page is one chat with a survey methodologist persona. It decides by itself whether a question needs a
  quick answer or advice. The Formulas and My survey tabs are gone; reports are uploaded under the chat.
- The work profile searches in **agent mode** (`retrieval = "agent"` in `MODEL_PROFILES$work`): the manager model
  plans up to 4 searches per question before the answer. A question then makes up to 14 model calls and may take
  up to about two minutes.

## Part B. Settings and the export (no model calls)

**B1. Fill the work profile again.** In `app.R`, section 1, `MODEL_PROFILES$work`, put back the values saved in A1:
`base_url` (ending before `/chat/completions`), `worker$id` (Gemma 4), `adviser$id` (Opus 5), `manager$id`
(Sonnet 5.5), `embed$id` and `embed$dimensions`. Copy each id exactly from the endpoint's own model list; never
guess one. **The embed model must be the one the existing store was built with**, or the search falls back to
keywords: if unsure, read it from the store (`SELECT model, dimensions FROM embed_meta` in DuckDB, read only).
Keep `retrieval = "agent"` and `key_env = "SURVAI_WORK_API_KEY"`. Leave `json = "prompt"` and `effort = NULL`
unless the backup had other values that worked. Also set `CALLS_PER_WINDOW <- 300`, `APP_OFFICE`, the logo
(`APP_LOGO`, a file in `www/logo/`) and `APP_SOURCE_URL` as before.
*Pass:* `grep -n "<" app.R` shows no `<...>` placeholder left in the work profile.

**B2. Kevin's `.Renviron`.** Ask Kevin to confirm that his `.Renviron` sets `SURVAI_PROFILE=work` and
`SURVAI_WORK_API_KEY` (he types the key; you check only `nzchar`).

**B3. Environment check.** `Rscript --no-init-file tests/check_env.R`. *Pass:* the last line is
"Environment ready." (Before B4 it may say the export is missing; that is expected.)

**B4. Write the export from the existing store.** `Rscript --no-init-file build/store.R export`. It reads
`data/store/survai.duckdb` and writes `data/store/mem/full/`; it builds nothing and calls no model.
*Pass:* it prints the "Export data/store/mem/full" line.
- If it stops because a table or column is missing, the store is from an older layout. Then rebuild it:
  `Rscript --no-init-file build/store.R` **(paid: about 285 embedding requests, fewer when `data/build/embed_cache/`
  is kept; ask Kevin first)**. It rebuilds the keyword store, embeds what is not cached, and writes the export at the
  end. *Pass:* it ends "Receipt: identical" and prints the export line.

**B5. Free tests.**
- `Rscript --no-init-file tests/smoke.R`. *Pass:* "All checks passed."
- `Rscript --no-init-file tests/no_duckdb.R`. *Pass:* "All checks passed." (the app starts without DuckDB).
- `Rscript --no-init-file tests/check_env.R app`. *Pass:* "Environment ready."

## Part C. Try it before deploying (paid: ask first)

**C1. Two searches** (2 embedding requests): `Rscript --no-init-file build/ask.R search "design effect of cluster sampling"`
and `... search "trim raked weights"`. *Pass:* each says "Mode: hybrid" and prints passages, formulas with LaTeX
and R code. "keyword" means the embedding call failed: read the message it printed.

**C2. Two questions** (up to 28 chat calls in agent mode):
`Rscript --no-init-file build/ask.R ask "What is the design effect from unequal weighting?"` and
`... ask "After raking, my weights run from 0.1 to 25. Should I trim them?"`. *Pass:* the first gives a formula and
R code with sources; the second has the headings What I understand, Options, What I would do, What to check; the
header line says "search: agent". If a call is refused, the error names the setting to change. Once both work, try
`json = "response_format"` for each role and keep it where it is accepted.

**C3. The app in a browser** (paid, a few questions): `shiny::runApp()` in an R session from inside `SurvAI_Expert/`.
Kevin pastes his key on Start here, asks a question and a follow-up, describes a survey and asks what to do, and
uploads one technical report and asks about it. *Pass:* each works; the calls line under the chat moves by the
calls made.

The longer tests (`tests/eval.R advice`, `tests/eval.R answers`, `tests/eval.R modes 40`) are optional and in
`WORK_GUIDE.md`, steps 7, 8 and 8b. Run them only if Kevin asks.

## Part D. Deploy to the internal Posit Connect (Kevin says yes first)

**D1. Connect the account (Kevin does this).** Ask Kevin for the server's address. He runs in his own R console:

```r
rsconnect::addServer("https://<connect address>/", name = "work-connect")
rsconnect::connectApiUser(server = "work-connect", account = "<his Connect user name>", apiKey = "<typed by Kevin>")
```

Never type, read back or store the API key. Check the result with `rsconnect::accounts()`, which shows names only.

**D2. Deploy.** From inside `SurvAI_Expert/`, in R:

```r
Sys.setenv(SURVAI_PROFILE = "work")
rsconnect::deployApp(appDir = ".", appName = "SurvAI_Expert", appTitle = "SurvAI Expert",
  server = "work-connect", envVars = "SURVAI_PROFILE", launch.browser = FALSE,
  appFiles = c("app.R", list.files("R", full.names = TRUE), list.files("www", recursive = TRUE, full.names = TRUE),
               "data/catalog/vocabulary.csv", list.files("data/store/mem/full", full.names = TRUE)))
```

- **What goes up:** about 117 MB, nearly all of it the export. Not the DuckDB file, `data/markdown/`, `build/`,
  `tests/`, `.Renviron` or the guides. Connect needs neither `duckdb` nor `DBI`.
- **If the deploy fails with "Not installed, so the app cannot start: <package>"**, a package is named in the
  start-up list `APP_PACKAGES` (app.R) without being called as `pkg::` anywhere, so Connect did not install it.
  Smoke has a check for this; report it to Kevin rather than editing around it.
- The first deploy writes a record under `rsconnect/` (git-ignored). Later redeploys go to the same content.

**D3. Settings on Connect (Kevin does these in the content's page).**
- **Variables:** `SURVAI_PROFILE` = `work` (sent by the deploy; check it is there).
- **The key: choose one.**
  - *Each user pastes their own key* on Start here (the default). Nothing else to set.
  - *One key on the server, nobody pastes one:* in `app.R` add `server_key = TRUE` to `MODEL_PROFILES$work`, run
    smoke, redeploy, then Kevin sets `SURVAI_WORK_API_KEY` in Variables. A copy on the server's key also requires a
    password: Kevin sets `SURVAI_PASSWORD` in Variables too, or the page says "This copy is not set up yet" and
    nothing runs. Then every visitor spends that key, so keep `CALLS_PER_WINDOW` and the access list tight.
- **Access:** only people allowed to read the private documents.
- **Runtime:** Max connections per process = 1 (a question blocks its process); Max processes = as many people at
  once as memory allows, about 1 GB each; Min processes = 1, so the first visitor does not wait for start-up.

**D4. Check it.** Kevin opens the content's URL. *Pass:* the Start here page loads, the chat opens (after his key or
the password), and one question gets an answer with sources. Record the URL and the outcome in `WORK_STATUS.md`.

**D5. After every rebuild of the store,** run `build/store.R export` (or the full build, which exports at its end)
and redeploy with D2: the export is part of the bundle.

## Part E. Report to Kevin

Give Kevin, in a few lines: the steps passed, anything that failed and its exact error, the calls spent, the content
URL, and anything left (for example the key choice in D3, or a model id still to confirm). Commit only code changes
he asked for, on `survai-chat-first`, never `WORK_STATUS.md`, `app.R.work-backup`, `.Renviron`, `rsconnect/` or
anything under `data/`, and do not push without his yes.
