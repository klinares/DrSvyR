# SurvAI Expert

A Shiny app that answers survey methodology questions and gives advice, with the Total Survey Error
framework as its lens, from a library of graduate coursework, open survey books and training decks
(about 470 documents, 9,000 passages, 4,700 formulas, 5,000 R code blocks), not from a model's memory.

An answer is made in five stages: a plan by the worker model, hybrid search (BM25 and embeddings fused
by reciprocal rank), a rerank by the worker, the answer by the adviser model from what was found
(formulas inserted from the catalog, R code built from the library's), and a check in R. Three chat
calls a question, all through `ellmer`.

**Setting it up, adding documents, the skills bank, troubleshooting: see [WORK_GUIDE.md](WORK_GUIDE.md).**

Quick reference, from inside `SurvAI_Expert/`:

```
Rscript --no-init-file tests/check_env.R           # is the machine ready?
Rscript --no-init-file build/store.R               # build the store and its embeddings
Rscript --no-init-file tests/smoke.R               # no-call tests
Rscript --no-init-file build/ask.R search "..."    # search the library, no chat call
Rscript --no-init-file build/ask.R ask "..."       # the full answer, 3 calls
Rscript --no-init-file build/inbox.R               # add the files in inbox/
Rscript --no-init-file build/skills.R              # rewrite the skills bank in .claude/skills/
```

`SURVAI_PROFILE` picks the model profile in `app.R` (`work` by default). Retrieval results:
`tests/retrieval_compare.md`.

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
