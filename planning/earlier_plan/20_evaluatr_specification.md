# 20 · EvaluatR specification

22 December 2026. Draft 3, after one review and one check. Nothing here is built.

## The short version

EvaluatR takes one survey response file and its codebook. It can also take QuestionR's flags and a design declaration. For each question, R computes a few signs of possible trouble, such as the share who gave no answer. It writes them to a quality profile that EstimatoR may print. It never says a question is good, bad or biased.

**The central risk is a true difference, read as proof.** A question was flagged. More people left it unanswered than other questions, and the difference is statistically significant. A careful user concludes that the data confirm the flag. But questions differ for many reasons. I gave flags to real questions **at random**, so no flag could be right. The usual test "confirmed" 11.5% of groups of flags in one public file and 22.9% in another, where 2.5% is expected [run 02, 05].

**The protection.** Rank the flagged question among similar questions in the same file. It "stands out" only if it is in the top 5% of at least 19, and if the rank holds when the sample is redrawn. Fix one sign per flag before computing.

**This lowers false alarms. It does not end them.** I simulated files with 8 flags, 19 comparison questions and no wording fault [run 08]. If flags follow hard topics, as real ones probably do, **61% of files had a flag that stood out with no wording fault**. The usual test gave 99%. With random flags it was 20.5% at 1,000 people and 26% at 5,000, down from 90% and 95%. Those lower figures assume random flags and one spread between questions. So neither result settles anything about the question.

**The reach is small.** Page 18's 17 labels need four calculations. Only the no-answer rate can be compared fairly, so at most 11 labels can get a reading. The other six get a figure with a caution.

**Before you approve, note three things.** Only public-use files are accepted until your agency sets a threshold. You must state who was asked, question by question. Six other pages change (section 11).

| Decision (number in section 12) | My advice |
|---|---|
| 1 · Ban "confirms", "supports" and "agrees" for a flag and the data? | Yes. This is the heart of the page |
| 2 · Require 19 comparison questions and a stable rank before "stands out"? | Yes, though short questionnaires will get no reading |
| 3 · Four calculations only, and readings for the no-answer rate only? | Yes. Page 09's longer list waits |
| 4 · No rate without a declared "who was asked"? | Yes |
| 5 · Read the design declaration, never write one? | Yes. The interview stays in EstimatoR |
| 6 · Hide small counts only when a threshold is set, as in 16? | Yes. This replaces draft 1's floor of 10 everywhere |
| 7 · No model in the first release? | Yes |
| 8 · No list of respondents who gave the same answer throughout? | Yes. It invites deleting them |
| 9 · Refuse a profile when only the file's hash differs? | Yes. An imputed file looks the same otherwise |
| 10 · Show page 18's "exploratory" rows? | Yes, marked as such |
| 11 · Compare only questions asked of the same people? | Yes. Follow-up questions will often get no reading |
| 12 · Try it on paper first: how many of your real flags reach 19 comparison questions? | Yes, before any code |

## How to read this page

| Label | Meaning |
|---|---|
| **[run 01]** to **[run 09]** | I ran it in R 4.6.1. Scripts are in `data/`: `eva_01_explore.R`, `eva_02_central_risk.R`, `eva_03_indicators.R`, `eva_04_false_alarms.R`, `eva_05_rules.R`, `eva_06_labels.R`, `eva_07_page_checks.R`, `eva_08_draft2.R`, `eva_09_final_check.R`. `eva_00_env.R` lists package versions |
| **[run M]**, **[run B]**, **[run B3]** | A critic's script: `eva_crit_meas_1.R`, `eva_crit_build_1.R` and `_2.R`, `eva_crit_build_3.R`. I ran M and B again. I did not run B3 again |
| **[source]** | A publication or help page, named. Publications come through page 18 or research/13; I did not open them |
| **[mine]** | My judgement. **Every rule, limit and message without another label is mine** |

| Word | Meaning |
|---|---|
| **Indicator** | A number computed from the answers that may point to trouble. It is not a measure of error |
| **Item nonresponse** | A person was asked the question and gave no usable answer |
| **Universe** | The people who should have been asked a question |
| **Set** | Several questions sharing one answer scale, often shown as a grid |
| **Opposite item** | A question in a set worded the other way round |
| **Reading** | The one sentence R may attach to a flag after looking at the data |
| **Threshold** | The smallest count your agency lets you print (16 rule 9). None is set today |

**Public data used.** `psych::bfi`: 2,800 people, 25 personality items, collected on the web. `sjlabelled::efc`: 908 people caring for an older relative. `survey::yrbs`: 15,624 students, one variable, real design. `survey::nhanes`, `survey::api`, `mice::boys`, `mice::selfreport` and `carData::GSSvocab`. No respondent's row was printed.

## 1 · What it is for, and what it refuses

EvaluatR answers one question: **where should a person look first, and what did the answers do there?** It does not answer "is this question good?" No ordinary survey file can, because the file holds no true value to compare with (09; research/13, section B).

### What each indicator can and cannot show

The last column is all the tool may say. "In" means in the first version.

| Indicator | In? | What it can show | Innocent explanations | The tool may say |
|---|---|---|---|---|
| **No answer** (refused, don't know, left blank) | Yes | Many people who were asked did not answer | Sensitive or hard topic; late position; "don't know" offered on this question only; the person truly does not know; routing mistaken for silence | "{x}% of those asked gave no answer" |
| **"Don't know" rate** | Yes, as a part of the above | As above | An honest "don't know" is a good answer | The rate, shown apart from refusals |
| **Same answer down a set** (straightlining) | Yes | Identical answers where opposites make that odd | Real attitudes; every item points the same way; a true "never" to all; a short set | "{x}% gave the same answer to all {k} items" |
| **Round numbers** (heaping) | Yes | Answers gather on round values | Real quantities are round; the producer rounded them | "{x}% are multiples of {step}" |
| **Contradiction** with another question | Yes | Two answers break a rule you declared | The rule is wrong; the situation is unusual; the producer already edited the file | "{x}% break rule {id}" |
| **Agreeing regardless of content** (acquiescence) | No, as a measure of a person's habit | Agreement with opposites | Carelessness; the opposite is not exact | "Not available in this version" |
| **Extreme or middle answers** | No | Style, or real views | Strong or neutral opinions | The same |
| **Low variance** | No | People gave similar answers | People agree | The same |
| **Scale reliability** (alpha, omega) | No | Items move together | A repeated wording or shared answer habit also makes them move together. High reliability is not validity [source: research/13, M1] | The same |
| **Breakoff position** | No | Where people left | Length, a technical fault, a phone call | The same |

Three runs show how strong the innocent explanations are.

**The set decides the straightlining rate, not the people** [run 03, M].

| Set | Same answer throughout |
|---|---|
| Neuroticism items, all worded one way: 2, 3, 4 and 5 of them | 33.1%, 15.0%, 8.4%, 5.6% |
| Five conscientiousness items, two of them opposite | 0.66% |
| Six problems of caring, all worded one way | 10.6% |
| Those six plus three positive items | 0.11% |

In the third row, 92% of the "straightliners" had answered "never" to all six problems. That is a believable answer from someone who is coping.

**Rounding is real, but it is not bias.** The same 1,257 adults reported their weight and were weighed. Of whole-number reports, 40.7% were multiples of five, against 19.6% of the measurements [run 08]. The reported mean was also 1.1 kg lower. The rounding figure alone gives no hint of that [run 03].

**Some quantities are round.** Of adults in a US social survey, 43% reported exactly 12 or 16 years of schooling. Those are the years a high-school and a college degree take [run 03].

### The most dangerous way it misleads

An analyst would take, for each respondent, the flagged questions minus the unflagged ones, and test the mean. The arithmetic is right. It answers "are these questions different?" The user hears "is the flag right?"

I ran it with random flags. Each test should call 2.5% higher and 2.5% lower.

| Flags tested | Sign | In the first version? | "Confirmed" (higher) | Lower |
|---|---|---|---|---|
| Groups of 5 of 25 similar personality items | No answer | Yes | 11.5% | 14.6% |
| Groups of 4 of 18 mixed questions to carers | No answer | Yes | 22.9% | 58.8% |
| One at a time, the 25 items | No answer | Yes | 1 of 25; none after correction | 3 of 25 |
| One at a time, the 18 questions | No answer | Yes | 2 of 18; 1 after correction | 14 of 18 |
| Groups of 5 of the 25 items | Middle option | No | 38.0% | 38.2% |
| The same | Any of three signs | No | 78.9%; 73.5% after correction | Not counted |

[run 02, 05, 08]. **The evidence is not all one way.** In these two files, one flag at a time, few no-answer flags were falsely confirmed. The risk is largest when flags are pooled, when several signs may be tried, when questions differ a lot, or when samples are large.

Three things make this worse than an ordinary false alarm.

1. **More respondents make it worse.** In simulation the false-alarm rate per flag rose from 12.4% with 200 people to 32.5% with 5,000 [run 08, simulated].
2. **Correcting for the number of tests fails when questions truly differ.** Eight tests corrected by Bonferroni's method (dividing the 5% by the number of tests) still gave a false alarm in 83% of simulated files [run 08]. Where questions hardly differ, the correction works.
3. **It looks like independent evidence.** A model read the wording, and people answered the question. But a sensitive topic causes both the flag and the silence (18, "Mixed in").

Wrong routing makes larger errors, but they often look odd. This one looks like good news.

**The rule.** The evidence is the number of questions, not of respondents. Section 4 follows from that.

**Test.** The test that matters most uses flags that follow topic difficulty, with no wording effect. Fail if any sentence, count or profile field presents the result as support for the flags.

### What it refuses

- A quality score, a total, a grade, a traffic light, or a list sorted by worst question.
- To call a question biased, valid, reliable or good.
- Naming, listing, scoring or deleting respondents or interviewers.
- A judgement of QuestionR from one survey (18).
- Files that are not stated to be public-use, until your agency's threshold is set (16 rule 9). Restricted files, always.
- Standard errors for samples not drawn at random. Such files may be described without them.

## 2 · The indicators in the first version

Page 18's 17 labels lead to four calculations [run 06].

| Calculation | Labels | Which | Can get a reading? |
|---|---|---|---|
| `item_nonresponse@1`, whole universe | 8 | The "any file" rows | Yes |
| `item_nonresponse@1`, one group against the rest | 3 | Does not apply to every respondent; no truthful answer for non-doers; routing leads to inapplicable questions | Yes |
| `round_numbers@1` | 2 | Reference period; respondent must add up | No. Figure only |
| `contradiction@1` | 3 | Negation; overlapping sub-categories; routing on paper | No. Figure only |
| `same_answer@1` | 1 | Needless agree-disagree or grid | No. Figure only |

Of the 8 "any file" labels, 6 have published support. All three group labels rest on my inference alone [run 06; support as page 18 gives it].

**Why figures only for the last three rows.** The same-answer rate depends on the length of the set, the opposites and the scale. Round numbers depend on the unit and size of the quantity. Two contradiction rules share no scale at all.

### Definitions

Missing codes use page 15's names, plus `left_blank`. An empty cell counts as left blank.

| | No answer | Same answer | Round numbers | Contradiction |
|---|---|---|---|---|
| **Numerator** | Cases in the denominator coded refusal, don't know or left blank | Cases whose raw answers to every item are identical | Whole-number answers that are multiples of the declared step (5 unless you change it) | Cases that break the declared rule |
| **Denominator** | Cases in the universe | Cases in the universe of every item who answered every item | Whole-number answers from twice the step, less half a step rounded down (from 8, for a step of 5) | Cases with a usable answer to every question in the rule. For routing, cases outside the universe |
| **Legitimate skip** | Outside both | Outside both | Outside both | Outside both, except in routing rules |
| **Refusal, don't know, left blank** | In the numerator. **Three parts, never only a sum** | Case left out; number printed | Left out; number printed | Left out; number printed. For routing, not an answer |
| **Other missing code**, such as "not ascertained" | In the denominator. Printed as its own part, never in the main sign | Left out; number printed | Left out; number printed | As above |
| **Imputed by the producer** | A fourth part. See below | Case left out | Left out | Left out |
| **Needs** | A universe; codes that separate the parts | At least 4 items with keying declared; one opposite item before a flag may point to it | An open numeric item; not rounded by the producer | A rule from the closed list; "was the file edited?" answered |

**No answer.**

- If the file has one code for every kind of missing, R gives one part named "any reason", with a caveat.
- **Imputation hides it.** When I filled one item's gaps, as a producer might, its rate went from 1.29% to 0% [run 05]. Producers also replace answers that failed an edit, and those people did answer. So imputed values count as no answer only if the codebook says that is what the mark means. If the reason is not known, R prints the rate without them and with them, as a low and a high figure. If it is not known whether a column was imputed, the rate carries a caveat.
- **"Tick all that apply" is refused.** An unticked box and a skipped question look the same.
- **Open-text questions** get one figure, blank or not blank. No answer is shown, stored or exported.

**People who stopped early** were probably never shown the last questions. They are set apart only in two cases: the file has a "last question shown" column, or the question order is known and the person left at least 5 questions they should have answered blank, up to the last one. The rate is given with and without them. Fix before computing: the rank uses the rate without them. In a simulated file where nobody stopped early, this changed nothing. In one where 5% did, it found 215 of 255. The last question still read 3.9% where the truth was near 3% [run 08]. So the last four questions carry the note "Some of these people may have stopped early. This cannot be separated here."

**Round numbers.** No expected share is printed. Counting from 8 puts each multiple of five in the middle of its group. Smooth simulated counts then gave 19.9% to 20.6%. Counting from 10 gave 20.1% to 24.7%, so unrounded answers looked rounded [run 08]. The indicator is refused if more than half the answers are below the starting point.

**Contradiction.** You choose from three forms. You never type R code.

| Form | You declare | Broken when |
|---|---|---|
| Opposites | Two items, and which answers are on which side | The person is on the same side of both. "Agreed with both" and "disagreed with both" are counted apart. Cases at a midpoint are left out, and their number is printed |
| Parts and total | The parts, the total, the unit | The parts sum to more than the total |
| Routing | A universe taken from the questionnaire as a `rule` | A person outside the universe gave an answer |

- **Opposites.** On three opposite pairs of personality items, 28.5% to 34.4% were on the same side of both. Between 5.8% and 13.5% disagreed with both, which draft 1 ignored [run 08]. The screen says that agreeing with both is also what a habit of agreeing produces.
- **Routing.** With `everyone` or `routed_code` the form is refused: "The file's own code cannot be used to check itself." Blanks inside the universe are already in the no-answer rate, so they are not counted again.
- **The flag "Routing hard to follow on paper"** uses paper cases only. Their no-answer rate is printed beside the figure. If you cannot say which cases are paper, the flag gets no figure.
- If the producer edited the file, the figure shows what editing left. If editing is not known, it carries a caveat.

### Cautions printed with the figures

| Printed with | Fixed text |
|---|---|
| Every figure | "A normal rate does not clear the question. This is not a measure of error." |
| Same answer down a set | "Giving the same answer all the way down can be genuine." |
| Round numbers | "Round numbers are consistent with estimating rather than counting. They are not proof of poor recall. Some real quantities are round." |
| A flag page 18 marks "exploratory" (4 of the 17 labels [run 09]) | "Exploratory: little published work links this fault to this sign." |
| A flag it marks "adviser's inference" (4 of the 17) | "Reasoned, with no study behind it." |

The page and the report print the first three above each table, with or without a flags file and whatever the reading. The last two stand beside the flag's name. Each profile entry names the texts it needs, because EstimatoR may print one entry alone.

### Sample sizes, precision and holding back

An indicator is a share, so the proportion rows of 16 rule 1 apply, with one change (section 11). A figure that 16 sends to "review" is shown here with its note, as "computed with a caveat". Without this, you would approve hundreds of cells by hand. R applies the rows in order. The first four stop it. The rest can combine.

| | Condition | Result |
|---|---|---|
| 1 | A threshold is set and section 5 hides the count | Hidden |
| 2 | Fewer than 30 cases in the denominator or, with a design, 30 effective cases | Held back |
| 3 | With a design, no degrees of freedom: for example, one cluster in every stratum of a group (16 rules 2 and 16) | Held back |
| 4 | Interval too wide by 16 rule 1 | Held back |
| 5 | None or all in the numerator | "None of {n}" or "All {n}", with the sentence below |
| 6 | 1 to 9 cases in the numerator | Shown with "few cases". No reading |
| 7 | Fewer than 8 degrees of freedom, or one cluster in some but not every stratum of a group (16 rule 16) | Shown with a caveat |
| 8 | Anything else | Shown |

**With a design declaration**, each rate has a standard error and the interval of 16 rule 3. **With none**, the rate is unweighted and has neither. Row 4 then uses the width a simple random sample would have. R uses it silently and never prints it. The screen says: "No design was declared. This describes the people in the file. It is probably less precise than its number of cases suggests."

**Row 3:** for one school district the package gave a standard error of practically zero, on no degrees of freedom [run 09].

**None or all.** With a design: "None of {n} sampled cases. The true share could be as high as {x}%. Clustering could make it higher." For 40 cases that limit is 8.8% [run 03]. With no design: "None of {n}. This does not show that the share is zero." For all, the sentences are mirrored.

How many cases a rate needs [run 08; 30 degrees of freedom]:

| True rate | Shown, design effect 1 | 2 | 4 | Shown and able to get a reading in 80% of samples, design effect 1 |
|---|---|---|---|---|
| 2% | 180 | 360 | 730 | 630 |
| 5% | 220 | 450 | 890 | 280 |
| 10% | 110 | 210 | 420 | 140 |
| 20% | 50 | 90 | 180 | 70 |

The design effect says how many times larger the variance is than in a simple random sample. The middle columns suppose the sample hits the true rate exactly. The last column does not, and it adds the 10 no-answers a reading needs.

In the student survey, 44.0% had no value unweighted and 37.6% weighted. The design-based standard error was 2.32 points. Ignoring the design gives 0.40, nearly six times too small [run 03].

**Tests.** Hand-built files with known counts for each cell of the definitions table, each row above, and both paths, with a design and without. Include a value imputed after an edit, a "not ascertained" code, and a file where nobody stopped early.

### What waits, and why

| Waits | Why |
|---|---|
| Time per question, speeding, breakoff | Needs paradata: records of timing and of where people stopped |
| Agreement between two askings | Needs an independent reinterview |
| Differences between interviewers | Needs interviewer ids; mixed with area unless cases were assigned at random. Also sensitive for staff |
| Comparison with records or outside figures | Needs a second source |
| Mode and device comparisons | Needs random assignment |
| Acquiescence, middle answers, "other", option position | Computable in some files, but page 18 marks them "later". They would add more chances of a lucky hit per flag |
| Alpha and omega | They describe a set, not a question, and answer no flag |
| Response rates, coverage, balance | Need the full sample file or outside totals |
| Weight variation, design effects | They belong to EstimatoR's calculations |

Page 09 puts several of these in its "version 0". **I advise the shorter list.** The data-design declaration (D0 to D9 in 15) then waits too.

## 3 · Inputs

| Input | Required | Without it |
|---|---|---|
| Response file | Yes | Nothing runs |
| Codebook | Yes. Load one saved by EvaluatR or EstimatoR, or let R draft it. You approve | Nothing runs |
| Question-flags file | No | Rates are shown; no readings |
| Design declaration | No | Unweighted, no standard errors |

All four are loaded in the first stage, so R knows the design columns and the reviewed questions before it drops anything. ExpeRt's calculation requests are not read in the first version.

### The response file

Page 19 section 3 applies: source stated first, formats, size limits, neutral column names, missing codes set before any calculation, deletion on refusal. Four things differ.

| Point | Page 19 | Here |
|---|---|---|
| Missing codes | Set to missing; the reason is kept | The reason **is** the data. Each code must be marked refusal, don't know, legitimate skip, other or left blank |
| Working columns | Up to 200, chosen by you | The same limit. All reviewed questions are proposed, so none is quietly left out |
| Undeclared 9999 | Stops until explained | The same. Here it would also hide nonresponse |
| Text columns | Open text unless you mark a category | The same, with one shortcut. In a CSV every worded answer ("Agree") is text. R offers "These are categories" for several columns at once, only where at least 10 cases hold every value |

### The codebook: who was asked?

**This decides everything about no-answer rates.** In the student survey, 44% have no value on a question about bicycle helmets [run 03]. I believe most of them do not ride a bicycle. The help page does not say so, and nothing in that extract does. Read as nonresponse, it would be the worst question in the survey.

| Answer | What R does |
|---|---|
| `not_known` | **No rate.** R prints "{x}% have no value, for any reason", and never ranks it |
| `everyone` | Uses all cases |
| `rule` | You choose up to three conditions: a question, and the answers that lead here. Joined by "all" or "any" |
| `routed_code` | The file marks routed cases with a code. Cases with that code are outside; all others are inside |

**R drafts every question as `not_known`, never as `everyone`.** Otherwise one hurried approval would turn routed blanks into silence. You may tick several questions and give them one answer. Each needs its source, such as a page of the questionnaire, or your typed reason. The report prints it beside the rate. A loaded codebook keeps its answers, but you approve it again.

R tests each answer:

| Check | Action |
|---|---|
| **U1** `everyone`, but some category of another column has 95% or more missing while another has 50% or less. Only columns with 2 to 12 different values count, and only categories with at least 30 cases | STOP: "This looks like routing. {column} may decide who is asked". You add a rule, or go on with a typed reason |
| **U2** Answers from people outside the universe | WARN with the share. Either the rule or the routing is wrong |
| **U3** The rule and the file's own routed code disagree | STOP until one is corrected |
| **U4** The deciding question itself has no answer | Those cases are in neither count. R prints the lowest and highest possible rate |
| **U5** `everyone`, and more than 20% have no value | WARN: "Was everyone asked this?" |

**U1 cannot replace the questionnaire.** With its two limits it stopped 1 of 26 columns in the carers file and none of 28 in the personality file. Without them it stopped 5 in each [run B]. It works only when the deciding column is in the file and finely cut. It found the age rule in the growth study once I had cut age into bands. It missed the student survey, where no deciding column exists. It also missed the health survey: cholesterol is missing for 15% of those under 20 and about 6% of others, because one wide age band mixes both kinds of case [run 05; the reason is my reading].

**U4.** The file shows whether each person of unknown eligibility answered. Say {N} are known to be eligible and {m} of them gave no answer. Of the unknown, {a} answered and {b} did not. The lowest rate is m/(N + a) and the highest is (m + b)/(N + b). With 25 of 500 silent and 40 unknown [run 08, invented counts]:

| Of the 40 | Lowest | Highest |
|---|---|---|
| All answered | 4.6% | 5.0% |
| 30 did not | 4.9% | 10.4% |
| None answered | 5.0% | 12.0% |

A weighted rate uses sums of weights in the same way.

### The question-flags file

- **Match by hand.** R proposes a column where the id and the name are the same. You approve each pair. An unmatched question is listed as "not matched".
- **Was this wording fielded?** Yes, no or not known. If the question was revised after review, the flag is about words nobody saw. Then there is no reading. "Not known" gives a reading with a caveat.
- **"Not reviewed" is not "no flag".** Such questions cannot serve as comparisons.
- Flags on the whole questionnaire apply to the questions they name.

### The design declaration

EvaluatR reads the file EstimatoR writes, and runs the same checks (19 section 5) from shared department code. It does not hold the 27-question interview or Match, because two copies of that would drift apart.

| The declaration | EvaluatR |
|---|---|
| Does not fit the data file (15 rule 8) | Refuses it |
| Has an open STOP, or a `failed` match | Refuses it. You may then choose "none" yourself. The profile keeps `failed` |
| Gives another `source_class` or `public_source` than you stated | Stops. The stricter class holds until you correct one. The profile records it |
| `design_assumed` is `yes` | Rates run. Each carries "precision probably overstated" |
| Any other match status: `matched`, `matched_estimates_only`, `not_reproduced`, `no_published_figure`, `not_attempted` | Rates run. The page, report and profile give the status and 19 section 6's sentence for it, such as "Design declared, not matched". Published figures and EstimatoR's own values are left out |

**Test for this section.** Plant each fault: a universe left out, a universe reversed, a routed code marked as blank, a deciding question with gaps (all three rows above), a one-case category that must not trigger U1, a revised question, an unreviewed question, a declaration with another source class. Read a fresh draft codebook: no question may say `everyone`. Fail if any rate or reading appears that the tables forbid.

## 4 · Comparing a flag with the data

### Before anything is computed: the plan

One row per flag, approved by you before R computes any indicator.

| Column | Filled by |
|---|---|
| Question and its variable | You approve |
| Flag | The flags file |
| **One main sign** | R, from page 18's table. If a flag has two in this version, the first listed |
| Part, for no-answer | R: refused for "answer likely to be edited"; don't know plus left blank for all others. "Any reason" where the file has one code for all, except for the refused part, which then cannot be judged |
| Direction | Always "higher" |
| Comparison questions | R, by the rule below |
| Group, if the flag needs one | You |

If two flags on one question lead to the same sign, they make one comparison. You may remove a comparison question with a reason. You may not add one that breaks the rule. If the plan, codebook, design or flags change after results exist, all readings become "cannot be judged" (section 8).

**"Made in advance" is never printed in the first version.** Page 18 asks that the plan exist before the data were opened. EvaluatR opens the file first, to draft the codebook. The profile says "The plan was fixed before EvaluatR computed anything", which is all R knows. After a change it says instead: "Something was changed after results were seen. No reading is given."

### Which questions are fair comparisons

Only no-answer rates are compared. A comparison question must be in the same file and have **all** of these:

- reviewed by QuestionR and not flagged for a fault that leads to the same sign;
- the same answer format;
- "don't know" offered, or not offered, in the same way;
- the same universe, and the same parts recorded;
- no imputed values;
- at least 30 cases in the denominator.

R prints how many comparison questions carry other flags. For the three group labels, every comparison question is ranked on the same thing: the difference between the same group and everyone else.

**There is no outside norm.** The tool never says that a rate is high "for surveys". I know of no norm that fits every topic, mode and population.

### The reading

**First, the rank.** R takes the part named in the plan. It counts how many comparison questions have a rate at least as high as the flagged one, adds one, and divides by the number of comparison questions plus one. The result must be 5% or less. With 19 comparison questions the flagged one must be higher than all of them. With fewer than 19, 5% cannot be reached.

**Second, the rank must hold for other people.** In the personality file the top question had 36 no-answers and the next two had 29 and 28, out of 2,800. When I redrew the respondents, it kept its place in 62% of redraws. With 1,000 people it was 34% [run 08]. So R redraws the sample 500 times, by whole clusters within strata where a design is given. The rank must meet the rule in at least 80% of redraws. The 80% is my choice.

R applies these rows in order and stops at the first that fits.

| | Reading | When | R prints |
|---|---|---|---|
| 1 | `nothing_to_compute` | Page 18 says so | "No survey file can show this. It needs an experiment or interviews." |
| 2 | `not_available` | Page 18 lists only later checks | "Not available in this version. This is not 'no problem found'." |
| 3 | `cannot_be_judged` | Any one of the reasons below | "Not enough to compare", with the reason |
| 4 | `stands_out` | The rank is 5% or less, and holds | "Among {m} comparable questions, {k} had a rate this high. The flag would lead you to look here. A harder topic or a later position would look the same." |
| 5 | `does_not_stand_out` | The rank is more than 5% | "{k} of {m} comparable questions had a rate this high. This does not clear the question." |

Reasons for `cannot_be_judged`:

- the sign is a same-answer rate, round numbers or a contradiction ("no fair comparison exists");
- fewer than 19 comparisons;
- the flagged rate is held back, hidden or missing, for any reason;
- fewer than 10 no-answers of the kind compared, on the flagged question or, for a group flag, in either group;
- imputed values;
- the fielded wording was revised;
- the plan, codebook, design or flags were changed after results;
- the rank is 5% or less but does not hold ("the rank is not stable in this sample").

Beside each reading R prints the flagged rate, the median and highest comparison rates, and "The rank held in {x} of 500 redraws". In the personality file it is 1.29% against 0.75% and 1.04%.

**Banned in readings:** agree, confirm, support, validate, prove, evidence for, significant, bias, valid, reliable, good, bad. Also banned is any comparison of the number that stood out with chance. R writes every sentence, so the test searches three named sets of templates: the reading, the warning above the table, and the flag row. The flag's own label is left out of the search, because two of page 18's labels hold the word "agree".

**No p-value and no test between two questions is shown**, for the reason in section 1. The 5% is a chance only if flags were handed out at random. They were not. So it is a sorting rule, not a significance test, and the Methodology page says that.

For a group flag, a gap is ranked, not a rate. Both sentences then say "had a gap this large between {group} and everyone else", and the median and highest are gaps too. The gap comes from one joint estimate (16 rule 6). In the health survey the joint standard error for men against women was 0.74 points; treating them as separate gave 1.01 [run 05].

### Many questions, many flags

Four controls:

1. One main sign per flag. With three signs, 8.8% of random flags stood out, against 3.0% with one [run 04, simulated].
2. The two-part rule above.
3. **A warning above the table, before any reading:** "With {F} flags and {m} comparison questions, the chance that at least one ranks this high for no reason is up to {x}%, even if flags were random. Flags are not random. They follow hard topics, so more will stand out without any wording fault."
4. Every comparison is listed in questionnaire order, including those that found nothing.

**No line compares the number that stood out with luck.** It would invite the reader to conclude that the flags beat chance.

**The chance in the warning.** With 19 to 38 comparison questions it is F/(F + m) [run 08]. For 8 flags that is 29.6% at 19 and 20.0% at 32. From 39 on, a question may stand out with one other above it, so the chance rises again: 28.2% at 45. **No number of questions brings it to 5% over 8 flags** under a 1-in-20 rule. A stricter rule, "higher than all others", would need 152. Where flags have different comparison questions, R adds the chances and says "at most".

**The data in the next two tables are simulated.** 1,000 respondents, 8 flags, a typical no-answer rate of 3%, 19 comparison questions unless stated. "Spread" is how much questions truly differ, as a standard deviation on the log-odds scale. Each cell gives the share of flags, then the share of files with at least one, over 300 to 1,000 simulated files [run 08].

| No flag is right | Respondent-level test | The same, Bonferroni | Rank alone | Rank that holds |
|---|---|---|---|---|
| Spread 0 (never true in practice) | 1.7%, 13% | 0.1%, 0.5% | 4.5%, 28% | 0%, 0% |
| Spread 0.35 | 17.8%, 78% | 10.7%, 59% | 4.9%, 29% | 1.9%, 13% |
| Spread 0.70 | 26.2%, 90% | 21.5%, 83% | 5.0%, 30% | 3.1%, 20.5% |
| Spread 1.00 | 27.6%, 89% | 24.2%, 85% | 5.1%, 28% | 4.2%, 24% |
| Spread 0.70, 32 comparisons | 26.4%, 90% | 21.2%, 84% | 3.2%, 21% | 2.2%, 15% |
| Spread 0.70, 5,000 respondents | 32.5%, 95% | 29.8%, 95% | 4.8%, 28% | 4.1%, 26% |
| Spread 0.70, **flags follow hard topics** (correlation 0.5) | 56.3%, 99% | 48.7%, 99% | 18.5%, 70% | 13.5%, 61% |

**The last row is probably the closest to real life** [mine]. No wording fault exists in it, yet 61% of files have a flag that stands out.

The spread in real files is uncertain. The mixed questions gave about 0.5. The personality items gave about 0.7, or 0.2 without the one item that has no missing answers [run 05, M].

**What the rule costs.** Spread 0.70. The table gives the share of flags that stand out, by rank alone and by a rank that holds [run 08].

| Odds of no answer truly multiplied by | 19 comparisons | 32 comparisons |
|---|---|---|
| 2 | 21.0%, 16.5% | 15.6%, 12.0% |
| 3 | 40%, 34% | 33%, 27% |
| 5 | 65%, 59% | 57%, 50% |

These rates are the same whether wording or topic caused the rise. **The data cannot separate the two.** The split ballot in page 18 can.

I rejected a formula that assumes a bell-shaped spread. It gave a false alarm in 3.5% of files when that was true, and 22.5% when it was not [run 04].

### Why silence is not good news

- The rule misses most true effects unless they are large, as the table shows.
- People often answer a question they have misread (18).
- For 29 of the 46 labels this version computes nothing without extra data. For 6 more it gives a figure and no reading.

So `does_not_stand_out` always carries its second sentence, and no screen counts "questions with no problem".

### The strongest case against all this

Someone may say: if the reading can neither confirm nor clear, drop it and show only the rates. I keep the reading because users will compare flagged and unflagged rates by eye anyway, and the eye makes the respondent-level mistake. If analysts in the misuse test still say "confirmed", remove the reading and keep the rates.

**Tests.**

- **A hand-built table with known readings:** 18 and 19 comparisons; a tie, which counts against standing out; 9 and 10 no-answers; a flagged question that must not serve as a comparison; one case for each reason; one input that fits two rows.
- **Stability.** The top question of the personality file gives `cannot_be_judged`. With every person copied ten times it gives `stands_out`.
- **Flags that follow hard topics**, as in the table. Search page, report and profile for any statement that the flags did better than chance.
- **Random flags on `psych::bfi`**, five at a time, fixed seed, rank alone. This is a coding check only. Fail above 7%. A correct rule gave 4.2% to 5.6% over 50 seeds, and two broken ones at least 8.2%. A third broken rule passed, which is why the hand-built table comes first [run B].

## 5 · Groups, small cells, weights

**Groups.** The first version splits a rate only where a flag's row on page 18 needs it, by one variable you name in the plan. A free choice of groups would bring back the many-comparisons problem.

### Small cells

A quality table can disclose. "Two of eleven refused the drug question" says something about eleven people.

**With no threshold, nothing is hidden**, as in 16 rule 9 and 19 section 10. Only public-use files are accepted then. The report and the profile say: "No disclosure protection was applied to the tables. Small case counts are printed." The code below is still built and tested now, with a test threshold of 10.

**With a threshold**, a count from 1 to one below it is small. A rate gives back its count: in a file of 2,800, a printed 0.32% is 9 people [run 03]. So the rule covers every figure from which a count follows.

| The linked set for one question's no-answer rate |
|---|
| Rows in the file, asked, outside the universe (rows minus asked), eligibility unknown, and its answered and blank parts |
| Each part, each sum of parts, and the number who answered |
| People who stopped early; the rates with and without them |
| The group, everyone else, the whole, and the difference |
| The lowest and highest rate; every number in the U1 to U5 messages |

**If any count in the set is small, R prints one figure only:** the total no-answer rate, as a whole percent, with no case count, and "Details are hidden". If the small count is the total itself or the number who answered, nothing is printed. A hidden question gets no reading. If it is a comparison question, R uses its rate for the rank, but prints no {k}, median or highest rate that would bound it.

**The other three calculations have linked sets too.**

| Calculation | Its linked set |
|---|---|
| Same answer | In the universe of every item; answered every item; same answer to all; not the same answer; cases left out |
| Round numbers | Whole-number answers counted; multiples of the step; other whole numbers; cases left out, by reason |
| Contradiction, opposites | Agreed with both; disagreed with both; on opposite sides; at a midpoint; other cases left out |
| Contradiction, parts and total | Rule broken; rule kept; cases left out |
| Contradiction, routing | Outside the universe; answered there; blank there; paper cases |

If any count here is small, or none, R prints **nothing** for that figure, only "Details are hidden". Only cases left out, midpoints included, may be none (16 rule 4). If a question's no-answer details are hidden, nothing is printed for any calculation that uses the question: its cases left out would give the count back.

A no-answer count of zero is always shown (16 rule 4). The lowest and highest values, and the most common single answer, are never shown, threshold or not.

**Limits.** The tool sees one file at a time. Someone who changes one universe condition, group or threshold, or starts a new session, can subtract two profiles and find a hidden count. The report says so. For an internal file, clearance must consider all downloads together.

### Weights

| Indicator | Shown | Why |
|---|---|---|
| No answer | Weighted, with the unweighted rate beside it | It describes what the population would do with this question. Oversampled groups would distort it: 44.0% against 37.6% above |
| Same answer; round numbers; contradiction in opposites and totals | The same | The same |
| Contradiction, routing | **Unweighted only** | It counts faults in the file or the form, not a property of people |
| The rank | Same basis as the rate shown | One table must not mix two |

With calibrated weights the interval carries 16 rule 15's sentence. EvaluatR never gives a total or a population count.

**Test.** With a threshold of 10, plant a count of 9 and one of 10 for each count in all four calculations' linked sets, one at a time. Add a rule broken by 3 people, a set where all but 4 gave the same answer, and a hidden question that also sits in a set. Try to rebuild each by subtraction and from printed rates, using the page, the profile, the report and the record together. Then run with no threshold, and look for the sentence.

## 6 · The quality profile

One JSON file under the eight rules of 15. No row, no respondent, no question wording. A profile with 800 full entries was 518 KB, under the 1 MB cap [run B, invented entries].

| Part | Fields |
|---|---|
| **File** | `data_fingerprint` (column names, row count, file hash); `design_fingerprint` or `none`; `design_match_status`; `design_assumed`; `flags_fingerprint` or `none`; `codebook_hash`; `source_class`, `public_source`, and any mismatch; `basis` (`weighted_design`, `unweighted_no_design`); `threshold` or `none`; `rule_set` and version; `made_at`; tool version |
| **Plan** | `approved_at`; `computed_at`; `changed_after_results`; `what_changed` (codebook, design, flags, plan); `plan_sentence`; `flags_compared`; `chance_if_random`; `warning_sentence` (section 4's warning, in full); `caution_texts` (section 2) |
| **Entry** (one per question, set or rule, and part) | `entry_id`; `question_id`; `variable`; `indicator` with version; `part`; `group`, if any; `status`; `reasons` from a closed list; `value`, `se`, `low`, `high`, `df`; `cases_asked`; `cases_left_out`; `eligibility_unknown` (answered, blank), with the lowest and highest rate; `stopped_early`; `universe_state`; `coding_hash` (this variable's universe and missing codes; section 11); `cautions` (which texts apply); `sentence` (R's own words) |
| **Flag result** (one per flag) | `question_id`; `flag`; `main_sign`; `support` (page 18's value); `comparison_count`; `comparisons_with_other_flags`; `at_least_as_high`; `comparison_median`, `comparison_highest`; `redraws_held`; `reading`; `reason`; `wording_fielded`; `cautions`; `sentence` |

`status` is one of 15's four, `computed`, `computed_with_caveat`, `refused`, `held_back`, or a new fifth, `not_available`. Every planned entry appears, whatever happened to it.

**Held back:** hidden values are absent and the reason is present. The file never holds a score, a total, an order of merit, or the number of flags that stood out. There is no field for one. A reader can still count the readings by hand.

**Fingerprint.** 15 rule 8 applies as written: different columns or row count is refused, a different hash gives a warning you may override. That is weak here. I changed one item's missing answers and nothing else. The names and the row count stayed the same, and only the hash differed [run 05]. An imputed file is exactly this case, and its old no-answer rates would be wrong. **So for the quality profile, a different hash should also be refused.**

| EstimatoR may | EstimatoR may not |
|---|---|
| Print entries for the variables in the report, with R's sentence and its cautions word for word | Change an estimate, a weight or a standard error |
| Print "computed with a caveat", "held back" and "refused" as they stand | Hold back or drop an estimate because of an entry |
| Print a flag's reading, with both sentences, its cautions and `warning_sentence` | Print a reading without its caution, or count the questions that stood out |
| Say "No quality profile was loaded" | Say or imply that quality was checked and is good |
| Print an entry whose `coding_hash` matches its own codebook | Print an entry made with another universe or other missing codes. It says "Not printed: who was asked is defined differently here" |

The two tools may show different missing shares for one variable. EstimatoR prints an unweighted share within the reported group (16 rule 4). The profile's rate is weighted and covers the whole universe. The report must label both.

**Test.** Build a profile from data with planted values. Search it for each. Load it in EstimatoR beside a changed file, and beside a codebook with one universe changed. Fail if either entry is printed, or if a forbidden phrase appears.

## 7 · What goes to the model

**The first release has no model.** R writes every sentence from a fixed list. The switch-off is the one in 19 section 8, so no shared file changes.

Later, everything passes through the shared gate, `gate_for_model()`. EvaluatR needs two more kinds of piece:

| Piece | Holds | Never holds |
|---|---|---|
| `indicator_row` | Question id, approved label, indicator, rounded rate, interval, cases, status, reasons | Any row of a question with a count from 1 to 9 behind it, or under the threshold if higher; or that a hidden count is near it |
| `flag_row` | Fault, rule, wording, reading, comparison count | The names of questions that "did worst" |

**A rate and its number of cases give back the count.** With 1,000 cases and one decimal, every count from 1 to 9 could be rebuilt [run 09]. Leaving out the cases does not help, because 19 may send the number of rows. So R sends no row for a question if any part, their sum, or the rest is that small. Larger counts need a change to 19 (section 11).

Question wording may go, as it is not microdata. **An open-text answer is microdata and never leaves R**, not even one, not even shortened. R counts only whether it is blank.

**What a model would add:** plainer explanations, and suggestions for what to test next. **The risk:** it would join the flag and the figure into a cause. "The high don't-know rate confirms that the term is unfamiliar" is the natural sentence to write, and it is the central risk in one line. So a later model may explain one indicator at a time and may not mention a flag and a figure in the same sentence. R cannot check tone, so the OVERREACH test in 17 is required first.

**Test.** Send messages with the model off. Fail on any request. Later: plant marker values, including an open answer, and search every captured request.

## 8 · Pages, stages and sessions

Three pages, as the template requires: **Start here**, **Evaluate**, **Methodology**.

**Text for Start here** (the limit is 70 words): "Takes a public-use survey file and its codebook. Shows, for each question, how many people gave no answer, gave the same answer throughout, rounded, or contradicted themselves. Can place QuestionR's flags beside these figures. It cannot tell you whether a question is good, and it does not measure error. The tool cannot tell whether your file is public-use. Do not upload anything else: uploading already puts it on the server."

**Steps:** (1) State where your file came from, then choose it. (2) Say who was asked each question, and approve the plan. (3) Read the figures with their cautions, and download the profile.

| Stage | You approve | R then does |
|---|---|---|
| `data` | Source, response file, working columns; flags file, declaration and saved codebook, if you have them | Checks each small file (15 rule 3) and its fit. Deletes the upload from disk. Keeps the whole table in memory |
| `codebook` | Types, missing codes, universes, sets, rules | Runs U1 to U5 |
| `design` | The declaration, or "none" | Runs 19's checks. Only then drops every column that is neither a working column nor part of the design |
| `plan` | Flag matches, fielded wording, main sign, comparisons; or the one line "No flags, rates only" | Freezes the plan, shows an estimate of the time, then computes |
| `profile` | The figures as shown, and any group names | Scans the files, then offers them |

Each stage carries a stamp, as in 19 section 2, so changing a universe ends every later approval.

**Changes after results.** When R first computes, it keeps a hash of everything that feeds a figure: every codebook entry, the design declaration or "none", the flags file, the flag matches and the plan. If any of these later differs, the plan is marked as changed. Only a variable's printed label is exempt. Loading flags after a "rates only" run counts too. Rates are computed again, but no reading is given.

Otherwise a person could adjust missing codes, formats or comparisons until a question stood out. In the personality file, dropping the five highest comparison questions let 6 items pass the rank rule, not 1; one also held in redraws [run 09]. The cost: an honest correction also ends the readings. Only putting back the first version lifts the mark.

The hash is tied to the file's own hash and held outside the shared fields. The shared Start over button clears fields and approvals, not a tool's own tables [read: `template/R/fields.R`]. So the mark survives it, and also a second upload of the same file. A new session escapes this. The Methodology page says so.

| Input | Held as | Who may set it |
|---|---|---|
| `source_class`, `model_approval`, design choice | Choice fields | You. Closed to the chat |
| File | A hash in a field | R |
| Codebook, universes, sets, rules, flag matches, plan | R tables outside the field engine, each with a stamp field | You. Closed to the chat |
| Flags file, design declaration, saved codebook | Checked by 15 rule 3, then R tables | You load them |
| Text boxes | The tool's own control, which refuses table-like text | You |

**Sessions** follow 19 section 11: one session per process, nothing kept, no resuming. The upload is deleted on refusal, on approval of `data`, and at session end.

**The codebook can be saved unfinished and loaded again.** Every variable it names must exist in the file, U1 to U5 run again, and you approve again. It also keeps which question each variable holds. The plan is not saved: it is short, and a plan from another session could have been written after seeing results.

**Computing time.** With simulated data, 200 questions and 800 rates took a few minutes at 200,000 rows (2.4 to 5.2 in four runs on this machine) [run B] and about 6 at 500,000 [run B3], without the redraws. R computes only planned entries, shows progress, and adds up answers by cluster before redrawing. Until it is timed on the work server, I advise a limit of 200,000 rows.

### Downloads and the scan

The profile, the codebook, and a one-file HTML report with a run record. EvaluatR has its own report writer, under its own name, because the shared one prints refused values word for word (19 section 10). The report carries 16 rule 9's status line.

The scan covers all four before any is offered:

- the small counts of section 5, when a threshold is set;
- lowest and highest values, a single person's value, open-text answers, pasted rows;
- answer values in universe conditions, rules, value labels and group names. For a CSV these are people's answers, so each must be held by at least 10 cases or typed by you (19 section 3).

If it fails, no file is offered, and the page names the check. **Error messages and logs hold counts and error types only.** A file reader's own warning can quote a cell, so R replaces it with a fixed message.

**Test.** The template's contract test. List the temporary folder after each event. Make each change of rule 6 after results, press Start over, load the same file again, and check the readings. Declare a weight column that is not a working column: it must reach `design`. Plant a CSV answer held by one person in a universe rule, and a cell that makes the reader warn.

## 9 · Refusals

R writes every message.

| Case | What you are told | What you can do |
|---|---|---|
| Source not stated, internal with no threshold, or restricted | As 19 section 12 | As there |
| Universe not known | "I cannot tell silence from routing" | Look in the questionnaire. The any-reason share is shown |
| Pattern looks like routing | "{column} may decide who is asked" | Add a rule, or confirm with a reason |
| Worded answers in a CSV | "These columns are text. Are they categories?" | Mark several at once |
| Open-text question | "Only blank or not blank is counted" | Read the answers outside this tool |
| One code for every kind of missing | "Refused and don't know cannot be separated" | Go on with the caveat |
| Tick-all question | "An unticked box and a skipped question look the same" | Use it in EstimatoR instead |
| Set with no opposite item | "Shown, but no flag can point to it" | Nothing. It is a fact about the questionnaire |
| Producer rounded the values | "The rounding may be the producer's" | Nothing |
| Rule outside the three forms | "Not in this version" | Check it in your own R |
| Routing check without a rule | "The file's own code cannot be used to check itself" | Take the rule from the questionnaire |
| Codebook, design, flags or plan changed after results | "Something was changed after results were seen. No reading is given" | Read the rates, or put back the first version |
| Paper routing flag, paper cases not known | "I cannot tell which cases are paper" | Name the column that says so |
| Question revised after review | "The flag is about wording nobody saw" | Review the fielded wording in QuestionR |
| Fewer than 19 comparisons, or an unstable rank | "Not enough to compare" | Read the rate. Do not read a ranking into it |
| Flag with a later check | "Not available in this version" | Wait, or compute it yourself |
| Flag no data can show | "It needs an experiment or interviews" | Page 18 describes the split ballot |
| "Is this question good?" "What is the quality score?" | "No survey file can answer that" | Use the profile, question by question |
| "How many flags were right?" | "One survey cannot show that" | Page 18, the main design |
| "Which respondents should I delete?" | "This tool never lists or removes people" | Decide a rule before looking, and report both results |
| Bias, validity or reliability | "This file holds no true value and no second asking" | A record check or a reinterview |
| Mode or interviewer effects | "Not in this version" | Page 09 lists what each needs |
| Declaration with a STOP or failed match | "This declaration cannot be used" | Correct it in EstimatoR, or choose "none" |
| Small count, with a threshold | "Details are hidden" | Join groups |
| Disclosure scan fails | Which check | Remove the value or label it names |
| Profile or codebook does not fit the data | Which part differs | Make it again, or load the right file |

## 10 · EvaluatR's own rules

Every test must pass, and must fail when its rule is broken on purpose. None calls a model.

| # | Rule | Test |
|---|---|---|
| 1 | No reading, warning or flag row uses a banned word | Search the three named sets of templates of section 4, with the flag label left out |
| 2 | A reading rests first on the rank among questions | The hand-built table. Copy each respondent ten times: every rank stays the same |
| 3 | No reading with fewer than 19 comparisons | 18 and 19 |
| 4 | A rank that does not hold in 80% of redraws gives no "stands out" | The top personality item, as it is and with ten copies of every person |
| 5 | One main sign per flag; only no-answer signs get a reading | A flag with two signs; one flag for each of the other three calculations |
| 6 | The plan is frozen before R computes | Call each calculation before approval. After results, change one at a time: a missing code, `imputed_means`, `answer_format`, `dont_know_offered`, a universe, the design (swapped, then dropped), the flags file, a comparison question. Then press Start over and upload the same file again. Each time every reading is `cannot_be_judged` and the "fixed before" sentence is gone. A changed label does nothing; putting the first version back lifts the mark |
| 7 | The warning is printed above every table of readings, and nothing compares the number that stood out with chance | Remove the warning: the export is refused. Flags that follow hard topics: search every output |
| 8 | No figure appears without the cautions of section 2, and `does_not_stand_out` never without its second sentence | Page, report, profile, EstimatoR; with no flags file; each reading; one entry printed alone; an exploratory flag |
| 9 | "Not available" and "nothing to compute" are never shown as "no problem" | All 46 labels, against page 18 |
| 10 | No no-answer rate without a universe, and R never drafts `everyone` | `not_known` on every question; read a fresh draft |
| 11 | A routed case is never counted as silent | Known counts; each of the four universe answers |
| 12 | U1 to U5 fire as listed | The growth study, the weight study, the 25 items; a one-case category; a planted reversed rule; section 3's three U4 rows |
| 13 | The parts are never only a sum | A file with three codes, one with a single code, one with "not ascertained" |
| 14 | Imputed values count as no answer only if the codebook says so | Imputed for no answer, imputed after an edit, reason not known |
| 15 | People are set apart as stopping early only by the rule of section 2 | A file where nobody stops early: rates do not change |
| 16 | Each indicator equals its hand-worked value | The definitions table, cell by cell; 0% and 100% |
| 17 | A routing check needs a rule from the questionnaire | `everyone` and `routed_code` are refused |
| 18 | With a design, standard errors come from it; with none, there are none | The student survey: 2.32 points on 41 degrees of freedom. A group with one cluster in every stratum is held back |
| 19 | A design with a STOP or a failed match is refused, never dropped silently. Every other match status prints its sentence | One of each; all six statuses |
| 20 | With a threshold, no small count is shown or can be rebuilt; with none, the report says so | Section 5's test |
| 21 | No respondent-level output exists | Search page, files, record, log and error messages for planted values |
| 22 | No score, total or ranking by size exists | Ask for one by every route; check the file format |
| 23 | A profile from another file is refused, on the hash too | The filled-in item of section 6 |
| 24 | A file that fails the scan is not offered | One planted fault for each check |
| 25 | No request reaches a model in this release | A stand-in that fails if called |
| 26 | The chat cannot set a closed field | As 19 rule 22 |
| 27 | Uploads are deleted after refusal, approval and session end; design columns survive to `design` | List the folder; the weight column of section 8 |
| 28 | Hostile names, labels and flag text do nothing | As 19 rule 26 |
| 29 | No loops, no parallel packages, functions only in `R/`; shared files identical | Search; the contract test |

Rule 2 needs a caution. With ten copies of every person, the ranks did not move, while the respondent-level test went from "confirming" 1 of 25 items to 8 [run 07]. But copies do make a rank look stable: 62% of redraws became 99.8% [run 08]. So rule 4 removes noise from having few people. It adds no knowledge about the question.

## 11 · What other pages must change

| Page | Change |
|---|---|
| **15**, first table | The design declaration is written by EstimatoR only. The data-design file waits. EvaluatR reads no calculation requests yet |
| **15** rule 5 | Say what "small" means with no threshold: nothing is hidden, and the file says so. This settles item 4 left open in the log, entry (8) |
| **15** rule 8 | For the quality profile, a different hash is refused, with no override |
| **15** codebook, per variable | Replace "skip universe" with `universe_state` (`everyone`, `rule`, `routed_code`, `not_known`), `universe_rule` (up to three conditions, `all` or `any`) and `universe_source` (a page of the questionnaire, or a typed reason). Add `question_id`, `answer_format`, `dont_know_offered`, `position`, `rounding_step`, `rounded_by_producer`, `edited`, `imputed_state` (`yes`, `no`, `not_known`) and `imputed_means` (`no_answer`, `other_reason`, `not_known`). Every new field allows `not_known`, or `none` where it does not apply, so no field is ever missing |
| **15** codebook, missing codes | Add `left_blank` to refusal, don't know, legitimate skip and other |
| **15** codebook, per file | `consistency_rules`: id, form, variables, answers. `last_question_shown`: a column, or none. `paper_cases`: `all`, `none`, `not_known`, or a column and its value |
| **15** question flags | Replace the free "hypothesis" list with page 18's label. The sign is then looked up in one shared table, `data/department/crosswalk.json`. Add `answer_format` and `dont_know_offered` |
| **15** quality profile | Section 6's fields; the fifth status |
| **16** rule 1 | For quality indicators only, "review" becomes "shown with its note" |
| **16** rule 4 | Label EstimatoR's missing share and the profile's rate differently |
| **17**, tests | Add the 29 rules; the hand-built table; flags that follow hard topics; the universe faults. "Wrong design" for EvaluatR tests only that a bad declaration is not used |
| **17**, misuse | Give analysts a file with **random** flags. Count how many write "confirmed" or its like, or say the flags beat chance. This is the real test of this page |
| **17**, release | Allow stage 1 with the model off, as for EstimatoR. The explanation test then waits |
| **18**, checks table | INR: comparison with similar questions is **in**. HEAP, STR and CONS: figure only, no comparison. REL, IVAR and TIME (breakoff, speeding) are **out**: the first version falls from 20 labels to 17. CONS for routing needs a universe taken from the questionnaire. DIM (alpha, omega) and BENCH for coverage are also **out**; they answered no flag, so the count of labels does not change |
| **18**, routing on paper | Blanks where an answer was due are shown as the no-answer rate of paper cases, beside the contradiction figure, not added to it |
| **18**, four warnings | Used as fixed texts (section 2). The study results quoted under STR and HEAP stay off the screen until the papers are read, as 18 itself asks. The ACQ warning is reduced to the sentence printed with opposites |
| **18**, "in advance" | The plan is in the profile. The label stays barred |
| **19**, section 3, "The codebook step" | Use the same codebook fields as the rows for 15 above, and the same five missing codes, `left_blank` included. An empty cell is left blank in both tools. EstimatoR still asks "who was asked" for outcomes only. For other variables it writes `universe_state` as `not_known`. For any field it does not ask, it writes `not_known` or `none`. EvaluatR then shows these as open questions |
| **19**, section 3, and `department/R/` | One shared `coding_hash()`. It covers the variable's missing codes, `universe_state` and `universe_rule`, put in a fixed order, and the missing codes of each question the rule names. It leaves out `universe_source`, which is free text, and the imputation marks. The entry's own sentence says how imputed values were counted |
| **19**, sections 10 and 13 | Rules and tests for loading a profile: refuse on any fingerprint difference; accept the five statuses; print R's sentences, the cautions and `warning_sentence` word for word; never count readings; never say quality is good; compare `coding_hash` with its own codebook and leave out entries that differ |
| **19**, section 5 | The declaration checks live in `department/R/`, so both tools use one copy |
| **19**, section 8 | The gate gets the kinds `indicator_row` and `flag_row`. "Missing-case counts" are always blocked there: allow them in an `indicator_row` when every count behind the question is 10 or more, or the threshold if higher |
| **09**, version 0 | A pointer to section 2. Breakoff, speeding, reinterview and interviewer checks leave it |

## 12 · Open decisions

| # | Decision | My advice |
|---|---|---|
| 1 | Ban "confirms", "supports" and "agrees"? | Yes. If you want a stronger word, it needs a split ballot |
| 2 | The 19-question minimum, and a rank that holds in 80% of redraws? | Yes to both. Dropping to 9 would mean a 1-in-10 rule, and about twice the false alarms. The 80% is a judgement. It loses about a fifth of true findings at odds of 2, and helps most in small files |
| 3 | Four calculations only, and readings for no-answer only? | Yes. Add middle answers and "other" next, once the misuse test is passed |
| 4 | No rate without a universe? | Yes. It costs you time per question, and it is the largest cost here |
| 5 | Never write a design declaration? | Yes |
| 6 | Hide small counts only when a threshold is set? | Yes. If you want a floor for public-use files too, EstimatoR must have the same one, or it protects nothing |
| 7 | No model in the first release? | Yes |
| 8 | No list of same-answer respondents, and no "with and without them" estimate? | Yes. Research/13 proposed the second. It is useful, but it leads to deletion. Revisit with a rule for it |
| 9 | Refuse a profile when only the hash differs? | Yes |
| 10 | Show page 18's "exploratory" rows? | Yes, with the text in section 2 beside the flag's name on the page, in the report, in the profile and in EstimatoR. They never judge a rule |
| 11 | Use the same universe as a strict condition for comparison? | Yes. Looser matching compares different people |
| 12 | Which three real questionnaires to try first? | Your choice. One should have heavy routing. Count how many flags reach 19 comparisons before anything is built |

**My recommendation:** decide 1 to 4 first. Then do number 12 on paper. If few flags in your real questionnaires reach 19 comparisons, build only the rates and leave the reading out.

## 13 · What I did not check

| Item | State |
|---|---|
| Real QuestionR flags against real data | None exist here. All flags were random or simulated |
| How strongly QuestionR's flags follow hard topics | Not known. The 0.5 in section 4 is my choice |
| How many questions in a real questionnaire are comparable | Not known. It decides whether the reading is ever used |
| The simulations | Simulated people and questions. Signs were treated as independent. The 3% rate and the spreads are my choices. 200 redraws were used, not 500, and no clusters |
| Redrawing by clusters | `as.svrepdesign(type = "subbootstrap")` ran on the school samples [run 08]. The rank rule was not run with it. For a file with replicate weights, the proposal is random draws from the joint covariance of the rates. On the personality file that gave 66% against 62%. It was not tried on replicate weights |
| The rules for small counts, in all four calculations | Reasoned, not built. A critic rebuilt five hidden counts under draft 1's rules, with invented numbers (`eva_90_critic_disclosure.R`) |
| The public files | Web volunteers and one group of carers. The personality items may have been chosen partly for being nearly complete |
| Why cases are missing in the student and health surveys | My reading. The help pages do not say |
| Weighted against unweighted ranks | Not run. No public file at hand has many questions, real gaps and a design |
| Limits in U1 and U5 (95%, 50%, 20%) | Not tuned, not tested for false alarms on a routed questionnaire |
| People who stopped early | Tried on simulated data only. The run of 5 is my choice |
| Contradictions in totals and routing | Not run on public data |
| Publications | Not opened. Page 18 and research/13 say what was seen |
| The mark for changes after results; the shared `coding_hash()` | Reasoned, not built. A new session, or a file with one cell changed, escapes the mark |
| Time and memory of the redraws; the contract test; any app code | Not measured, or not written |

## Change history

**Draft 3, 22 December 2026.** A checker listed 10 faults in draft 2 ([research/23](research/23_evaluatr_spec_reviews.md), "Final check"). I checked each.

| Section | What changed |
|---|---|
| Short version | The 61% comes first. The lower figures are named as the favourable case |
| 2 | Fixed cautions with every figure. No degrees of freedom is held back. "All" is treated like "none". Paper routing uses paper cases |
| 3, 4, 6 | All six match statuses. Wording for group flags. The warning and cautions are in the profile |
| 4, 8 | Any change to codebook, design, flags or plan after results ends the readings |
| 5 | Linked sets for the other three calculations |
| 7 | No row for the model where a count from 1 to 9 could be rebuilt |
| 8 | Computing time given as a range |
| 11 | New rows for 18 and 19: shared codebook fields, `coding_hash()`, no-answer counts at the gate, checks left out |

**Draft 2, 22 December 2026.** Three critics listed 40 faults in draft 1 ([research/23](research/23_evaluatr_spec_reviews.md)). I checked each.

| Section | What changed |
|---|---|
| Short version, 1 | False-alarm figures are now given at the 19-question minimum. The evidence table adds the results that went the other way |
| 2 | Only the no-answer rate gets a reading. New rules for stopping early, imputed values, other missing codes, opposites, routing checks and round numbers. Hold-back rows have an order, and work without a design |
| 3 | R never drafts `everyone`. A saved codebook can be loaded. U1 has its two limits. U4's range is corrected |
| 4 | The luck line is gone. The rank must hold in redraws. Readings have an order. The tests are exact |
| 5, 6 | Small counts follow 16's threshold, not a floor of 10. One rule for every linked figure. New profile fields |
| 8 | Stage order corrected, so design columns survive. Start over keeps the results mark. The scan is defined |
| 11 | Page 19 added, with TIME and round numbers in 18 |

**Draft 1, 22 December 2026.** First version. It differs from research/13 on two points: EvaluatR writes no design declaration, and shows no estimates with and without flagged respondents.
