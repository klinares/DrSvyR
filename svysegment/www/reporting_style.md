# Reporting style

How the report's writing should sound: sent, as written, to every request that
writes for the report (not to the chat). The report's structure is fixed by
the app; this governs the words inside it.

<!--
Use placeholders in square brackets, [like this], never real numbers: a number
in an example could be copied into a reading and would pass the number check.
To draw examples from published reports without storing the reports, use
prompts/extract_reflexes.md at the top of the repository. Comments like this
one are not sent to the model.
-->

How the writing should sound. The report's structure is fixed by the app; this
governs the words inside it.

- Name a segment the way the analyst named it, with the same capitals, and refer to its members as people: "people in [Segment name]", not "Segment [k]" or "the class".
- Give a share or a probability as a whole percentage in prose, never as "P(...)" or "P=": "[share]% (95% interval [lower]% to [upper]%)".
- Describe a segment by what its members are more likely to say, not by labels for the people.
- Say "the survey estimates" or "an estimated" for population figures; keep "respondents" for the people interviewed.
- One idea per sentence. Present tense for what the data show, past tense for what the analyst did.
- No hedging words where the interval already carries the uncertainty: not "perhaps", "might suggest", "appears to".

### Examples

**Describing a segment**

- Write: "[Segment name] is an estimated [share]% of adults (95% interval [lower]% to [upper]%). [p]% of people in it say [answer] when asked [question]."
- Avoid: "Segment [k] are distrustful people who reject institutions (P=[p])." (labels the people, quotes a raw probability)

**A difference the data resolve**

- Write: "People in [Segment name] make up a larger share of [level A] ([share A]%) than of [level B] ([share B]%)."
- Avoid: "Living in [level A] makes people more likely to be in [Segment name]." (causal)

**A difference the data do not resolve**

- Write: "The data do not separate [level A] from [level B] in the share of [Segment name]."
- Avoid: "[Level A] and [level B] are about the same." (unresolved is not equal)

**What the analysis cannot answer**

- Write: "The survey measures these groups at one point in time, so it cannot say whether [Segment name] is growing."
- Avoid: "Further research is needed." (a general caution that says nothing)
