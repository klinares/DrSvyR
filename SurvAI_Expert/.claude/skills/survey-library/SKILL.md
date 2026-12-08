---
name: survey-library
description: "Search the SurvAI survey methodology library from a shell (build/ask.R search or ask) and cite its passages. Use before answering any survey sampling, weighting, variance, nonresponse or questionnaire question, or writing survey R code."
---

# Searching the SurvAI survey methodology library

The library holds 473 public documents (course lectures, assignments, books and articles on
survey methodology and statistics) cut into 10,214 passages, 4,228 formulas (LaTeX with
their symbols) and 4,215 usable R code blocks. Search it before answering a survey methodology
question from memory, and build answers and R code from what it returns.

Run from the `SurvAI_Expert/` folder. The profile is `SURVAI_PROFILE` (default `work`) and the key is
the environment variable that profile names; never print the key.

## search: find the material yourself (no chat call)

```bash
Rscript --no-init-file build/ask.R search "design effect of cluster sampling"
```

Hybrid search (keywords and embeddings, fused; one embedding call). It prints the best passages
(document title, section, pages, text), then formulas with their LaTeX and symbols, then R code with
its task and packages. Each result starts with its passage id in brackets.

Use search when:
- you are writing code, a report or advice yourself and need the library's formulas or R patterns;
- you want several angles: run two or three short searches (a method name, a formula name, an R
  function such as `svydesign` or `calibrate`) rather than one long one;
- you need the exact LaTeX of a formula (copy it as printed, do not retype it).

## ask: the app's full answer (3 chat calls)

```bash
Rscript --no-init-file build/ask.R ask "How do I trim raked weights in R?"
```

Plan, hybrid search, rerank by the worker model, answer by the adviser model, then the app's
checks. It prints the answer with formulas in `$$...$$`, its numbered sources with their passage
ids, and a line of checks (uncited sentences, citations valid, code parses, functions not found).

Use ask when the person wants the tool's own answer or advice, or to compare your answer with it.
Each ask counts against the work call limit; prefer search for your own work.

## Citing

- Cite a passage by its id in brackets, for example
  `[jpsm/applied_sampling_SURV625/lectures/Lecture5#p0022]`: the part before `#` is the document,
  the part after is the place in it. In prose, name the document title and pages printed with it.
- Cite only what a result says. A point the library does not cover is labelled
  "Not from the library:".
- Formulas: keep the LaTeX as printed and say which passage it came from. Name the symbols in words.
- R code: keep the library's functions and arguments; do not invent functions or arguments.

## Related skills

- survey-methodologist: how to answer and advise (the app's own rules).
- One topic skill per area (sampling design, weighting and calibration, estimation and variance,
  and so on): key formulas, R patterns, checks and searches for that area.
