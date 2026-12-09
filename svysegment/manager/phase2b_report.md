# svysegment Phase 2b report: the manager's answers and fixes A, B and C

2026-12-09, Claude Code. No model calls were made: every test runs without a key. `R/engine.R`
was not edited. Phase 3 was not started. Nothing has been pushed.

## Commits (branch `phone-workspace`)

1. `svysegment phase 2b: drop data-dict.yaml, yaml and the discrimination flag` (`R/model.R`,
   `R/ui_data.R`, `README.md`)
2. `svysegment phase 2b: explicit exclusion in recodes; rule 6 counts scored respondents`
   (`R/data.R`)
3. `svysegment phase 2b: model-based display strings under a quota; no dict folder`
   (`R/core.R`, `R/report_bundle.R`)
4. `svysegment phase 2b: review drafted prose before download; ranks, not verdicts`
   (`R/llm.R`, `R/results.R`, `R/ui_workspace.R`, `app.R`)
5. `svysegment phase 2b: smoke tests for exclusion, scored counts, quota wording, review`
6. `svysegment phase 2b: report` (this file)

The commits are grouped by file, because several files hold more than one of the changes.
Only the last code commit (4) is meant to run: commit 1 removes the flag, for example,
but `diagnostic_sentences()` stops reading it only in commit 4.

## Lines (`app.R` and `R/*.R`)

| | Lines |
|---|---:|
| End of Phase 2 | 7,934 |
| A, the review step | +117 |
| Everything else, net | −2 |
| **Now** | **8,049** |

The limit was 7,934 plus what A needs. A comes to 117 lines:

- the review modal, the saving and number check, and the download, which replace the old
  29-line download block: +77;
- `prose_items()`: +17;
- resetting the reviewed flags when a domain is reread or a card is cleared: +4;
- `unknown_numbers()` in `R/llm.R`: +6;
- `prose()`, and keeping each domain read's evidence, in `R/results.R`: +10;
- three state fields in `app.R`: +3.

Everything else nets −2:

- Dropping data-dict.yaml and the flag: −29.
- Exclusion in `check_map()`/`apply_map()`: +10.
- The exclusion boxes, the excluded note and the Not stated count on card 4: +14.
- C, the display strings and the one report note: +3.

Per file: app.R 181→184, core.R 654→655, data.R 1,029→1,039, llm.R 653→659,
model.R 799→773, report_bundle.R 480→483, results.R 1,289→1,295, ui_data.R 671→670,
ui_workspace.R 847→959. engine.R, plots.R, ui_help.R and ai_reflexes.R are unchanged.

## The answers

### 1. "Not stated" stays exempt from rule 6

`check_map()` still leaves `NOT_STATED` out of the rule 6 checks. That is unchanged from
Phase 2. Card 4's before-and-after table now shows its interview count under the table:
"Nonresponse values become Not stated (N interviews). It is shown but not tested."
The Wald test, the pairs and the BCH correction never included it, and still don't.

### 2. Leaving a category out: an explicit exclusion, carried as missing

- **On card 4.** Each value in the recode step has an **Exclude from this comparison** box.
  An excluded value shows "(excluded)" in the before-and-after table. The *Suggest* button
  clears every box: the model is never asked to exclude anything.
- **A blank box is still refused.** It fails rule 4, "no new label for", as before.
- **In the map, an excluded value is `NA`.** `apply_map()` keeps it `NA` even when its label
  looks like nonresponse, so an exclusion is never quietly turned into Not stated.
- **Rule 1** now reads "every value is mapped or explicitly excluded". The failure message
  is "neither mapped nor excluded". A new failure is "every value is excluded, so nothing
  is compared".
- **Rule 5** now reads "mapped plus excluded totals equal the original totals", for both the
  interview count and the weight. The failure message is "mapped and excluded do not add up".
- **Logged and stored.** Apply writes the excluded values, with their interview counts, to
  the session log. They are also stored in the domain's entry as
  `excluded` (a table of value, n and weighted share), so Phase 4 can print them.
  Nothing prints them in the report yet.
- **Which of the two options: carried as missing.** Excluded respondents get `NA` in the
  domain column. They are never dropped: every row stays in the scored frame and in the
  replicate design, so the strata, PSUs and degrees of freedom are those of the full
  sample. The design's keep index is not touched. The domain estimate leaves the excluded
  rows out the same way it already leaves out respondents who are missing on the variable.
- **The test, 2b-1:**
  - The map `Low/Mid → Lower, High → Upper, Top = NA` passes every rule.
  - The same map with `Top = ""` fails rule 4.
  - estratosec with its last value excluded is put through `build_demo_frame()` and
    `estimate_domain()`. Checks:
    - the frame has the same number of rows as without the exclusion;
    - the excluded rows are `NA` in the domain column;
    - the design's degrees of freedom are unchanged;
    - the excluded level appears nowhere in the estimates;
    - the marginal counts add up to the respondents who were not excluded.
  - In the module drive (below), excluding the last estratosec value stored
    "Pequeña (Menos de 25.000 habitantes)" with its 241 interviews in the domain's
    `excluded` entry.

### 3. data-dict.yaml is gone

- **Deleted:** `write_data_dict()` and its call on 1. Project.
- **Gone with it:** the `dict` work subfolder, `yaml` from `APP_PACKAGES`, `yaml` from the
  README's install list, and the help text and comment that mentioned the dictionary.
- **Kept:** nothing else was called only by it.
- **Test:** 2b-3 checks that `write_data_dict` no longer exists.

### 4. RECODE_MIN_N counts scored respondents

- `check_map()` takes `keep`, the scored-design index, and counts each new group only
  among respondents in the scored design. Card 4 passes `state$score_design$keep`.
  The replicate-emptiness check (rule 6) uses the same rows.
- **Test:** 2b-2 marks 100 of a group's rows as not scored. That group then fails with
  "Rule 6: fewer than 30 scored interviews", although the whole file has 100 of them.
- The counts shown to the model in the *Suggest* prompt are still whole-file counts.
  They are context only: the check that refuses a small group is the one above.

### 5. Card 1

No change. Card 1 already follows the prompt, which follows DESIGN §11.4.

## Fix A: drafted prose is reviewed before download

- **The Download report button** in the strip now opens a review window. It no longer
  downloads directly.
- **Drafting.** When a key is set, opening the review drafts whatever is missing, with the
  two call types that already existed:
  - the domain reads;
  - the summary and "what this does not answer". These are redrafted only if the set of
    domains read has changed since they were written.

  There are no new model call types.
- **The window.** Each drafted paragraph is listed, in this order:
  1. the summary;
  2. what this does not answer;
  3. each domain's finding and caution.

  Each paragraph is shown in an editable box with a **Reviewed** tick.
- **Save and check** saves the edits. A paragraph counts as reviewed only if it is ticked
  **and** every number in the edited text is in the figures it was drafted from. This is
  the same check as before, now run on the edited text through `unknown_numbers()`.
  Paragraphs that fail are listed. The window's Download button saves the same way first.
- **In the report**, each paragraph that is not reviewed ends with
  "[Drafted by AI, not reviewed.]".
- **Edits reset the tick.** Rereading a domain resets its two ticks. Redrafting the summary
  resets the summary's two ticks. A change on cards 1–3 clears all the prose.
- **With no key**, nothing is drafted. The window says so and offers the download.
- The log records how many paragraphs were drafted and how many reviewed.

## Fix B: ranks, not "contributes little"

`diagnostic_sentences()` now says only: "Ranked by how far they separate the segments, the 6
questions run: …". The 0.15 threshold and the `flag` column it filled were used nowhere else,
so `diagnose_model()` no longer computes them.

## Fix C: "Design-based" under a quota, display strings

Under a quota, these now read "model-based" or "Model-based":

- the Wald technical box on each domain;
- the "What was tested" row of the status table (both its Claim and Basis);
- the three card 4 help texts: domains, estimator gap and resolved;
- the visible label of the report's estimator toggle;
- the Domains tab's note.

`help_box()` takes the design wording as an optional second argument.
`estimator_words()` in `R/data.R` does the rewording.

Left alone, as asked:

- **The internal key:** the toggle's `data-est="Design-based"` and the estimator factor level.
- **The values in the downloaded CSV files.**
- **Two strings not on the list:**
  - the domain progress tick;
  - the BCH error message.

The report's Domains note says so under a quota: "In the data and the downloaded files this
column keeps its name, Design-based."

## Tests (`Rscript --no-init-file tests/smoke.R`, no model calls)

All earlier checks pass. New checks:

- **2b-1:** exclusion (above).
- **2b-2:** scored-only counts (above).
- **2b-3:**
  - there is no `write_data_dict`;
  - there is no flag column;
  - there is no "contributes little", and the report has "Ranked by how far";
  - in a quota report:
    - "model-based Wald test" is in the technical boxes;
    - the toggle reads "Model-based" while keeping `data-est="Design-based"`;
    - the "What was tested" row says "tested on the model-based column";
    - the Domains note appears, and it is absent in a report without a quota.
- **2b-4:**
  - `prose_items()` returns the four paragraphs;
  - `unknown_numbers()` flags an invented "1" and accepts "60%" against "0.6";
  - the report marks the unreviewed paragraphs and not the reviewed summary.

P2-8 (`shinyAppDir('.')`) moved to the end of the quick checks: it reruns `app.R`, which
resets the test's work folder.

The full run passed (exit 0). Use at 3 segments took 3.8 s (documented), 3.8 s
(interviewer) and 3.2 s (groups). Applying two domains took 0.5 s. The full-size search
(200 starts, K 2:10) took 419 s, about 7 minutes.
The engine and the search were not touched in this phase, so the 7 minutes is not
explained by these changes.

The module was also driven through `shiny::testServer`, on the demo data at counts 2–4:

- **The exclusion on card 4:** it passes the check, and the excluded value and count are
  stored and logged.
- **The review window with no key:** it holds no paragraphs.
- **The window with four paragraphs put in place of drafted ones:**
  - an invented "7" in the finding is refused, so that paragraph stays unreviewed;
  - the edited summary reaches the downloaded report;
  - the report has two "not reviewed" marks: the unticked "what this does not answer"
    and the refused finding.
- **The earlier steps:** the stale-card and refit steps behave as in Phase 2.

No definitions are left unused and no name is defined twice.
