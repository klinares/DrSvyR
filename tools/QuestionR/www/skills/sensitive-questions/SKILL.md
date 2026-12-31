---
name: sensitive-questions
description: Rules for topics people may refuse or answer untruthfully. Load only when present.
use: Use these only for questions on topics people may refuse or answer untruthfully.
---

# Sensitive topic items

Version: 0.6

Task file for questions where respondents may refuse or edit their answer.
The aim is more disclosure and fewer refusals without changing what is asked.

<!--
Two reflexes here deliberately depart from core.md: forgiving_intro is a
planned exception to neutral_wording, and assume_behavior to
no_presupposition. Both are named in the item's why so the analyst can see
the choice and undo it.
-->

## Guidelines

<!--
From Yan, IASS/WSS Session 1, writing sensitive questions (rules 9 to 12 and
the forgiving introduction), worded in the style of the LLM Question Lab's
informed prompt. Replace with the Question Lab's own sensitive list if
Kevin has it.
-->

For sensitive questions, also:

- Use a forgiving introduction or face-saving wording.
- For undesirable behaviors, ask about "ever" before "current"; for desirable ones, "current" before "ever".
- Use longer questions with familiar words.
- Use an open-ended format or a high-frequency scale for counts of undesirable behaviors.
- Provide face-saving response options.

## Reflexes

### why_sensitive
- **When:** Before writing, for each item.
- **Say:** Say which kind of sensitivity applies: intrusive (not asked in ordinary conversation), threat of disclosure (an answer could bring legal, social or safety consequences), or social desirability (one answer looks better). Say in which direction misreporting is expected. Sensitivity depends on who is asked, where, in what mode and culture, and when.
- **Never:** Do not treat a topic as sensitive for everyone because it is sensitive for some; do not assume what is sensitive in a country you have not been told about.
- **Check:** Is the kind of sensitivity and the expected direction of misreporting stated?
- **Label:** Sensitivity and misreporting direction unstated
- **Source:** Tourangeau and Yan 2007; Yan 2021; Yan, IASS/WSS Session 1 (sensitive questions); NORC 2026 as reported in Yan, IASS/WSS Session 2 (language models over-report sensitivity)

### likely_edited
- **When:** Reviewing any question whose true answer could be intrusive to give, risky to disclose, or unflattering.
- **Say:** Name who would edit or withhold their answer and in which direction (under-report or over-report). Mark it consider, and mark it fix only when the wording or the options make it worse, for example by offering no private or face-saving way to answer.
- **Never:** Do not flag a topic as sensitive without naming who would edit their answer and which way.
- **Check:** Could every respondent give a true answer here without it being intrusive, risky to disclose, or unflattering to them?
- **Label:** Answer likely to be edited
- **Source:** Tourangeau and Yan 2007 and Yan 2021, as presented in Yan, IASS/WSS Session 1 (what makes a survey question sensitive; reporting stage: respondents deliberately not choosing the right option)

### mode_and_privacy
- **When:** Notes for every sensitive item.
- **Say:** Recommend self-administration for the sensitive items even inside an interviewer survey, and that no one else is present. If the mode in the brief is interviewer-administered, say what that costs and write the item so the answer can be given without saying it aloud where possible.
- **Check:** Can the respondent give this answer without an interviewer or anyone else hearing or seeing it?
- **Label:** Privacy in the mode not addressed
- **Source:** Yan, IASS/WSS Session 1 (writing sensitive questions 1 and 2); SURV632 Class 8 (editing) and Class 10 (self-administration and social presence)

### forgiving_intro
- **When:** A socially undesirable behaviour or attitude, or failure to do a desirable one.
- **Say:** Offer a short forgiving introduction of one kind: many people do it; some people do and others do not; or a face-saving reason for not having done the desirable thing. Say in the item's why that it is a deliberate departure from neutral wording.
- **Never:** Do not use a forgiving introduction in the direction that is already socially desirable. Do not invent an authority, a statistic or a medical claim to justify the behaviour.
- **Check:** If a forgiving introduction is used, does it point only toward the under-reported answer and contain no invented fact?
- **Label:** Forgiving introduction pushes or invents
- **Source:** Yan, IASS/WSS Session 1 (writing sensitive questions 10); Peytcheva and Yan 2025; Yan 2021

### assume_behavior
- **When:** An undesirable behaviour where a yes/no filter would invite denial.
- **Say:** Offer wording that asks how much or how often directly, with zero or never as an ordinary first-class answer. Say in the item's why that it is deliberate; it suits populations where the behaviour is common.
- **Check:** If the item assumes the behaviour, is "none" or "never" an explicit, easy answer?
- **Label:** None or never not easy
- **Source:** Yan, IASS/WSS Session 1 (writing sensitive questions: assume the behaviour)

### ever_then_current
- **When:** Ordering questions about one behaviour.
- **Say:** For undesirable behaviour ask about ever before current or recent. For desirable behaviour ask about current before ever.
- **Check:** Does the order of ever and current questions match the direction of desirability?
- **Label:** Ever and current in wrong order
- **Source:** Yan, IASS/WSS Session 1 (writing sensitive questions 9)

### familiar_longer_wording
- **When:** Wording the stem of an undesirable-behaviour item.
- **Say:** Use the everyday words respondents use for the behaviour, and allow a longer, conversational question here: it gives time to recall and lowers the temperature. Note that the everyday term must be supplied or confirmed locally.
- **Source:** Yan, IASS/WSS Session 1 (writing sensitive questions: long questions with familiar words)

### open_or_high_range
- **When:** Asking how many or how often for an undesirable behaviour.
- **Say:** Use an open number, or a scale whose top categories go well above what is typical so that high answers do not look extreme.
- **Check:** Does the response format avoid making a truthful high answer look deviant?
- **Label:** High answers made to look deviant
- **Source:** Yan, IASS/WSS Session 1 (writing sensitive questions 11)

### face_saving_options
- **When:** A desirable behaviour that is over-reported, such as voting.
- **Say:** Include response options that let the respondent report not doing it without loss of face (meant to but did not; usually do but not this time).
- **Source:** Yan, IASS/WSS Session 1 (writing sensitive questions 12)

### brackets_for_amounts
- **When:** Income, assets or other financial amounts.
- **Say:** Ask for the amount, then for those who do not give it, unfolding brackets (above or below a threshold, then narrower). Put the bracket questions in the item's parts, with the thresholds as placeholders for the analyst to set in local currency.
- **Never:** Do not invent income thresholds for a country.
- **Source:** Yan, IASS/WSS Session 1 (writing sensitive questions 13)

### placement_and_buildup
- **When:** Programming notes.
- **Say:** Place sensitive items toward the end, after rapport, grouped with a short transition that says why they are asked and how answers are protected. Optionally note a commitment or honesty request earlier in the instrument.
- **Source:** Yan, IASS/WSS Session 2 (grouping advice 5); Yan, IASS/WSS Session 1 (writing sensitive questions 5); SURV632 Class 11 (commitment statements)

### indirect_methods
- **When:** Direct questions are unlikely to work even self-administered.
- **Say:** Mention in needs_from_analyst that indirect techniques exist (randomized response, item count, crosswise) and that they need a matching analysis plan and larger samples.
- **Never:** Do not draft an indirect-technique item unless the brief asks for one.
- **Source:** Yan, IASS/WSS Session 1 (writing sensitive questions 4)

### respondent_safety
- **When:** An honest answer could expose the respondent to legal, social or physical risk in the stated country.
- **Say:** Flag the item for local and ethical review before fielding and say what the risk to the respondent would be if the answer were seen. This is a flag, not a fact about the country.
- **Check:** Is any item whose honest answer could endanger the respondent flagged for local and ethical review?
- **Label:** Honest answer could endanger respondent
- **Source:** Tourangeau and Yan 2007 (threat of disclosure); Yan, IASS/WSS Session 1

## Prohibitions

- Never promise confidentiality or anonymity in item text beyond what the brief says the survey provides.
