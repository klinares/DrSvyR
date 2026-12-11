# Manager's review of the Methodology page (`method_page()` in `R/ui_help.R`)

2026-12-10. Read against the code at `bb6b356`. Each point is marked (a) consensus,
(b) defensible but contested, or (c) the manager's inference. The JPSM course reference files
were not found on this machine, so citations are from the literature as the manager knows it,
not from the course files.

## 1. What is solid

- The page separates representation from measurement and says the tool works at the analysis
  stage. (a) Groves and colleagues (2009), *Survey Methodology*.
- Replicate intervals with the design's degrees of freedom, where the file records a design. (a)
- The small print on what is not addressed, and the honest "not tested" line.

## 2. Where it says more than the tool does

1. **"Every interval computed from how the sample was collected"** and **"Respondents are drawn
   in clusters, within strata, and weighted."** True of the documented design only. For the
   interviewer and weight-only designs the file records no sample design, and DESIGN section 3
   already says so: the intervals reflect interviewer workload and the weights, or the weights
   alone. A reader of this page with a phone file is told the opposite. (a)
2. **"Measurement error in the answers."** In the total survey error framework, measurement
   error is the gap between an answer and the true value, from the respondent, the interviewer,
   the question or the mode. (a) The tool does not estimate or correct that. What it handles is
   classification error: the chance that a respondent is placed in the wrong segment *under the
   fitted model*. Latent class models can be used to study measurement error (Biemer 2011,
   *Latent Class Analysis of Survey Error*), but that needs repeated or parallel measures of one
   thing with an identifiable error structure. A segmentation of six attitude items is a
   typology, not a true score. (c) Calling this "addresses measurement error" will be read by a
   methodologist as a claim the tool cannot back.
3. **The corrected estimates are shown, but the tests are not on them.** The differences marked
   as resolved are tested on the uncorrected, design-based shares (Phase 4e report, section
   4.2). The page implies the correction carries through. (a) as a description of the code.
4. **Three limits the app's own report states and this page leaves out** (`results.R`, the
   methods table):
   - Group-comparison intervals hold the fitted model fixed. Only the classification table is
     rebuilt in each replicate, so they are too narrow; the reference implementation measured
     about a factor of two on one variable. Standard three-step practice (Bolck, Croon and
     Hagenaars 2004; Vermunt 2010), but a limit. (a)
   - Each question is assumed to work the same way in every group compared. Untested. A real
     difference and a difference in how a question is understood look the same. (a)
   - The weights are treated as fixed: raking or nonresponse adjustment is not redone in the
     replicates. (a)
5. **Also missing:** the intervals are conditional on the number of segments the analyst chose
   and on the model being right; and tests are not adjusted across the variables examined
   (HANDOVER section 7). (a)

## 3. Something the page undersells

On a phone survey with interviewer IDs, the delete-one-interviewer jackknife lets the intervals
carry variation between interviewers. Interviewer variance is a measurement error component
(Kish 1962). (a) So for that design the tool does reflect one real source of measurement error
in its intervals. Two cautions: it is included in the interval, not estimated separately; and
it is only cleanly interviewer variance if cases were assigned to interviewers at random.
Otherwise it is mixed with whatever differs between interviewers' caseloads (shift, region,
language). (a) Whether assignment in Kevin's phone files is close to random is not known. (c)

## 4. Proposed text

For the worker, when the manager queues it. Same three cards, same plain register. Replace the
sentences named; keep everything else.

**What this tool is.** Replace "with every interval computed from how the sample was collected"
with "with every interval computed from the design the file records".

**The source of error it addresses.** Keep the first paragraph, ending "addresses these:". Then:

- **Sampling error.** "Where the file records strata and sampling units, every interval comes
  from replicate weights built from that design, and the degrees of freedom are the design's.
  Intervals that ignore the design are too narrow. Where the file records only interviewers, or
  only a weight, the intervals reflect that and no more: they cannot reflect a sample design
  the file does not record."
- **Variation between interviewers** (phone surveys). "With interviewer IDs, one interviewer at
  a time is left out, so the intervals include the variation between interviewers. It is not
  reported separately, and it is mixed with any differences between the cases each interviewer
  was given."
- **Uncertain placement.** "The segments are a model's summary of the answers, not something
  that could be observed directly. Placing a respondent in one segment can be wrong, so the
  tool reports how certain the placements are and shows estimates corrected for wrong
  placements beside the uncorrected ones. Differences between groups are tested on the
  uncorrected ones."

Small print, replacing the present paragraph:

"It does not address coverage, nonresponse beyond the weights supplied, question wording, or
data processing. The weights are taken as fixed. The intervals take the number of segments and
the fitted model as given; for comparisons between groups this makes them narrower than they
should be. Each question is assumed to mean the same thing in every group compared. Tests are
not adjusted for the number of variables examined. A quota or opt-in sample gets model-based
intervals, which hold only if the weights account for who was selected; the report says so."

**How it was tested.**

- Replace "It has also been run against a real model, twice, with every reply read." with "It
  has also been run against a real model, with every reply read." (the count goes stale).
- Add to the small print (Kevin confirmed on 2026-12-10 that the estimator has never been run
  on simulated data with a known answer): "No test compares the
  intervals with a known answer, so the tests show the results are unchanged, not that the
  intervals cover the truth as often as stated."

## 5. Open questions for Kevin

1. Answered 2026-12-10: no, never. The sentence above goes in. A simulation with a known answer
   is the largest gap in the testing; it is not queued and would be new scope.
2. Are phone cases assigned to interviewers at random, or by shift, language or region? It
   decides how the interviewer line may be worded, and it is one more reason to look at the
   first real file's workload table.
3. The card's heading is "The source of error it addresses", singular, from the shared
   template. With three bullets it should read "The sources of error it addresses". That is a
   template change, so it touches the other tools.

## Rules for the worker when this is queued

Text only: `method_page()` in `R/ui_help.R`. Do not change `method_ui()`'s heading or the
template: question 3 is not answered. Use the interviewer wording in section 4 as written; it
is safe whichever way question 2 is answered. No estimate changes. Use `estimator_words()` or `design_words()` if the page should
say "model-based" under a quota; say so in the report if it cannot, since the page is static.
Line total up by at most 8. Smoke test passing; a short report; stop.
