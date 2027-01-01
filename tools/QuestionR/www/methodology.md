# How QuestionR works and what stands behind it

<!-- The Methodology page is built from the "## " sections of this file, by their names
(method_page() in R/tool_questionr.R): "What this tool is", "The sources of error it addresses"
and "How it was tested" are its three cards; the sections named in METHOD_MORE follow, in that
order. "Limits" is also what the report gives as the tool's limits. -->

## What this tool is

QuestionR uses an AI model as an **expert reviewer** of survey questions and as an **item writer**. The model is not asked for its opinion. It is given written rules of questionnaire design, called AI reflexes, and applies them to your questions. This note says what error the tool works on, which frameworks the reflexes come from, and what the tool can and cannot tell you.

### How it works

![How QuestionR works: the analyst pastes questions or describes a construct; the AI reviewer applies the reflexes; the analyst reads the bottom line and fixes; the analyst copies into Word.](how_it_works.svg)

1. You paste questions, or describe what you want to measure.
2. Two AI assistants apply the reflexes, one after the other. The first, in a postdoc role, reviews your questions or drafts new ones. The second, in a faculty reviewer role, checks that work: it approves it, or sends it back once with its objections. For new questions it also edits the draft into the final version.
3. You read the result, with how the second look ended, change anything that is not right, and copy it into Word.

### The team, its skills and the tool around them

QuestionR is not one AI model answering on its own. It is a program, the harness, that runs two AI
assistants, gives each a narrow job, and checks what each returns before you see it.

**The harness** is the tool's own program around the models. It splits a long questionnaire into parts, sends
each part to an assistant, and checks every reply: that it has the form asked for, that words it
quotes are really in your question, and that a flag marked "fix" comes with a rewrite. A reply that
fails is sent back with the reason; a reply gets three attempts at most. It also limits how many requests an assistant
can make for one message, and nothing is sent to a model before you approve the brief and press **Run**.

**The team.** Each assistant has a written role: who it is, what it must never do, and the form of its reply.

| Role | What it does |
|---|---|
| Interviewer | Asks you for the brief in the chat. It never reviews or writes a question |
| Postdoc | Reviews your questions, one part at a time, or drafts the new items |
| Faculty reviewer | Reads the questions itself, then checks the postdoc's work: a flag that does not hold, a fault that was missed, a rewrite that adds a fault. For new items it edits the draft into the final version |

The faculty reviewer can send the work back once. The result says how that ended: agreed, agreed
after one revision, not agreed (with the objection beside the question), or no verdict. No verdict
is never shown as an approval, and "agreed" is about the review, never a statement that a question is fine.

**The skills.** A skill is a short written method for one kind of question or task. There are nine,
made from the reflexes listed at the foot of this page: the rules every question must meet,
how to review, how to draft, how to edit, and the rules for attitudinal, behavioral and sensitive
questions, for response options and scales, and for the survey mode. An assistant opens only the skills its task needs, so a
questionnaire with no sensitive items is not reviewed against the sensitive-item rules.

## The sources of error it addresses

**Measurement error** is the gap between the answer a person gives and the answer that is true for them. It happens when people do not understand a question the way you meant it, cannot remember what you ask about, have to guess, or change their answer before giving it.

![The Total Survey Error framework: the measurement side (construct, measurement, response, edited response) in colour, and the representation side (target population, sampling frame, sample, respondents, postsurvey adjustments) in grey, meeting at the survey statistic.](fw_tse.svg)

*A survey result can be off because of the questions (left) or because of who answered (right). QuestionR works on the left side, and only on the part that comes from the questionnaire itself. It does not address interviewers, how the survey is fielded, or who was sampled and who responded.*

### Measurement error

**In plain words.** Measurement error is the gap between the answer a person gives and the answer that is true for them.

**More precisely.** For respondent *i*, the reported value is the true value plus an error: *y = &mu; + &epsilon;*. When the errors lean one way across respondents (people under-report drinking, over-report voting), the estimate is **biased**. When they scatter in both directions (people guess at a number they cannot recall), the estimate is noisier and its **reliability** falls, and relationships with other variables look weaker than they are. The true value is often unknowable, which is why questions are judged by what a respondent has to do to answer them.

In the Total Survey Error framework (the figure above), measurement error sits on the measurement side, between the question and the answer. **Validity** sits one step earlier, between the concept you care about and the question you ask. Processing error comes one step later, when answers are coded and edited. Questionnaire design works on validity and measurement error.

Measurement error has several sources: the respondent, the interviewer, the mode of data collection and the questionnaire. QuestionR sees only the questionnaire, so that is the only source it works on.

*Groves et al. 2009. Survey methodology. Hoboken, N.J.: Wiley (Figure 2.5); Tourangeau, Rips and Rasinski (2000)*

## How it was tested

The reviewer is run on a published test set: 20 survey questions with 48 planted faults, and 7 well-tested questions from the European Social Survey that should draw few flags (Sturgis, Roberts and Robinson 2026).

{{gold_summary}}

Planted faults are clearer than real ones, and one run on one model is a guide, not a guarantee.

## From construct to question

![The goal of questionnaire design is to reduce measurement error: the question "Last week, did you work full-time, part-time, or did you not work at all?" shown three times, measuring the wrong concept, the right concept imperfectly, and the right concept with a response that differs from the true value.](start_example.svg)

A question can fail in three ways. It can measure the wrong concept (specification error). It can measure the right concept imperfectly (operationalization error). Or it can measure the right concept well and still receive an answer that differs from the respondent's true value (response error). The first two are failures of validity.

![Decomposition from a theoretical construct, nonfatal victimization, through dimensions and sub-dimensions to indicators, then the errors from conceptualization to operationalization to analysis.](fw_construct.svg)

To reduce the first two, move from an abstract concept with several dimensions to specific domains with one dimension each, and write a question for each domain. This is why Write questions asks you for the construct and not only the topic, and why the reviewer checks each question against the construct you name.

*Yan, IASS/WSS Session 1; Willimack and Snijkers (2012); Peytcheva and Yan (2025): Figure 1.1*

## The response process

![The survey response process: comprehension, retrieval, judgment or estimation, and reporting, with arrows for the undesirable response behaviors that lead to response error.](fw_response.svg)

To answer a question a respondent has to understand it, retrieve the relevant information, form a judgment or an estimate, and report an answer. A problem at any step is a source of response error:

- **Comprehension.** Long or negative sentences, two questions in one, an assumption that does not hold for the respondent, technical or ambiguous words, and what earlier questions suggest.
- **Retrieval.** Old information, frequent everyday events, dates, and things the respondent never noticed.
- **Judgment or estimation.** Respondents often have no ready attitude or count, so they build one on the spot and lean on whatever the context suggests.
- **Reporting.** Answers are sometimes edited before they are given, and the order, labels and layout of the options affect which one is picked.

Every flag QuestionR raises names the step it affects, and the bottom line of a review counts the questions that need a fix and names the most common faults.

*Tourangeau, Rips and Rasinski (2000), as presented in Yan, IASS/WSS Session 1*

## Response options and scales

Reporting is the last step, and the options a question offers can add error of their own. A respondent has an answer in mind and has to fit it to what is offered. The reflexes for response options come from this work:

- **The answer has to exist.** Someone at each end, in the middle, or to whom the question does not apply should each find one option that is true for them.
- **"Don't know" only when needed.** The sources disagree: some advise filtering out respondents with no opinion (Peytcheva and Yan, 2025), others advise against offering the option at all (Krosnick and Presser, 2010). The reviewer asks for one only where respondents may not have heard of the topic or cannot know the answer. That position is a choice made for this tool between the two.
- **One dimension, two even sides.** The options of a scale sit on one dimension in one wording, and a scale with two opposite sides has the same number of options on each.
- **The middle is a choice.** Offering a middle option moves many answers into it, drawn about evenly from both sides. A scale with two sides and no middle, such as four points, is raised for you to consider, not as a fault, and not at all where you have said a forced choice is wanted. "Don't know" and "not applicable" are kept apart from the middle.
- **Numbers carry meaning.** A low end numbered below zero is read as the opposite of the high end, not as none of it.
- **No false precision.** On a long numeric scale most answers fall on round values.
- **Order matters in a list.** Options seen first are chosen more when the list is read, and options heard last when it is read aloud.

This group of reflexes was added after the test reported above, so that test does not cover it.

*Tourangeau, Rips and Rasinski (2000); Schuman and Presser (1981); Schwarz and others (1991); Krosnick and Alwin (1987); Krosnick and Presser (2010); Peytcheva and Yan (2025); Sturgis, Roberts and Robinson (2026)*

## Sensitive questions

![What makes a survey question sensitive: intrusiveness, the threat of disclosure, and social desirability.](fw_sensitive.svg)

A question is sensitive when it is intrusive, when answering carries a risk of disclosure to the survey organization or someone else, or when one answer looks better than another. Sensitivity is not fixed: it changes with where and how a question is asked, who answers, the culture and the time. The reflexes for sensitive topics come from this work: private, self-administered answering where possible, forgiving and familiar wording, the order of "ever" and "current" questions, open or high-range answer formats, and answer options that let people report without losing face.

*Tourangeau and Yan (2007); Yan (2021); Peytcheva and Yan (2025)*

## An example

A question about a foreign leader as it might first be written:

> **Don't you agree that [Name], the president of [Country], has not been a strong and trustworthy leader lately?**
> Yes / No

The same question after review:

> **Have you heard or read anything about [Name], the president of [Country]?**
> Yes / No
>
> *If yes:* **Do you have a favorable or an unfavorable opinion of [Name]?**
> Very favorable / Somewhat favorable / Somewhat unfavorable / Very unfavorable / Don't know

Each change removes one source of measurement error:

| What changed | Why | What it protects |
|---|---|---|
| "has not been" is now worded positively | With a negative in the question, "No" can mean two opposite things | Understanding the question |
| "strong and trustworthy" is now one overall opinion | A person may see the leader as strong but not trustworthy and has only one answer to give | Understanding the question |
| "lately" is gone | Each person would choose their own time span | Understanding the question |
| A first question asks who has heard of the leader | People who do not know a foreign leader would otherwise make up an opinion on the spot | Forming a judgment |
| "Don't you agree" is now "favorable or unfavorable" | The first wording tells people which answer is expected; the second names both sides | Forming a judgment |
| Yes / No is now a scale with "Don't know" | People with a mild view, or none, had no true answer to pick | Reporting the answer |

*An illustration written for this page. Like every rewrite from this tool, it has not been tested with respondents.*

## How the AI reviewer is kept in check

- **The rules are written down.** The reflexes are made into skills, one per kind of job or question, and each role loads the skills of its job before it answers. The program, not the model, writes each request and reads every reply.
- **Every flag must point at words.** A flag has to quote the words in your question that cause the problem. The program checks that the quote is really there and marks any flag where it is not.
- **Restraint is a rule.** The model is told to report only problems specific to the question and likely to change answers, and is warned about what AI reviewers over-report (sensitivity, burden) and what they miss (assumptions that do not hold for everyone, terms read differently by part of the population).
- **No facts about your country.** Local terms, dates and thresholds are left as [placeholders] for you.
- **A second look.** The faculty reviewer checks the postdoc's review or draft and may send it back once. The page says whether it agreed, shows each objection that still stands beside its question, and says so when it gave no verdict. Agreement is about the review or the edit, never about whether a question is sound. Two roles on the same model can share a blind spot, so this is a second pass and not an independent review.
- **Everything is recorded.** Each result can be downloaded with the models, the date, the reflex versions, the message you approved and a record of every turn.

## Limits

- **It is not a pretest.** It cannot tell you how real respondents will understand a question. Test the important questions with a few people from your survey population before fielding.
- It is an expert review and a draft. Expert methods are quick and involve no respondents, so they find only part of what testing finds. Test key questions with real respondents before fielding.
- Two runs on the same questions can differ. An AI model does not give the same review every time, most of all on long lists of items. For a questionnaire that matters, run it twice and read both.
- It can miss faults and can flag things that do not matter. Open the "consider" flags as well as the "fix" ones, and use your own judgment.
- It does not judge whether two language versions of a questionnaire are equivalent, and it does not translate.
- It sees only the text you paste. It does not see interviewers, visual layout, or how the survey is fielded.
- **Do not paste anything you may not share** with the AI service this office uses.

## The AI reflexes

A reflex is one written rule. It says when it applies, what to do, what never to do, and, for most rules, a yes-or-no question the reviewer asks of every question. The eight general guidelines for writing survey questions each have their own reflex, and there are further reflexes for behavioral, attitudinal and sensitive questions, for response options and scales, for survey mode, and for the questionnaire as a whole. Changing the AI model does not change the rules.

The list below is read from the skills themselves, so it is what each role is given. Open a group to see its rules and where each one comes from.

{{reflexes}}

## Sources

The materials the reflexes were drawn from. Each is kept in the DrSvyR library, where every page was checked against the original; the number is the document's number there. A rule may also name another library document by its number.

{{sources}}
