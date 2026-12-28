# svymeasurement: design

Version 0.1, 2026-12-26. The confirmatory factor analysis counterpart of `svysegment/`. Where
svysegment asks which of several kinds of respondent a person resembles, svymeasurement asks
where a person sits on one or more continua, and how well the battery measures them.

The folder started as a copy of `svysegment/`. The shared files (`template/README.md` lists
them) are untouched and must stay byte-identical to `template/`. Everything else is converted.
The method reference is `D:\repos\weighted_inference_survey_estimation\code`:
`survey_cfa_report.qmd`, `survey_cfa_config.R` and sections 3 and 6 of `source_code.R`.

The repository rules in the root `CLAUDE.md` hold: no `for`/`while` (purrr), files in `R/` hold
only definitions and constants, no parallelism, no package scaffolding, never invent a package
function or argument (check the installed help: lavaan 0.7.2, survey 4.5).

## 1. What stays from svysegment

- The shell, the chat interview, the fields, the approvals, Start over, the report bundle's
  mechanics, the decision log, `wise_try()`, the session folder.
- The three design kinds and their words (`R/data.R`): `documented` (strata, PSUs, weight),
  `interviewer` (interviewer ID as PSU, weight), `groups` (weight only: 50 hashed random
  groups). All three go through `build_rep_design()` (stratified JKn, `mse = TRUE`).
- One replicate set built on the whole design frame, restricted with a `keep` index, never
  rebuilt on a subset. Every interval in the tool comes from it.
- R computes every number. A model writes prose from conclusions R reached and never sees a
  respondent record or a standard error.
- Recode maps and their six checks, the hypothesis before the comparison, the quota wording.

## 2. What changes

| svysegment | svymeasurement |
|---|---|
| Weighted EM latent class model | lavaan CFA with `sampling.weights`: WLSMV for ordinal items, MLR for items treated as continuous |
| Search over segment counts | Structure search: design-weighted eigenvalues with replicate intervals against parallel analysis at the effective sample size, and rotated exploratory solutions |
| The analyst picks a count | The analyst specifies a structure: one factor, correlated factors, second-order (hierarchical) or bifactor, with optional residual covariances and cross-loadings |
| Profiles with intervals | Standardised loadings, factor correlations, reliability and residual correlations, each with a replicate interval |
| Discrimination, BVR | Design-based residual correlations, modification indices as a ranking, admissibility |
| Segment names | Factor names, each with its high end |
| BCH-corrected shares by group | Group means of each factor three ways: unweighted scores, design-based scores, and latent means estimated inside the model |

## 3. The engine (`R/engine.R`)

Pure functions, no Shiny, no state. Sections: (1) design and variance, (2) specification,
(3) fitting, (4) what is estimated, (5) the replicate pass, (6) structure search,
(7) scoring and group comparison, (8) prompts.

### 3.1 Specification

```r
spec = list(type = "one" | "correlated" | "second_order" | "bifactor",
            factors = list(name = c(items), ...),   # "one": a single entry
            general = "g",                           # second_order and bifactor only
            free = c("a ~~ b", "f =~ item"))         # optional, only these two forms
```

`check_spec(spec, items, ordered)` returns `character(0)` or the problems in words:

- factor names are syntactic, distinct, and not item names; every item named is in the battery;
  every battery item is assigned to exactly one factor (bifactor: an item may load on the
  general factor alone);
- `one`: at least 3 items; `correlated`: at least 2 factors, each with at least 2 items;
- `second_order`: at least 3 first-order factors, each with at least 2 items. With exactly 3
  the higher-order part is just-identified and fits exactly as the correlated model does: a
  note, not a problem (`spec_notes()`);
- `bifactor`: at least 2 specific factors. A specific factor with exactly 2 items has its two
  loadings held equal in size, and `spec_notes()` says so. Refused by name, because no data can
  settle them: exactly two specific factors of 3 or fewer items each with no item on the general
  factor alone, and a specific factor whose items have fewer correlations among them than the
  loadings and residual correlations estimated from them (3 items and a freed pair). The
  counting rule passes both;
- `free` entries parse to exactly a residual covariance between two battery items or a
  cross-loading of a battery item on a named factor; nothing else is accepted (the chat may
  propose these, so no free lavaan syntax).

`cfa_syntax(spec)` builds the model string. Bifactor is fitted with `orthogonal = TRUE`.

### 3.2 Identification and sign: a deliberate departure from the reference

The reference anchors each factor with a marker loading so a cold replicate refit cannot flip a
factor's sign. In a bifactor model a marker can have a specific loading near zero, and fixing it
to one makes that factor's scale explode in some replicates. So here:

- every model is fitted with `std.lv = TRUE` (factor variances, or residual variances of
  first-order factors, fixed to one);
- the full-sample solution is oriented so each factor's standardised loadings sum to a
  positive number;
- every replicate starts from the full-sample estimates (`start =` the fitted object) and is
  then aligned to the full-sample solution factor by factor: a factor whose standardised
  loadings have a negative inner product with the full-sample ones is reflected, with its
  correlations and, for a second-order model, its loading on the general factor;
- what is carried through the replicates is the standardised solution, so every reported
  loading, correlation and coefficient has an interval on the scale a reader uses.

**Whether the answers settle the model.** lavaan returns one solution of a model that has many
and warns; replicates that start from it stay beside it, and the intervals come out narrow
(21 percent coverage in the review's simulation). So every full fit is asked, in `fit_cfa()`:

- `identification_ratio()`: smallest over largest singular value of the Jacobian of the implied
  thresholds and correlations (`lavInspect(fit, "delta")`), columns brought to length one, inside
  the space the equality constraints leave. Below `CFA_IDENT_TOL` (0.001) the model is not
  settled. Models with no unique solution come out near 1e-16, the four structures, 4 + 4 and
  3 + 3 with a general-only item above 0.009, and answers on which a specific factor vanishes or
  runs away between 1e-8 and 1e-4.
- For a bifactor model the line that refuses is `CFA_IDENT_HARD` (1e-8), not `CFA_IDENT_TOL`:
  between the two the model is `m$weak`, a warning (`weak_words()`), and it keeps its intervals
  and can be accepted. Changed on 27 December 2026 at Kevin's request ("make the bifactor guard
  warn instead of refuse"); on the demonstration survey the three-specific bifactor came out at
  4.5e-7 and a comparison by gender on a settled bifactor at 1.2e-6, both refused before.
- `has_rival()`, bifactor only: two more fits of the full sample from starting values that favour
  another split of general and specific. A different solution that fits at least as well, possible
  or not, sets `m$rival`, also a warning and no longer a refusal. It costs two light fits. Warm-started replicates cross to
  the other solution in only some of the replicates, so `n_wild` and the wide-interval rule catch
  most of these samples but not all.

The result is `m$identified` (NA for light fits), and `cfa_admissible()` puts it first among the
problems, in its own words, so such a model has no intervals and cannot be accepted.
`compare_structures()` shows such a sibling without fit indices, and `domain_estimates()` asks
the first question again of the model with the groups in it (`latent$identified`), which is then
treated as an impossible one. The other three structures are tried from one start only.

**Two-item specific factors.** Equal loadings can only add to a correlation, so when the two items
run opposite ways beyond the general factor the tie is `a` and `-a`. `settle_ties()` reads the sign
from the same model with the pair's residual correlation freed in place of the factor.
**Units.** Continuous items are divided by their weighted full-sample standard deviations before
fitting, or a tie would depend on units; the reliability of a sum still uses the items' own units.
Both are decided once and travel as `m$fixed` (`tie`, `scale`) to every replicate and group fit.

### 3.3 Fitting

`fit_cfa(dat, w, spec, items, ordered = TRUE, start = NULL, light = FALSE, extra = NULL, ..., fixed = NULL)`.
Ordinal: `estimator = "WLSMV"`, `ordered = items`. Continuous: `estimator = "MLR"`, with
`missing = "fiml"` when the battery admits incomplete cases. `light = TRUE` asks for no standard
errors and no test (`se = "none"`, `test = "none"`), for replicate refits. `extra` is appended
model syntax (the group regressions of 3.7). Zero replicate weights must be handled: confirm how
lavaan treats a zero sampling weight, and if it does not treat it as an absent row, drop those
rows before fitting (for these estimators a zero-weight row and an absent row are the same).

Ordinal items and the jackknife: a response category whose respondents all sit in one PSU
vanishes in that PSU's replicate and the thresholds no longer line up. `sparse_categories()`
reports, per item and category, the interviews and the PSUs holding them;
`collapse_sparse()` merges a category with fewer than `CFA_MIN_CAT_N` (5) interviews or fewer
than 2 PSUs into its neighbour, and returns what it merged so the battery summary and the
report can say so. Both constants are conventions of this project and are labelled as such.

### 3.4 What is estimated (`cfa_theta()`)

One named numeric vector per fit, standardised, sign-aligned:

- `load:<factor>=~<item>` every loading (and second-order loadings);
- `cor:<f1>~~<f2>` factor correlations; `rescor:<a>~~<b>` freed residual correlations;
- `rel:*` reliability: for the total score and each subscale, omega; for bifactor and
  second-order models also omega hierarchical (general factor only) and omega hierarchical
  subscale. Second-order loadings go through the Schmid-Leiman transformation so one set of
  formulas serves both. Ordinal items use the categorical (Green and Yang 2009) form, which is
  the reliability of the observed summed score, computed from the thresholds and the implied
  polychoric correlations; continuous items use the covariance form. Checked against
  `semTools::compRelSEM()` in the tests only (semTools is not an app dependency);
- each summed score has its own reverse-scored items (`score_keys()`): the total, the sign of the
  general loading (Schmid-Leiman for second-order); a factor's score, the sign of the loading on
  that factor; the total of correlated factors, the sign on the item's own factor, with a whole
  factor turned when its weight on the first principal component of the factor correlations is
  negative. `measure$reversed` is a table of score and item, and `reversed_words()` says it;
- `idx:*` bifactor indices: ECV, PUC (a pair that shares a specific factor through a cross-loading
  is not counted as uncontaminated); construct replicability H per factor;
- `resid:<a>~~<b>` residual correlations (observed minus implied), and `fit:srmr` from them.

Fit indices that rest on the chi-square (`cfi`, `tli`, `rmsea`, scaled or robust) are point
values from the full-sample fit, reported as weighted but not adjusted for clustering or
strata. `fit_table()` returns them with `chisq`, `df`, `npar`, convergence and admissibility.

Admissibility (`cfa_admissible()`): converged, no standardised loading beyond one in absolute
value, no negative variance, factor covariance matrix positive definite, and settled by the
answers (3.2). An inadmissible
full-sample model is shown, flagged, and cannot be accepted.

### 3.5 The replicate pass (`measurement_se()`)

`theta_r` from a `light` refit on each replicate weight vector, warm-started and aligned.
`V = scale * sum_r rscale_r (theta_r - theta_hat)(theta_r - theta_hat)'`, centred on the
full-sample estimate.

- A replicate that fails or does not converge is retried once from a cold start. If it still
  fails it has no estimate: it is left out and the variance is multiplied by
  `sum(rscales) / sum(rscales of the usable replicates)`, so a missing replicate is not counted
  as a zero deviation. The count is returned and reported; above 5 percent (a convention) the
  card and the report warn.
- A replicate that converges to an inadmissible solution is kept and counted.
- `travel_ratio` and `n_wild` are returned as in svysegment.
- Intervals use `qt(0.975, degf(rep_des))`. Loadings and correlations use Fisher's z,
  reliabilities and indices in (0, 1) use the logit, unless the estimate is at or beyond the
  bound, where the plain interval is used and flagged.
- Residual correlations: `t = resid / se`, p from `t(df)`, Holm-adjusted over the pairs. These
  are the design-based local-fit evidence. Modification indices (`mi_table()`: residual
  covariances and cross-loadings, with the expected parameter change) are a ranking only: they
  ignore the clustering, and no cut-off is quoted.

### 3.6 Structure search (`search_structure()`)

As the reference, without parallelism:

- `wcor()`: weighted polychoric correlations (`lavCor` with `sampling.weights`), Pearson for
  continuous items; eigenvalues with replicate standard errors and intervals;
- `n_eff = n / median design effect of the item means` (`svymean(deff = "replace")`);
- parallel analysis: `n_pa` draws (default 100) of independent normal data at `round(n_eff)`
  rows, cut at the observed weighted category proportions and read back with the same
  estimator; the 95th percentile per eigenvalue. Seeded without disturbing the session's
  random number state;
- exploratory solutions for `k_range` through `cfa()` with `efa("efa")*f1 + ...` blocks and
  `rotation = "geomin"` (never `efa()`, which would factor the weight column): admissibility,
  smallest residual variance, CFI, RMSEA, SRMR, the loading table with the three flags
  (loads nowhere, cross-loads, low communality from `diag(L Phi L')`), factor correlations;
- `suggest_spec(search, k)`: each item assigned to the factor it loads on most, as a starting
  correlated-factors specification for the analyst and the chat.

`compare_structures()` fits, from one factor assignment, the sibling structures that are
identified (one factor, correlated, second-order, bifactor) and returns one fit row each. A
bifactor model nearly always fits best because it has the most parameters; the card says so.

### 3.7 Scoring and group comparison

`score_factors(fit)`: empirical Bayes scores (`lavPredict`, `method = "EBM"` for ordinal,
`"regression"` for continuous), for every factor. Scores are shrunk toward the mean, so group
differences in them are understated.

`domain_estimates()` returns, per factor and level of the comparison variable, three estimators
in one frame (`estimator` column), as the reference's domain frame:

1. `Unweighted`: plain mean of the scores, `sd / sqrt(n)`.
2. `Design-based`: weighted mean of the scores with the replicate variance (scores held fixed:
   conditional on the fitted measurement model, and said to be).
3. `Latent`: the group's mean on the factor estimated inside the model. The measurement model
   is refitted with the factors regressed on the level indicators (`extra` syntax), in the
   full sample and in every replicate. From the coefficients, each level's mean is centred on
   the weighted population mean and divided by the factor's total standard deviation, so the
   unit is the population standard deviation of the factor and the population mean is zero.
   When some people are left out (a value excluded, too few Not stated), both are those of the
   people compared: `centred_on_compared`, and the page, report and requests say so.
   Not attenuated by score shrinkage, and the measurement model's uncertainty is carried.
   Which factors are regressed: one factor and correlated factors, every factor; bifactor, the
   general and every specific factor; second-order, two fits in each replicate: the general
   factor alone, and every first-order factor directly (the general factor then structures
   only their residual covariances).

This replaces the reference's Bartlett scores, whose tails are an artefact of the response
boundary for ordinal items (the reference's own section on extreme scores) and which are
unusable for a bifactor model's specific factors.

Pairs of levels: Wald tests on the `Latent` estimates with the replicate covariance, `t(df)`,
Holm-adjusted within the variable, as `domain_separations()`. The comparison rows are
restricted with `keep` (in the analysis and not missing on the variable).

A plain anchor table sits beside it: the design-based mean answer on each factor's strongest
indicator, by level, so a reader can check a factor mean against the questionnaire.

Not tested here, and said in the limits: that the items measure the factors the same way in
every group (measurement invariance).

## 4. Stages and cards

Setup cards behind Fill in by hand: the survey file, the survey and research question, the
sample design, the battery, the factor counts to explore. Working cards:

| Card | Shows | The analyst decides |
|---|---|---|
| 1. Structure | Eigenvalues with intervals against the random-data line; the exploratory solutions | The structure to fit (the `model` field) |
| 2. Model | Loadings with intervals, factor correlations, fit, reliability, residual correlations, the sibling structures | Which items to keep, and whether to accept the model |
| 3. Names | The loading pattern per factor | A name, a description and the high end of each factor |
| 4. Compare groups | Factor means by group, three estimators, pairs found to differ | The variable, the hypothesis, the recode |

Stages, each with one Approve: `design`, `survey` (battery and counts; Approve runs the
structure search), `model` (the structure; Approve fits it and refits it in every replicate),
`items` (keep or drop; dropping returns to the search; keeping accepts the model, refused when
it is inadmissible), `groups` (names, which score the respondents the first time, then each
comparison).

The battery map gains `scale`: `ordinal` or `continuous`. R recommends ordinal when every item
has at most 7 categories. Ordinal models are fitted on item-complete cases only.

## 5. Milestones

1. The engine and `tests/engine_check.R`: simulated data with known loadings for all four
   structures under all three design kinds, and the demonstration survey.
2. State and computing: `model.R`, `results.R`, the fields, the applied writers, the interview.
3. The pages: setup and working cards, plots, Start here, Methodology, reflexes, styles.
4. The report, README, `tests/smoke.R`. Contract rule 13 is known to fail (6.8).
5. An independent review of the statistics and the code.

Milestones 1 to 4 are done. The findings of the review (5) are fixed; `manager/sample_report.html` was made before them; `manager/sample_report-v2.html` after the page fixes of 26 December 2026.

## 6. State and computing API

Everything here is in `app.R`, `R/core.R`, `R/data.R`, `R/model.R`, `R/results.R`, `R/llm_svymeasurement.R`, `R/fields_svymeasurement.R`, `R/apply_svymeasurement.R` and `R/interview_svymeasurement.R`. `tests/state_check.R` drives all of it without a page and is the best worked example. Prefix: `meas_` / `MEAS_` (was `seg_` / `SEG_`).

**Rules.** Pages read slots and call the row functions below; they do not compute. A page sets a value with `field_set()` (the analyst's own Approve is on the strip) and never writes a computed slot. Every number with an interval has a ready `shown` text: print `shown`, never `lo` / `hi` / `estimate` when `undetermined` is TRUE (the text then says "not determined"; draw no point and no bar for it). Never call the square of a ratio of standard errors a design effect.

### 6.1 Fields (`APP_FIELDS`)

| Field | Stage | Card | Type | Value | Notes |
|---|---|---|---|---|---|
| `data` | design | data | choice | file name | own box |
| `survey`, `population`, `topic`, `notes`, `question` | design | context | text | text | `notes` optional |
| `design` | design | design | map, gated, holds = FALSE | `kind` (documented, interviewer, groups), `quota` yes/no, one column per role | as in svysegment |
| `battery` | survey | battery | map, gated, holds = FALSE | `items`, `na_codes`, `scale` (ordinal, continuous; may be left out: then `recommend_scale()`, ordinal when no item has over 7 categories), `complete` yes/no | ordinal always uses complete cases |
| `k_range` | survey | counts | map | `from`, `to` (1 to 8; default 1 to 4) | cut to what the number of items allows |
| `model` | model | structure | map, gated, holds = FALSE | flat map, below | validated with `check_spec()` before anything is fitted |
| `drop_reason` | items | model | text | one line | needed only to remove items |
| `keep_items` | items | model | columns, gated, holds = FALSE | the items kept | all = accept; fewer = back to the search, once |
| `names` | groups | names | map, own box | `list(<factor key> = c(name, description, what a high position means))` | build with `names_value(table)`, read with `names_table(value)` |
| `classification` | groups | names | text | marking | its box is on card 3, under the names, where it is asked for |
| `domain`, `hypothesis`, `recode` | groups | groups | column, text, map (gated) | as in svysegment | `recode` maps each value to a group or `MEAS_EXCLUDED`; at least two groups |

**The structure as a value.** One flat map, one entry per factor, settings start with a dot:
`list(.type = "correlated", support = c("b3","b4","b6"), trust = c("b13","b21","b31"))`; second_order and bifactor add `.general = "g"`; `.free = c("b3 ~~ b4", "trust =~ b3")` is optional. It must stay flat: the field engine compares values by their printed text, and a nested list would lose which item is on which factor. `spec_value(spec)` makes it from the engine's spec; `spec_parts(value)` gives `list(spec, problems)`; `spec_words(spec, labels)` says it in a sentence. A hand editor on card 1 should build a spec and set `spec_value(spec)`. Good starting values: `suggest_spec(state$search, k)`.

Cards: `MEAS_CARDS` (id to heading), `MEAS_SETUP_CARDS`, `WS_CARD_OF` (`structure` c1, `model` c2, `names` c3, `groups` c4). Stages: `MEAS_STAGES`.

### 6.2 What each Approve does (`meas_approved(stage, state)`)

- design: builds the design. If the survey is already approved, runs the search again on it.
- survey: writes the configuration, runs the search unless this exact one is in place.
- model: fits, checks, refits on every replicate, compares structures. An impossible solution is kept and shown with no intervals (`state$measure` is NULL) and cannot be accepted.
- items: all kept sets `model_accepted`. Fewer: battery without them, search and everything after it emptied; the survey is approved again.
- groups: names score the respondents; a recode adds a comparison.

The report is ready (`meas_report_ready(state)`) when the earlier steps hold and the names and the classification are the approved ones. A comparison being added does not hold it back. `cancel_domain(state)` lets one go before it is computed.

**Values in words.** The cards and summaries never print a map's raw entries: `meas_field_words(state, id, value)` says each map in words, `meas_field_ui()` hands them to the shared `field_ui()`, and `meas_summary()` names a row by its field (`design =`, `recode =`) to replace the raw value. A new map field needs a line in `meas_field_words()`.

**Typed text.** A box is drawn again only when its own field changes (`box_key()` in `R/ui_workspace.R`), and the survey details keep what is typed and not yet used (`typed_field()` in `R/ui_data.R`). Keep it so when adding a box.

`apply_fields(state)` runs every writer in order and acts only on what changed. The page's observer should depend on `fields_now(state)` and call it.

### 6.3 State slots

| Slot | Shape | Written by |
|---|---|---|
| `raw`, `codebook`, `data_file`, `format` | as in svysegment | `apply_data()` |
| `design_map`, `design_kind`, `design_quota`, `design_dat`, `design_checks` | as in svysegment | `apply_design()` |
| `context`, `question`, `survey` | text | `apply_context()` |
| `item_frame`, `item_summary`, `na_codes`, `scale` | `build_item_frame()`, `item_summary()`, codes, "ordinal"/"continuous" | `apply_battery()` |
| `cfg` | list: items, cats, scale, ordered, id, strata, psu, weight, design_kind, design_quota, na_codes, complete_cases, min_items, seed, n_pa, k_range, survey_context, research_question, out_dir | `write_config()` |
| `cfg_paths` | path of the saved settings | `write_config()` |
| `analysis` | `prepare_analysis()`: `dat` (fitted rows), `w`, `keep` (logical over the file; `sum(keep) == nrow(dat)`), `rep_des`, `items`, `ordered`, `answers` (codes before merging), `merged` (item, from, into, new_code, answer, into_answers), `dictionary` (item, variable, question, responses), `replicates`, `degf` | `write_config()` |
| `search`, `search_key` | the engine's `search_structure()` result | `put_search()` (via `run_search()`) |
| `spec` | the engine's spec | `apply_model()` |
| `model`, `model_key` | the engine's fit `m`; its cache key | `apply_model()` |
| `measure` | `measurement_se()` result, or NULL when the solution is impossible | `apply_model()` |
| `model_check` | `ok`, `problems`, `identified` (FALSE: not settled by the answers; `unacceptable_words()` gives the reason in words), `notes`, `fit` (`fit_table()`), `siblings` (`compare_structures()`), `mi` (free, kind, lhs, rhs, mi, epc_std), `design_kind` (for the wording, `design_misses()`) | `apply_model()` |
| `specs_tried` | one row per structure fitted: type, structure, items, converged, admissible, npar, df, cfi, rmsea, srmr, key | `apply_model()`; restarts with a new file |
| `items_decided`, `model_accepted` | TRUE or NULL | `apply_keep()` |
| `item_drops` | items, reason, structure_before | `apply_keep()` |
| `labels` | factor, Label, Description, High_end, one row per factor in `spec_factors(spec)` order | `apply_names()` |
| `labels_source`, `labels_edited` | "drafted"/"saved"/"analyst"; TRUE/FALSE | `apply_names()` |
| `scored` | `row` and one column per factor, analysis rows only. Never show it or offer it | `apply_names()` |
| `coverage` | group, n, percent, weighted_percent | `apply_names()` |
| `domain_draft` | variable, label, hypothesis, values (code, value, n, weighted, nonresponse), cut | `apply_domain_draft()` |
| `domains` | list keyed by variable, 6.5 | `put_domains()` only (also card 4's Remove, which asks first) |
| `domains_examined` | comparisons computed, removed ones included; one cancelled before its Approve is not counted | `apply_recode()`; set to 0 by `apply_domain_draft()` with a new file |
| `ws_cleared` | list c1..c4: why a card is empty | `note_cleared()`; the page clears it when a card is drawn, as in svysegment |
| `names_draft` | list(labels = factor, Label, Description, High_end; source) | the page, card 3; emptied by `apply_model()` |
| `domain_reads` | list keyed by variable: finding, caution, evidence | the page; `put_domains()` drops those whose comparison is gone or was made again with other groups. Also `drafted` (the text before any edit) and `key`, a hash of the request it was written from: `reading_outdated()` when names or survey details have changed since |
| `report_summary`, `report_not_answered`, `report_evidence`, `report_summary_for`, `prose_reviewed`, `open_card`, `open_domain` | as in svysegment, but `report_summary_for` is `summary_key()`, a hash of the request the summary was written from | the page; `clear_summary()` empties the summary, its evidence and its reviewed marks when the comparisons, the model or the names change |
| `meas_report_ok` | was `seg_report_ok` | the page |
| `before_restart` | cards (HTML text by c1..c4), report, time | `meas_before_restart()` |

Gone: `dimension`, `model_dat`, `score_design`, `quality`, `shares`, and the field `k`.

### 6.4 Tables and sentences by card

All take slots and return tibbles or character vectors. `dict` is `state$analysis$dictionary`; `labs` is `factor_labels(state)` (named by key; the key itself until names exist); `factor_label(key, labs)` gives the name.

**Card 1, Structure** (`state$search`)
- `search_sentences(search)`: the finding. `search$eigen`: factor, eigenvalue, lo, hi, random_95, above, clear (the plot: eigenvalues with intervals against `random_95`; `se` is not for display).
- `solution_rows(search)`: Factors, Solution (found, impossible, no solution), CFI, RMSEA, SRMR, Load nowhere, Cross-load, Low communality, Note.
- `search$loadings` (k, item, factor, loading, h2, n_salient, flag) and `search$correlations` (k, a, b, r): point estimates, no intervals.
- `merged_words(state$analysis$merged)`: answers counted together; show whenever there are any. `state$specs_tried`: structures fitted so far.

**Card 2, Model** (`m = state$model`, `ms = state$measure`, `ck = state$model_check`). Every function that takes `ms` alone needs it not NULL.
- `fit_sentences(m, ms, ck)`, `model_cautions(m, ms, ck, state$analysis$merged, labs)` (without `labs` a factor goes by its key): show the cautions above the tables. When `!ck$ok`, show `ck$problems` first.
- `loading_rows(m, ms, dict)`: factor, item, loading, role (factor, general, specific, cross_loading), lo, hi, flagged, undetermined, shown, question. With `ms` NULL, `shown` says "(no interval)".
- `second_order_rows(ms)`: general, factor, estimate, lo, hi, undetermined, shown. `correlation_rows(ms)`: kind, a, b, estimate, lo, hi, undetermined, shown. `reliability_rows(ms)`: measure, what (words), score ("total" or a factor), estimate, lo, hi, undetermined, shown.
- `item_rows(m, ms, dict)`: rank, question, item, explained, explained_shown, pairs_left_over, factor, loading, loading_shown. A ranking, not a verdict.
- `residual_rows(ms)`: item_a, item_b, left_over, lo, hi, p_adj, clear.
- `sibling_rows(ck)`: Structure, Current, Result, Parameters, Degrees of freedom, CFI, RMSEA, SRMR, Note. Say beside it that a bifactor model nearly always fits best because it has the most to adjust.
- `ck$mi`: a ranking only, with no cut-off; it ignores the clustering, and the page must say so.

**Card 3, Names**
- `draft_names(state, tick)`: factor, Label, Description, High_end. One model call per factor, one more only when names collide; a finished factor is kept if a later call fails. Then `state$names_draft <- list(labels =, source = "drafted")`; Accept sets `field_set(state, APP_FIELDS, "names", names_value(table), by = "analyst")`.
- `read_labels(state$model_key, spec_factors(state$spec))`: names saved for this same model, or NULL (source "saved").
- `state$coverage`: who is scored.

**Card 4, Compare groups** (`e = state$domains[[v]]`): 6.5. Before a recode: `state$domain_draft$values`, and `check_recode()` through `field_set()`. `domain_prompt(state, v)` / `read_domain(state, v)`: the written reading.

**Setup cards**: `meas_battery(state, value)` gives frame, summary, scale, recommended (an error object on failure); `config_summary(state, state$cfg)` is the settings table.

### 6.5 One comparison (`estimate_comparison()`)

- `dom`: variable, level, n, factor, estimator, est, se, lo, hi, undetermined, shown. `estimator` is Unweighted, Design-based (both are means of the scores) or Latent (means estimated inside the model; the headline, and the only ones tested). 0 is the population mean, 1 a population standard deviation, or those of the people compared when `centred_on_compared` (`zero_words(e)`). The three intervals side by side are `domain_rows(state, "dom")`.
- `pairs`: use `pair_rows(e, labs)`: Factor, Group A, Group B, Difference, p (adjusted), Resolved, Higher. A pair with a mean that is not determined (`undetermined`) is never Resolved, whatever its test. Not stated is taken out by `wald_without()`, which drops its estimates and covariance along with its rows, because `pair_tests()` finds a mean by position. `resolved_pairs(e, v, labs)` is the text.
- `marg`: population share of every group, Not stated included; `marginal_table(e$marg, v)` for display.
- `anchor`: the mean answer of each group on each factor's strongest item, on the questionnaire's own scale: variable, factor, item, loading, level, mean, se, lo, hi. `latent`: how the refits went. `merged`, `note`, `condition`, `degf`, `wald` from the engine.
- `not_stated_left_out`: people who gave no answer, when too few (under 30) to estimate. When there are enough, Not stated is in `dom` and never in `pairs`.
- Added by the writer: `label`, `hypothesis`, `levels`, `cut`, `map`, `proposed_by`, `excluded` (value, n, weighted), `audit`. `recode_table(e)` shows the recode.
- `comparison_cautions(e, labs)`: sentences to show with it.

### 6.6 Computing functions

`build_cfg(state, k_range, scale)`, `prepare_analysis(cfg, design_dat, item_frame)`, `run_structure_search(cfg, an, tick)`, `fit_structure(an, spec, tick)` (list(model, measure, check)), `score_model(m, an)` (list(scored, coverage)), `estimate_comparison(m, an, scores, x, v, tick)`. `tick` is always `function(done, total, detail)`; `with_bar(message, function(tick) ...)` in `R/core.R` supplies one that moves the page's progress bar and does nothing without a page. `tell_page(text, type)` shows a notice, or prints it without a page. `run_search(state)` and the model writer keep results in the session's folder, so going back to a structure costs nothing. `wise_try()` / `wise_failed()` as in svysegment.

The report (`R/report_bundle.R`): `build_report_html(state, summary_text, not_answered)` writes `output/report.html` and returns its path. One function per section (`report_summary()` to `report_downloads()`) reuses the cards' own bodies: `report_open()` turns each disclosure into a heading and drops the page's `help_box()` guidance, and `comparison_body(..., on_screen = FALSE)` draws on white. `report_tables(state)` is what can be saved as CSV; an undetermined number is blank there and no standard error is included. `status_table(state)` says what was checked, chosen and not tested: change it when the tests change. Only `report_method()` names software and estimators. The settings file is not printed, because it holds a path on the server; `config_summary()` is. The facts for the writing are `model_evidence(state)`, `prompt_report_summary(state)` and `report_caveats(state)` in `R/results.R`.

Time on the demonstration survey, 84 replicates, one machine: six items, search 13 s (with 20 random datasets), model 14 s, comparison of two groups 55 to 70 s; eleven items, search 25 s (100 random datasets), bifactor 31 s. `search_seconds()`, `model_seconds()` and `comparison_seconds(state)` give the estimates the summaries quote. They are set for a machine that is doing other work too, so an idle one is faster; groups after the second add about a tenth each.

### 6.7 Names

Everything of svysegment's that began `seg_` / `SEG_` begins `meas_` / `MEAS_`; `tests/smoke.R` fails if one comes back. Test scripts source the app into the global environment, so a test must not reuse a name defined in `R/`: a list called `two` once replaced the function `two()` and broke the chat's facts in that session only.

### 6.8 The contract test

Each gated field from `model` on is driven through a new session, so the test runs the search and the fit several times (2.5 minutes on the example battery of six items). Rule 13 finds no gated field with a second passing value, because `other_passing_value()` in the shared `tests/contract.R` offers none for a map or a list of columns and this tool has no gated choice. It needs a change in the template, such as an optional second example on the field.

`tests/smoke.R` prints it as KNOWN, with its message, and stops on any other rule or if this one fails for another reason. Take a rule out of its `KNOWN` list when it passes.

## Names for variables in the report (27 December 2026)

Kevin: "Users will want the ability to rename variables before exporting reports out." The
file's variable names stay what the tool computes with and shows on screen. `state$item_names`
(the file's name to the report's) is set in the section under the Download button and is not a
field: it changes no result and waits for no Approve. `report_names()` keeps the entries for the
items now in the battery. The report applies them at its edge: `rename_html()` on each section's
words (never inside a tag, figure, script or style), `rename_tables()` on the tables to save, and
`rename_rows()` on the rows the two model figures are drawn from. The table of questions keeps
each code beside its new name, and the decision log keeps the codes. A code is replaced only
where it stands as a word of its own. The chat does not set these names.

## The report as a dashboard (27 December 2026)

Kevin: "I need a better organization of the report, right now it is very long. Perhaps some
type of dashboard with summaries would work for the user. The AI adviser would build this for
the user." The file is still one self-contained HTML document with every section in order, and
the shared `report_html()` still writes it. What changed is how it opens:

- The first page (`report_summary()`): the numbers a reader looks for as tiles
  (`report_tiles()`), what was found, a brief on each part with a link into its detail, and the
  model as a diagram. No tile says good or poor.
- A tab for each part (`REPORT_TABS`; the styles, the script and the tiles and briefs are the
  shared file's since the same day, `DASH_CSS`, `DASH_JS`, `dash_tiles()`, `dash_briefs()`, so
  svysegment's report opens the same way). The script only moves each section under
  its tab and folds the sub-sections of every tab but the first. With no script, and in print,
  the document is whole and in order. `tests/smoke.R` fails if a section has no tab.
- The adviser writes the first page's words: the summary, what it does not answer, and a brief
  on the design, the number of factors, the model and the groups (`REPORT_BRIEFS`,
  `prompt_report_summary()`), in one request with a higher length ceiling
  (`SUMMARY_MAX_TOKENS`). They are checked number by number, reviewed in the same step as the
  summary, marked until reviewed, and emptied with it (`clear_summary()`). With a key, the
  summary is now written when no groups were compared too. With no key, or for a part the
  adviser left empty, the tool's own sentences stand (`report_briefs_default()`).
- Counts in the evidence carry their comma (`model_evidence()`): the number check reads 1,604
  as 1 and 604, and refused a draft that wrote it so.

Not done: the adviser does not choose which tiles or tabs there are; those are fixed.
