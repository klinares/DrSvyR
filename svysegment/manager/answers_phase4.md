# Manager's answers to the Phase 4 and 4b reports

Phase 4 (8,111 lines) and Phase 4b (8,115 lines) are accepted, with one item that must be
settled before anyone relies on an interviewer-design report. Do it as Phase 4c.

## 1. The degrees of freedom: diagnose before changing any display (do this first)

Your Phase 4 note says the interviewer design on the demo has 84 interviewers, the Design
screen shows 83, and the report prints 81 from `survey::degf()`. Your Phase 1 test 2 reported
83 for the same design. Those cannot all be the replicate design's figure.

A delete-one jackknife over 84 PSUs in one stratum should give 83. The value 81 is what the
documented design gives (84 sampling units in 3 strata). So first find out where the 81 came
from. Do not change the Design screen to 81.

1. For each kind on the demo, print: PSUs, strata, the number of replicates, and
   `survey::degf()` of the replicate design from `build_rep_design()` on the whole frame.
2. Print `state$measure$degf` (or its equivalent) as the Workspace computes it for the
   interviewer kind, and say which replicate design it was computed from.
3. Decide which of these is true, and say so in the report:
   - the P4-3 test built its interviewer report from a `measure` computed under the documented
     design, so 81 is a test artefact; or
   - the app can carry a `measure` from one design into a report for another (a stale-state bug,
     which Phase 1's clearing on Check design was meant to prevent); or
   - `survey::degf()` really returns 81 for this replicate set, in which case show the rank of
     the replicate weight matrix and explain it. Mark this **BLOCKING** and stop if so.
4. Fix what you find. Then make the Design screen, the status strip, the intervals and the
   report all read the degrees of freedom from one place, and add a smoke check that they agree
   for all three kinds, with the expected values written in (documented 81, interviewer 83,
   groups 49 on the demo).

The critical value for every interval comes from this number, so it is not a display matter
until item 3 is answered.

## 2. Long cut recodes

Yes: for a variable recoded by cut points, print each group as a range ("16 to 29"), not the
list of source values. Excluded values and Not stated print as now.

## 3. From Phase 4b

The side effect you noted is accepted: numbers the analyst typed in the survey context or
research question count as evidence.

## Rules

As before. The line total must not rise by more than 15. Write `manager/phase4c_report.md` and
stop.
