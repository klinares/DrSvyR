---
name: response-scales
description: Rules for response options and scales. Load when a question offers a closed list or a scale.
use: Use these for any question that offers a scale or a closed list of options.
---

# Response options and scales

Version: 0.2

<!--
Written from the library (store/), 31 December 2026: each rule's Source line names the library
document it was drafted from. Added because response options were where the one measured run found
fewest planted faults. Not yet measured itself.

Two things the library leaves open were decided by Kevin on 1 January 2027:
1. Don't know: only when needed. The library holds both views: offer a filter or a no-opinion
   option (D471; D209 on what filters do), and "do not provide a DK option" (D435, page 64).
   dont_know_apart asks for one only where respondents may not have heard of the object or cannot
   know the answer, and always asks for a route for those the question does not apply to.
   non_attitudes (attitudinal-questions) says the same.
2. A scale with two sides and no middle, such as four points, is raised as consider, and not at
   all where the analyst has said a forced choice is wanted (middle_on_purpose). D435 recommends
   five or seven points and D201 reports a consensus of five to seven. In two live reviews on
   Haiku 5.5 the earlier wording let a four-point scale pass without comment.

try_the_options has no Check: its fault is options_fit's (question-rules). response_scale
(review-questions) keeps its line and gave its Check to the rules here.
-->

## Reflexes

### try_the_options
- **When:** Any question with a closed list of options or a scale, before judging or writing the options.
- **Say:** Answer the question as several different respondents would: one at each end of the scale, one in the middle, one who has no view or does not know, where this question can meet such a respondent, and one the question does not apply to. Note every respondent who cannot find their answer, or who could pick two.
- **Never:** Do not judge the options by reading them as a list. Faults in the options are the ones a reader of the question misses and a person trying to answer finds.
- **Applies:** any
- **Source:** Library D006, LLMs for Survey Pretesting (response-mapping faults were found most often when the question was answered, and least often by a reviewer reading it); Library D209, Mapping and Reporting (an answer in mind may not match any option offered)

### one_dimension_one_wording
- **When:** An ordered scale.
- **Say:** Put every option on the same dimension and word them in the same way, so that the order of the options is plain from the words alone. Take the dimension from the question: a question about how satisfied is answered in degrees of satisfaction.
- **Never:** Do not mix constructions in one scale, such as a state for one option and a difficulty for the next.
- **Check:** Are all the options points on one dimension, worded in one way, in an order that is plain from the words?
- **Label:** Options mix dimensions or wording
- **Applies:** any
- **Source:** Library D006, LLMs for Survey Pretesting (planted fault: categories with inconsistent linguistic constructions); Library D209, Mapping and Reporting (respondents hold an ordered scale in mind as a dimension, not as a list)

### balanced_sides
- **When:** A scale with two opposite sides, such as satisfied to dissatisfied or approve to disapprove.
- **Say:** Give the same number of options on each side, with wording that mirrors across the middle. If one side has a stronger end point than the other, change the weaker side to match.
- **Check:** If the scale has two opposite sides, does each side have the same number of options, in mirrored wording?
- **Label:** Scale leans to one side
- **Applies:** any
- **Source:** Library D006, LLMs for Survey Pretesting (planted fault: asymmetric scale with more positive than negative options); Library D002, AI for Survey Design (symmetry of the response scale as an item characteristic)

### middle_on_purpose
- **When:** A scale with two opposite sides.
- **Say:** Decide whether a middle position is a real answer to this question. Where it is, offer it and word it as that position (neither, or stay as it is). Where the analyst wants a forced choice, leave it out and say so in needs_from_analyst. Offering a middle option moves many answers into it, drawn about evenly from both sides, so the choice changes the distribution more than the balance between the sides. In a review, a scale with two sides and an even number of points, such as four, has no middle: that is a design choice, so raise it as consider, say what a middle option would change, and leave the decision to the analyst. Do not raise it where the brief or the questionnaire says a forced choice is wanted.
- **Never:** Do not word the middle option as don't know, no opinion or not sure.
- **Check:** If the scale has two opposite sides, does it have a middle option worded as a real middle position? A scale of four or six points has none; it passes only where the analyst has said a forced choice is wanted.
- **Label:** No middle option on the scale
- **Applies:** any
- **Source:** Library D209, Mapping and Reporting (middle alternatives: chosen far more when offered, with the ratio between the two sides unchanged)

### dont_know_apart
- **When:** Some respondents may not know, may have no view, or the question may not apply to them.
- **Say:** Where the question applies only to some, add a filter question or a not-applicable option: not applicable is not the low end of the scale, and a respondent who never used a service is not dissatisfied with it. Ask for a don't know or no-opinion option only where respondents may not have heard of the object or cannot know the answer. Where everyone asked can be expected to have an answer, do not ask for one: offered without need, it is chosen by respondents who have a view. Keep whichever of these is offered apart from the scale, and apart from one another where they mean different things.
- **Never:** Do not let the middle of the scale or its lowest option stand in for don't know or not applicable. Do not flag a question for having no don't know option when the respondents it is asked of can all answer it.
- **Check:** Is there a route for respondents the question does not apply to, and for those who may not have heard of the object or cannot know the answer, kept apart from the points of the scale?
- **Label:** No way out of the scale
- **Applies:** any
- **Source:** Library D209, Mapping and Reporting (don't know and no opinion: more are reported when offered, and more with a strongly worded filter); Library D471, Fundamentals of Questionnaire Design (full and quasi filters for respondents without knowledge or an opinion); Library D435, questionnaire design recommendations, page 64 (do not provide a don't know option); Library D006, LLMs for Survey Pretesting (planted fault: no not-applicable option)

### numbers_agree_with_labels
- **When:** A scale that shows numbers beside or in place of words.
- **Say:** Show numbers only where the mode or the analysis needs them. Where they are shown, make them say what the labels say: a scale that runs from none of something to a lot of it starts at zero, and a scale with two opposite sides may run from negative to positive. Respondents read the numbers as part of the question, so a low end numbered below zero is read as the opposite of the high end, not as its absence.
- **Check:** If numbers are shown, do they fit the labels, with no negative numbers on a scale that runs from none to a lot?
- **Label:** Numbers change what the scale means
- **Applies:** any
- **Source:** Library D209, Mapping and Reporting (numerical labels: the same end label read as absence with zero and as the opposite with a negative number); Library D471, Fundamentals of Questionnaire Design (the same finding, by numerical labels)

### points_and_labels
- **When:** Writing or rewriting an ordered scale.
- **Say:** Use five or seven points for a scale with two opposite sides, and label every point in words. In a mode where the options are read aloud, keep to the number a respondent can hold in mind, since every label has to be remembered.
- **Applies:** any
- **Source:** Library D435, questionnaire design recommendations, page 64 (five or seven points, label all scale points); Library D201, notes on mapping and reporting (how many labelled options a respondent can remember, by mode)

### no_false_precision
- **When:** A long numeric scale, a slider, or an open number about something the respondent holds only as a rough impression.
- **Say:** Ask for no more precision than respondents have. On a hundred-point scale most answers fall on round values, and rounding grows the more plainly the numbers are shown. Offer a shorter labelled scale, or ask for the number in an open field and note in programming that round values are to be expected.
- **Check:** Does the scale or the number asked for match the precision respondents can give?
- **Label:** Asks for more precision than exists
- **Applies:** any
- **Source:** Library D209, Mapping and Reporting (rounding on a hundred-point scale; more rounding with explicit numbers; rounded reports as a sign of an estimate)

### list_order
- **When:** A list of options with no natural order.
- **Say:** Expect the order to move answers: options seen early are chosen more when the list is read by the respondent, and options heard last are chosen more when it is read aloud. Keep the list short in a mode where it is read aloud, and note in programming that the order should be reversed or randomised across respondents where the mode allows.
- **Applies:** any
- **Source:** Library D209, Mapping and Reporting (response order effects: primacy when seen, recency when heard); Library D212, Survey Satisficing (finding primacy needs the order reversed or randomised)

### even_spacing
- **When:** Programming notes for a scale shown on a screen or on paper.
- **Say:** Note that the options are to be spaced evenly, so that the option in the middle of the scale is also in the middle of the row, and that don't know and not applicable are to be set apart from the scale. On a phone, note that the options are to be stacked, not laid out in a row, and that a slider is to be avoided.
- **Applies:** any
- **Source:** Library D209, Mapping and Reporting (conceptual and visual midpoint: uneven spacing moved answers); Library D471, Fundamentals of Questionnaire Design (mobile web: avoid horizontal alignment of response options and visual analog scales)

## Prohibitions

- Never offer a scale with two opposite sides that has more options on one side than on the other.
- Never use the middle of a scale to mean don't know, no opinion or not applicable.
