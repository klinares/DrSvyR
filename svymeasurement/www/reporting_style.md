# Reporting style

<!--
How the report's writing should sound: sent, as written, to every request that
writes for the report (not to the chat), by R/ai_reflexes.R.
-->

How the writing should sound. The report's structure is fixed by the app; this
governs the words inside it.

- Name a factor the way the analyst named it, with the same capitals: "[Factor name]", not "factor [k]", "F[k]" or its short key.
- Say what a high position means before comparing anyone on it, using the high end the analyst approved.
- A factor is a range people sit along, not a kind of person: "people in [group] sit higher on [Factor name]", never "[group] are [Factor name] people".
- Say how a position was measured: 0 is the population average and 1 is one standard deviation in the population, unless the request says that zero is the average of the people compared. It is not a percentage or a score out of anything.
- Say "the survey estimates" or "an estimated" for population figures; keep "respondents" for the people interviewed.
- Where a value is given as not determined, say the data do not determine it. Do not give a number for it, and do not guess its direction.
- One idea per sentence. Present tense for what the data show, past tense for what the analyst did.
- No hedging words where the interval already carries the uncertainty: not "perhaps", "might suggest", "appears to".

### Examples

<!--
Add examples here. To draw them from published reports without storing the
reports, use prompts/extract_reflexes.md at the top of the repository: it
returns bullets and write/avoid pairs in this format, with placeholders.
-->

**Describing a factor**

- Write: "[Factor name] is what the answers about [topic of the items] have in common. A high position means [high end]. The item that follows it most closely is [question]."
- Avoid: "[Factor name] causes people to answer [question] this way." (the model describes how answers go together, not why)

**A difference the data resolve**

- Write: "People in [level A] sit higher on [Factor name] than people in [level B]: [position A] against [position B], in standard deviations."
- Avoid: "Living in [level A] raises [Factor name]." (causal)

**A difference the data do not resolve**

- Write: "The data do not separate [level A] from [level B] on [Factor name]."
- Avoid: "[Level A] and [level B] have the same [Factor name]." (unresolved is not equal)

**How well the battery measures**

- Write: "A score summed over the items has an estimated reliability of [reliability] ([lower] to [upper]), on a scale from 0 to 1."
- Avoid: "The scale is valid." (reliability does not show that the items measure what they were meant to)

**How well the model fits**

- Write: "The model leaves [number] pairs of items more or less alike than it says, among them [question A] and [question B]."
- Avoid: "The fit is excellent, so the structure is confirmed." (several structures can fit the same answers)

**What the analysis cannot answer**

- Write: "Whether [question] means the same thing to [level A] and [level B] was not tested, so part of the difference may be about the question."
- Avoid: "Further research is needed." (a general caution that says nothing)
