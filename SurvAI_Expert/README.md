# SurvAI Expert

<img src="../images/SurvAI_Expert.png" alt="SurvAI Expert: answers from a library, with sources" width="100%">

A Shiny app that answers survey methodology questions and gives advice, with the Total Survey Error
framework as its lens, from a library of lecture notes, exercises, open survey books and training decks
(about 470 documents, 9,000 passages, 4,700 formulas, 5,000 R code blocks), not from a model's memory.

An answer is made in five stages: a plan by the worker model, hybrid search (BM25 and embeddings fused
by reciprocal rank), a rerank by the worker, the answer by the adviser model from what was found
(formulas inserted from the catalog, R code built from the library's), and a check in R. Three chat
calls a question, all through `ellmer`.

A profile in `app.R` names four model roles: `worker` (plan, rerank, labels; it also runs the docked chat),
`adviser` (answers and advice), `manager` (the search loop of agent mode, below) and `embed`. At work the
planned models are Gemma 4, Opus 5 and Sonnet 5.5 for the first three, with ids copied exactly from the
endpoint's own model list.

**Agent mode** is off by default and has not yet been evaluated. Set `RETRIEVAL_MODE <- "agent"` in `app.R`
and, after the plan, the manager model chooses the searches one at a time (passages, formulas or R code),
reading what each found, until it says it has enough; the adviser then answers from everything found.
Set `"hybrid"` to go back. Four limits end the loop, the answer being written from what was gathered:
`AGENT_MAX_SEARCHES` (4 searches), `AGENT_MAX_SECONDS` (120 seconds for the loop), `AGENT_MAX_USD` (0.10, the
known cost; it cannot work while the work profile's prices are NA) and `AGENT_MAX_TOKENS` (60,000 of the
manager's own tokens). A question then makes up to 14 model calls instead of 3, and the interface says so.
`WORK_GUIDE.md` has the detail.

It is built on the DrSvyR engine (`template/`): Start here, Ask and Methodology. **Ask is a chat**, and
the chat is the whole tool. A message is a question: the tool decides by itself whether it wants a quick
answer or advice, searches the library and answers, with formulas, R code and its own check underneath.
There are no fields, no mode to choose and nothing to approve. The conversation is remembered (the last
three exchanges), so a follow-up can be short. Under the chat, **Upload a report** takes a survey's
technical report (PDF or Word): its summary, with a section on how to read the design written from the
library, joins the conversation, and questions about the report can follow. **New conversation** clears
it, and **Download** saves it as one HTML file. A greeting or a question about the tool costs one call; a
question costs three. Who the chat is, an AI survey methodologist who names no university or coursework,
is `www/pipeline/persona.md`.

**Setting it up, adding documents, the skills bank, troubleshooting: see [WORK_GUIDE.md](WORK_GUIDE.md).**

Quick reference, from inside `SurvAI_Expert/`:

```
Rscript --no-init-file tests/check_env.R           # is the machine ready?
Rscript --no-init-file build/store.R               # build the store and its embeddings, then its export (what the app reads)
Rscript --no-init-file tests/smoke.R               # no-call tests, the contract and the reference
SURVAI_PROFILE=test Rscript --no-init-file tests/live_check.R   # home only, paid: a short conversation, 16 calls at most
Rscript --no-init-file tests/models.R dry         # the model comparison with recorded replies (cost, run, report: see the file)
Rscript --no-init-file build/ask.R search "..."    # search the library, no chat call
Rscript --no-init-file build/ask.R ask "..."       # the full answer, 3 calls (agent mode: up to 14)
Rscript --no-init-file build/inbox.R               # add the files in inbox/
Rscript --no-init-file build/skills.R              # rewrite the skills bank in .claude/skills/
```

`SURVAI_PROFILE` picks the model profile in `app.R` (`work` by default; `public` for the hosted copy,
see Deploy). At home, `test` (the app's default until the work profile is filled in) is Claude Haiku 5.5 and
`sonnet` is Claude Sonnet 5.6, both on the Claude API with `ANTHROPIC_API_KEY`; no profile calls a Claude model
through OpenRouter. The Claude API has no embedding model, so these profiles (and `haiku`) search by keywords
only and send nothing to OpenRouter. To search by meaning too, set `SURVAI_EMBED_API_KEY` to an OpenRouter key: it
embeds the question with `openai/text-embedding-3-large`, the model the store's vectors were made with (not a Claude
model; `build/store.R` needs the same variable to write vectors). Retrieval results: `tests/retrieval_compare.md`
(keywords against hybrid, without a rerank: hit@5 0.816 against 0.835, MRR 0.710 against 0.723).
A small live check on Haiku 5.5, 3 calls, with `ANTHROPIC_API_KEY` set:
`Rscript --no-init-file build/ask.R ask "What is the design effect from unequal weighting?"`.

## Deploy (public profile)

The public copy is embedded in the chat panel on klinares.github.io (`SURVAI_URL` in that site's
`assets/site.js`). Under `SURVAI_PROFILE=public` (`app.R`, section "public"):

- **Models:** Llama 4 Maverick on OpenRouter (`meta-llama/llama-4-maverick` for worker, adviser and manager,
  USD 0.35 / 1.00 per million tokens in / out, `json = "response_format"`, with OpenRouter's
  `provider = list(require_parameters = TRUE)` in the profile's `api_args`, so a call goes only to a
  provider that supports the schema; if that is refused, set `json = "prompt"`;
  `meta-llama/llama-4-scout` is the cheaper alternative). Embeddings stay
  `openai/text-embedding-3-large` at 1536 dimensions, the model the store was built with.
- **Key:** the server's `OPENROUTER_API_KEY`, set as a secret of the host. Visitors never paste a key,
  and the page, the logs and the error messages never show it.
- **Private sources:** the app loads `data/store/mem/public/`, the export of a separate store built
  without any `private_` document. It refuses to start if that export holds one. The app needs neither
  `duckdb` nor `DBI`.
- **Voice:** answers are written in Kevin's first person (`www/pipeline/voice.md`), which
  also says it is an AI, never Kevin. The "AI assistant… it can be wrong"
  label is the banner above every page and stays in view as the page scrolls. There is no
  classification banner, office logo or upload.
- **Cost guards:** 30 model calls (10 questions) per visit in 4 hours, and 600 calls (about 200
  questions) a day for everyone together. The daily count is kept in `/tmp`, so it is shared by the
  app's R processes on one machine and starts again after a restart. Also set a credit limit on the
  OpenRouter key itself: that is the hard stop.
- **iframe:** the app sends no `X-Frame-Options` or CSP frame header. The layout was checked at 440px
  wide.

The host is **Posit Connect Cloud** (connect.posit.cloud), free plan, publishing from a public GitHub
deploy repository. Docs checked 2026-12-10:
[Shiny for R](https://docs.posit.co/connect-cloud/how-to/r/shiny-r.html),
[publishing and bundle limits](https://docs.posit.co/connect-cloud/user/publish/index.html),
[plans](https://docs.posit.co/connect-cloud/user/account/plans.html),
[content settings](https://docs.posit.co/connect-cloud/user/manage/content_settings.html),
[sharing](https://docs.posit.co/connect-cloud/user/share/index.html),
[R](https://docs.posit.co/connect-cloud/user/platform/r.html),
[system](https://docs.posit.co/connect-cloud/user/platform/system.html).

- **Why a deploy repository:** the free plan publishes from public GitHub repositories, with a
  `manifest.json` from `rsconnect::writeManifest()`. DrSvyR is not the right source: it holds the
  `private_` side locally and much more than the app needs.
- **Why no DuckDB file:** GitHub refuses files over 100 MB, and the public DuckDB store is 135 MB.
  Connect Cloud's docs never mention Git LFS, so LFS is not relied on. The app reads the export folder
  `data/store/mem/public/` instead: 23 files, 101 MB, the largest 54 MB (GitHub warns above 50 MB and
  refuses above 100 MB; `build/public_bundle.R` stops on a file over 100 MB). The app loads it once per R
  process, in about 2 s, and all of that process's sessions share it.
- **R and system:** Connect Cloud runs R 4.0.0 to 4.6.0 on Ubuntu 22.04, so `build/public_bundle.R`
  writes R 4.6.0 into the manifest. Its image has poppler (for pdftools) and libnode (for V8).
- **Free plan:** content is public, and that cannot be changed. Uploads are capped at 1 GiB, a cap
  that does not apply to GitHub publishing. The runtime disk is 24 GiB. The docs give no
  memory figure for the free plan; the app needs about 490 MB per R process (the public store; the full
  store, at work, takes about 540 MB).
- **Secrets:** variables are set under Advanced settings when publishing, or under content settings →
  Secrets later. They are encrypted and read with `Sys.getenv()`. `SURVAI_PROFILE=public` is set the
  same way: without it the app looks for the full store and stops with a plain message.
- **iframe:** the docs say nothing about framing. Four live Connect Cloud apps
  (`*.share.connect.posit.cloud`) were checked on 2026-12-10: none sends `X-Frame-Options` or a CSP
  frame header, and the share URL serves the Shiny app itself, not a wrapper. It routes to its worker by
  a `_w_…` path, so it does not depend on a cookie that a cross-site iframe might block.
- **URL:** `https://<content-id>.share.connect.posit.cloud`, or, with a custom name set in content
  settings, `https://<account>-<name>.share.connect.posit.cloud` (for example
  `https://klinares-survai.share.connect.posit.cloud` if the account is klinares and the name is survai).

### Steps (you do these: the account, the repository, the push and the publish)

**1. Build the public store and its export, and test** (no embedding calls: every vector comes from
`data/build/embed_cache/`):

```
SURVAI_PROFILE=public Rscript --no-init-file build/store.R public    # data/store/survai_public.duckdb, then data/store/mem/public/
Rscript --no-init-file tests/smoke.R                                 # ends "All checks passed."
```

To write only the export from a public store already built:
`SURVAI_PROFILE=public Rscript --no-init-file build/store.R public export`.

**2. Create the deploy repository.** On GitHub, create a new **public**, empty repository, for example
`klinares/survai-public`, with no README. Clone it next to DrSvyR:
`git clone https://github.com/klinares/survai-public D:/repos/survai-public`.

**3. Stage the app into it**, from `SurvAI_Expert/`:

```
Rscript --no-init-file build/public_bundle.R D:/repos/survai-public
```

It copies only what the app reads at run time: `app.R`, `R/`, `www/`,
`data/catalog/vocabulary.csv` and the export folder `data/store/mem/public/`. It stops, staging
nothing, if that export is missing, older than the public DuckDB store, not marked public, or holds a
private document. It also writes `manifest.json` (and stops if it lists `DBI` or `duckdb`), a
`.gitignore` that keeps `.Renviron` and any DuckDB file out, `Dockerfile` and `README.md` (both unused
by Connect Cloud). No markdown, no other catalog file, no full export, no DuckDB file and no `private_`
file goes in.

**4. Commit and push the deploy repository.** First check `git status` there: no `.Renviron`, no
`private_` file.

**5. Publish on Connect Cloud.**
1. Sign in at https://connect.posit.cloud with GitHub.
2. Click **Publish** at the top of Home, then **Shiny**. The first time, Connect Cloud asks you to
   install its GitHub App; give it access to `survai-public`.
3. Repository `klinares/survai-public`, branch `main`, primary file `app.R`.
4. Open **Advanced settings** and click **Add variable** twice:
   - `OPENROUTER_API_KEY`: your OpenRouter key.
   - `SURVAI_PROFILE`: `public`.
5. Click **Publish**. The first build installs about 64 packages and takes several minutes.
6. Then, in the content's settings, optionally set a custom name (for example `survai`) for a readable
   URL, and leave auto-publish on push on.

**6. Check it.** Open the share URL: the AI label is on top. Type one question in the chat
(3 calls, about $0.004).

**7. Wire it into the website.** Put the share URL in `SURVAI_URL` in
`D:\repos\klinares.github.io\assets\site.js`. Open the chat panel there and ask once from inside the
iframe.

**8. Updates:** after a change to the app or the store, repeat steps 3 and 4. Connect Cloud
republishes on push.

**Set a credit limit on the OpenRouter key itself** (openrouter.ai → Keys). The in-app caps reset when
the app restarts; the key limit does not.

### Other hosts

The same staged folder works elsewhere; the app reads its export folder anywhere. For a Hugging
Face Docker Space, add the secret `OPENROUTER_API_KEY` in the Space settings and upload the folder;
`Dockerfile` (rocker/r-ver, port 7860) sets `SURVAI_PROFILE=public`. Embed it with the direct
`https://<user>-<space>.hf.space` URL. For shinyapps.io, which takes no secrets at deploy time, stage
into a folder that is **not** a git repository, put `SURVAI_PROFILE=public` and the key in an
`.Renviron` there, and run `rsconnect::deployApp()` on that folder with `.Renviron` listed in `appFiles`.


## Upgrades

**ragnar (checked 2026-12-07, ragnar 0.3.0 with duckdb 1.5.5).** No: ragnar cannot build or query a store
here without fetching DuckDB extensions at run time. `ragnar_store_connect()` runs
`INSTALL fts; INSTALL vss; LOAD fts; LOAD vss;`, its keyword search is the `fts` extension's
`match_bm25()`, and `ragnar_store_build_index()` installs `vss` for its vector index. On a Linux Connect
server with no internet access, and under this app's rule that no extension is ever installed or
loaded (`allow_extensions = FALSE` in `store_connect()`), that fails.

What a swap would take, all behind `search_library()` so that nothing else changes:
1. Put the `fts` and `vss` extension files for the server's DuckDB version and platform in a folder
   shipped with the app, and connect with `extension_directory` set to it and
   `autoinstall_known_extensions = false`, dropping `allow_extensions = FALSE` (a rule change to agree
   with whoever runs the server).
2. Rebuild the store with `ragnar_store_create()` and `ragnar_store_insert()`, giving it an `embed`
   function that wraps `embed_texts()` (R/embed.R), so the work endpoint is still the only one called.
3. Inside `search_library()`, replace the BM25 SQL, `nearest()` and `rrf_fuse()` with
   `ragnar_retrieve()`, keep the worker rerank, and map its chunks back to passages, formulas and code.
4. Rerun `tests/eval.R compare rerank` and keep it only if it is at least as good.
