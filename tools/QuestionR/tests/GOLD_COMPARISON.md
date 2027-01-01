# Measuring the reviewer with and without the response-scales skill

To run at work, where paid calls are allowed. Nothing here has been run. It answers one question:
did adding the `response-scales` skill make the Evaluate reviewer better, worse, or no different?

## What is compared

| Arm | Code | What the reviewer loads |
|---|---|---|
| before | commit `94c85fd` | eight skills, 41 checks: what the tool sent before the skill was adopted |
| with | commit `8a401a9` or later | nine skills, 46 checks |

Both arms use the same model, the same 27 test questions (20 with 48 planted faults, 7 well-tested)
and the same script, `tests/gold_test.R`. Run each arm twice: one run cannot tell a real change from
run-to-run variation, and the test has only 7 response-mapping faults.

## Cost, for Kevin to approve before anything runs

One run is about 110 to 160 review requests and 20 matching requests. My estimate, not a measurement,
is about 5 US dollars a run on Sonnet at list price, so about 20 for the four runs. Ask for a cap of
40 and stop if it is reached. The script saves after every question, so a stopped run keeps what it
paid for.

## Steps

1. Get the key into the environment variable `QUESTIONR_KEY` the way the work machine does it. Do
   not print it or write it to a file.
2. Make a second copy of the code at the "before" commit, beside the repository:

   ```
   git worktree add ../DrSvyR_before 94c85fd
   ```

3. Run the "before" arm twice, from inside `../DrSvyR_before/tools/QuestionR/`:

   ```
   Rscript --no-init-file tests/gold_test.R
   ```

4. Run the "with" arm twice, the same command from inside `tools/QuestionR/` of the repository.
   Each run rewrites `www/gold_summary.md`, the paragraph on the Methodology page; that is intended.
5. Copy the two "before" run folders from `../DrSvyR_before/tools/QuestionR/tests/gold_runs/` into
   `tools/QuestionR/tests/gold_runs/`, then remove the copy of the code:

   ```
   git worktree remove ../DrSvyR_before
   ```

6. Put the four runs side by side. No model is called:

   ```
   Rscript --no-init-file tests/gold_compare.R before1=tests/gold_runs/<folder> before2=tests/gold_runs/<folder> with1=tests/gold_runs/<folder> with2=tests/gold_runs/<folder>
   ```

7. A person checks the matches that decide the result. In each run's `matches.csv`, read the seven
   `response-mapping` rows, and in `flags.csv` the flags on the seven well-tested questions (`set`
   is `control`). Correct `match` where the model was wrong and put a name in `checked_by`, then
   rebuild that run's summary as the top of `tests/gold_test.R` describes. This is about 30 rows a
   run. Until it is done the counts are a model's opinion of a model's work.

## The second set: questions not from the paper

`tests/fresh_items.csv` holds 10 flawed questions with 18 planted faults (13 in the response options)
and 5 questions written to be sound. Kevin edits it first: it is a draft, and its five sound
questions are untested, so they are better replaced with questions the office has fielded.

Run it in both arms, once each is enough to start, after copying two files into the "before" copy
of the code, which was made before they existed: `tests/gold_test.R` and `tests/fresh_items.csv`.
Copying the test script does not change what the reviewer loads.

```
GOLD_SET=fresh_items.csv Rscript --no-init-file tests/gold_test.R
```

(In PowerShell: `$env:GOLD_SET = "fresh_items.csv"` on its own line first.) Its run folders end in
`_fresh_items`, and it leaves the Methodology page's paragraph alone. It is about 60 to 90 requests
a run; my estimate is 3 US dollars a run. Compare the two folders with `tests/gold_compare.R` as in
step 6.

It is not a blind set: it was written by the author of the skill. The file's header says which
seven response-option faults the skill has a check for and which six it does not. The six are the
fairer measure: if the skill helps only on the seven, it has learned its own test.

## How to read the table

Decide by these rules, written before any run so the result cannot bend them.

| Row of the table | Keep the skill if | Revise or remove it if |
|---|---|---|
| response-mapping found | both "with" runs beat both "before" runs by 2 or more of 7 | no run differs by more than 1 |
| Planted faults found | no "with" run is lower than the lower "before" run by more than 2 | it is |
| "fix" flags on the well-tested questions | the "with" runs total no more than 2 above the "before" runs | they total more |
| Flags citing a response-scales check, on well-tested questions | 3 or fewer a run | more: the new checks are overcalling |

A result between the two columns means the test is too small to say. Report it as that, and do not
keep running until one side wins.

## What this test cannot show

- **The skill was written with the answers in view.** The library document the new rules draw on,
  D006, is the paper these test questions come from. Three of its planted faults (no neutral
  midpoint, no not-applicable option, an asymmetric scale) are named in the rules' own source lines.
  A gain here is partly the skill being taught the test. The second set above is a step away from
  that, not a cure: a fair check needs questions written by someone who has not read the skill.
- **One question at a time.** The test reviews each question alone, so it says nothing about the
  checks on a whole questionnaire.
- **Twenty-seven questions.** Differences of one or two faults are within what two runs of the same
  code give.

## What to bring back

The table from step 6, the four run folders, what the calls cost, who checked which matches, and
anything that stopped or was refused.
