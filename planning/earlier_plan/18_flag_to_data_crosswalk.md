# 18 · From a QuestionR flag to a check on the data: draft crosswalk

22 December 2026, revised after audit. This page links each fault QuestionR can flag to what EvaluatR could look for in the answers. It is my own mapping. Published work supports some of the rows and not others, and each row says which. No row has been tested on data, and every row needs your review.

## Read this first

- **A data pattern is a symptom, not a verdict.** High item nonresponse on a question can come from unclear wording, a sensitive topic, a routing mistake or a tired respondent. The crosswalk says where to look. It never says the flag was right.
- **A normal figure does not clear a question.** People often answer a question they have misread, without noticing. A low skip rate says they answered. It does not say they understood.
- **Few flags can be followed in an ordinary file.** Of the 46 fault labels a review can raise, 8 have a check that runs on any respondent file. Another 15 have one only if the file holds a particular companion item or format. EvaluatR's first version can run a check for 9 of those 15, so it reaches 17 labels without extra data, not 23. For 16 there is nothing to compute. The full split is under [Counts](#counts).
- **Why it is still worth doing.** It tells an analyst which flagged questions to look at first and what to look for. It also gives a planned experiment its outcome in advance. It does not, by itself, show that QuestionR's rules work. See [What would make this defensible](#what-would-make-this-defensible).

### Which labels are covered

I read the labels from QuestionR's rule files (`QuestionR/www/reviewer/*.md`, the lines that begin "Label").

| File | Labels | In this crosswalk |
|---|---|---|
| core.md | 10 | 10 |
| attitudinal.md | 7 | 7 |
| behavioral.md | 7 | 7 |
| sensitive.md | 8 | 8 |
| mode.md | 7 | 7 |
| evaluate.md | 7 | 7 |
| generate.md | 2 | 0 |
| **All** | **48** | **46** |

The two left out are "Not usable in the stated mode" and "Scale labels inconsistent or mismatched". They are used only when QuestionR writes and refines new questions. They are never sent when it reviews a questionnaire, so a review cannot raise them and no flag from them can reach EvaluatR. If the second is later added to reviews, which [09](09_questionr_and_evaluatr.md) proposes, it needs a row here.

## Checks the crosswalk uses

"Any file" means a respondent file with a codebook that separates refusal, "don't know" and a correct skip. "First version" means version 0 of EvaluatR as listed in [09](09_questionr_and_evaluatr.md). D3, D4, D6 and D8 are that page's codes for the data you have.

| Code | Check | Needs | In EvaluatR's first version? |
|---|---|---|---|
| INR | Item nonresponse: refusals and "don't know" shown apart, each compared with similar unflagged questions | Any file | **Yes**, the rate itself. The comparison with similar questions is later. Splitting the rate by another question is assumed here; [09](09_questionr_and_evaluatr.md) does not name it, so it must be added there |
| HEAP | Answers piling on round numbers | Open numeric items only. Compare with unflagged open numeric items of similar size | **Yes** |
| STR | Same answer down a set of items | A declared set that contains opposite items. Without opposites the figure is shown but does not count as a symptom | **Yes**, the figure. The opposite-items condition must be added |
| CONS | Answers that contradict another question | The pair named, and a file in which editing has not already removed the contradictions | **Yes**, as a consistency rule the user declares |
| DIM | Whether a declared set of items hangs together as one scale | A declared item set | **Not for flags.** Alpha beside omega is in, but it describes the whole set. The two rows that use DIM need item-level loadings or leftover correlations, which are later |
| TIME | Breakoff at the question; time on it, adjusted for the number of words and the device | Paradata (timings and breakoff records) | **In part.** Breakoff and speeding are in. Adjusted time per question is later |
| REL | Agreement between two askings | An independent reinterview (D3) | **Yes** |
| IVAR | How much answers vary between interviewers | Interviewer ids. Random assignment of interviewers (D4) for a clean figure | **Yes**, labelled as mixed with area unless D4 |
| MID | Share choosing the middle or "neither" option | An item that offers a midpoint | Later |
| ACQ | Inconsistent answers to opposite items | Several balanced pairs, with the opposites worded positively | Later |
| END | Difference in an option's share by the position it was shown in | Option order rotated or randomised, and recorded | Later |
| OTH | Share choosing "other" or writing in | An item that offers "other" | Later |
| BENCH | Comparison of a survey answer with an outside figure | An outside figure for the same concept, period and population (D8) | Later. The first version uses outside figures for coverage only |
| MODE | The same question's distribution across modes | Cases assigned to modes at random (D6) | Later. Without random assignment the tool may show the distribution by mode, marked "not interpretable as a mode effect" |
| DEV | INR, STR or TIME split by device | Device recorded. Random assignment to device for a clean comparison | Later |

So the first version can compute something for flags that lead to INR, HEAP, STR, CONS, REL or IVAR. The part of TIME that is in only adds to rows that already have INR. DIM for flags, MID, ACQ, END, OTH, BENCH for survey answers, MODE and DEV are not in it. They need your approval before anyone builds them. Until then EvaluatR must answer "not available in this version" for them, not "no problem found".

**Four warnings that go on screen with the figures.**

| Check | Warning |
|---|---|
| All | A normal rate does not clear the question |
| STR | Giving the same answer all the way down can be genuine. In one study it was common where identical answers were plausible (15% to 40%) and rare where they were not (under 2%) [Schonlau and Toepoel] |
| ACQ | Agreeing with an item and its opposite has several causes: a habit of agreeing (acquiescence), carelessness, and being steered by the first item asked [Weijters and others]. ACQ is not a clean measure of acquiescence |
| HEAP | Round numbers are consistent with estimating rather than counting. They are not proof of poor recall. Some real quantities are round, and one set of studies found heaping on most question types [Holbrook and others, 2014]. Never call it bias |

## The crosswalk

**Needs** puts each row in one group, by the least demanding check that it keeps. A row in "Any file" may also have a stronger check that needs more.

**Support** has three values.

- **Supported**: published work links this kind of fault to this kind of symptom. The work is in the [source list](#sources), with what was actually seen. It is not evidence about QuestionR's own rule.
- **Adviser's inference**: reasoned from the rule's text or from measurement theory. No study is claimed.
- **Exploratory**: the symptom is plausible, but the evidence found is thin, indirect, or points the other way.

### General wording

| Flag | What to look for | Check | Needs | Support |
|---|---|---|---|---|
| Measures something other than the construct | An item that relates weakly to others meant to measure the same thing. This is a prompt to look, not evidence of wrong content. Low reliability, reverse wording or a distinct facet do the same | DIM | **Named condition.** A declared set of items for the construct. For a single item, nothing | **Exploratory.** Measurement theory only |
| Unfamiliar or technical words | More "don't know", skips and middle answers; breakoff | INR; also MID, TIME | **Any file.** Midpoint for MID, paradata for TIME | **Supported.** Lenzner |
| Words with more than one meaning | Answers that change between two askings. People who misread it the same way twice will look reliable | REL | **Extra data.** An independent reinterview | **Exploratory.** Lenzner found less consistency over time for hard-to-understand questions, not for double meanings as such |
| Long or stacked sentence | More "don't know" and skips; breakoff; longer time after adjusting for the number of words | INR; also TIME | **Any file.** Paradata for TIME | **Supported.** Lenzner. Longer time alone shows little: more words take longer to read [Yan and Tourangeau] |
| Negation in the question | Answers that contradict a positively worded partner; answers that change between two askings | CONS; also REL | **Named condition.** A positively worded partner item. Reinterview for REL | **Exploratory.** Weijters and Baumgartner review problems with negated and reversed items, not this check |
| Unclear what, whose, where or when | Answers that change between two askings. Same warning as for double meanings | REL | **Extra data.** An independent reinterview | **Exploratory.** As for double meanings |
| Asks two things at once | A different distribution when the parts are asked separately | none | **Experiment or interviews.** Split ballot | **Supported.** Menold: versions differed in means; time did not rise. No support found for more skips or middle answers |
| Does not apply to every respondent | Skips, "don't know" or "other" concentrated in the group it does not fit | INR within that group; also OTH | **Named condition.** Another question that identifies the group | **Adviser's inference** |
| Pushes toward one answer | A different distribution under neutral wording. A skew alone proves nothing | none | **Experiment or interviews.** Split ballot | **Adviser's inference** |
| No single true option for some | Skips; more "other" and write-ins. Options that overlap leave no trace | INR; also OTH | **Any file.** An "other" option for OTH | **Supported** for skips: in Maitland, response-option problems found with a standard appraisal form were among the predictors of nonresponse. Inference for OTH |

### Attitude items

| Flag | What to look for | Check | Needs | Support |
|---|---|---|---|---|
| Attitude object not named or bounded | More "don't know" and middle answers. Weak | INR; also MID | **Any file.** Midpoint for MID | **Exploratory** |
| General item after specific ones | The general item's answers change with its position | none | **Experiment or interviews.** Order experiment | **Supported.** Schwarz, Strack and Mai |
| Agree-disagree instead of construct's terms | Inconsistent answers to opposite items; acquiescence is one cause | ACQ | **Named condition.** Several balanced pairs | **Supported**, in part. Saris and others found lower quality for agree-disagree items, but by experiment, not by this check |
| Stem states only one side | A different distribution when both sides are stated | none | **Experiment or interviews.** Split ballot | **Exploratory.** Shaeffer and others compared full with brief statements of the second side, which is a milder contrast. Later papers report no clear difference |
| No route for no opinion | Many middle answers. True neutral views look the same | MID | **Named condition.** The item offers a midpoint | **Supported.** Sturgis, Roberts and Smith |
| Items keyed in one direction | Nothing. This is a fact about the questionnaire. It limits what STR and ACQ can show for the set, and EvaluatR should say so beside them | none | **Not a data matter** | **Adviser's inference** |
| Items overlap or repeat a domain | A pair more alike than the rest of the set explains, once the shared scale is allowed for. Items on one grid also look alike | DIM | **Named condition.** A declared set of items | **Exploratory.** Measurement theory only |

### Behaviour items

| Flag | What to look for | Check | Needs | Support |
|---|---|---|---|---|
| Asks for what respondents cannot retrieve | More "don't know" and skips; round numbers, consistent with estimating | INR; also HEAP | **Any file.** Open numeric item for HEAP | **Supported** for nonresponse: Forsyth and others, Maitland. Exploratory for HEAP |
| Reference period unclear or too long | If too long: round numbers. If too long or unclear: a figure that differs from an outside one, in either direction. Forgetting lowers reports; pulling older events into the period raises them. State the expected direction per item before looking | HEAP; also BENCH | **Named condition.** Open numeric item. Outside figure for BENCH | **Supported**, in part, for too long a period: expenditure research. Exploratory for HEAP. Nothing found for unclear boundaries |
| Sub-categories overlap or are unclear | Parts that sum to more than a separately asked total. Splitting a question can raise the sum even when the parts are clean | CONS | **Named condition.** A total was also asked | **Exploratory.** Belli and others show that splitting alone can cause over-reporting |
| Count or rate mismatched to recall | A different figure under the other wording | none | **Experiment or interviews.** Split ballot | **Adviser's inference** |
| Respondent must add up | Round numbers. The parts were not asked, so they cannot be compared with the total | HEAP | **Named condition.** Open numeric item | **Exploratory** |
| Amount asked with vague categories | Nothing in one file. People attach different numbers to "often", which does not predict any one pattern | none | **Experiment or interviews.** Split ballot against a numeric version, ideally with a true value for some | **Exploratory.** Al Baghal found vague categories predicted related outcomes better than numbers did in one student survey, so the rule itself is contested |
| No truthful answer for non-doers | Skips or "don't know" concentrated among people another question shows did not do it. "Few zeros" only repeats the flag when zero was not offered | INR within that group | **Named condition.** Another question that identifies non-doers | **Adviser's inference** |

### Sensitive items

| Flag | What to look for | Check | Needs | Support |
|---|---|---|---|---|
| Sensitivity and misreporting direction unstated | Nothing. It is a gap in the design notes | none | **Not a data matter** | **Adviser's inference** |
| Answer likely to be edited | More refusals, shown apart from "don't know"; a figure that differs from an outside one; differences by mode. The direction of any bias needs the outside figure | INR; also BENCH, MODE | **Any file.** Outside figure for BENCH, random assignment for MODE | **Supported.** Forsyth and others for nonresponse; Kreuter, Presser and Tourangeau for mode |
| Privacy in the mode not addressed | More reporting of the sensitive answer in self-completion than with an interviewer | MODE | **Extra data.** Mode recorded, and assigned at random | **Supported.** Kreuter, Presser and Tourangeau |
| Forgiving introduction pushes or invents | A different distribution without the introduction | none | **Experiment or interviews.** Split ballot | **Exploratory.** Näher and Krumpal ran such an experiment; I did not see its results. Other work on forgiving wording is described as mixed |
| None or never not easy | A prevalence above an outside figure. Whether zero was offered is read from the questionnaire. "Few zeros" alone means little, since the rule is meant for common behaviours | BENCH | **Extra data.** An outside prevalence | **Adviser's inference** |
| Ever and current in wrong order | A different level of reporting under the other order. "Current but never ever" is a general consistency error and does not point to this fault | none | **Experiment or interviews.** Order experiment | **Adviser's inference** |
| High answers made to look deviant | A different share above the same cut-point under a longer scale. A nearly empty top category is not a symptom: the recommended scale produces one on purpose | none | **Experiment or interviews.** Split ballot of two scales | **Supported.** Schwarz and others, 1985 |
| Honest answer could endanger respondent | Nothing. It is an ethics matter for people, not a tool | none | **Not a data matter** | **Adviser's inference** |

### Mode

| Flag | What to look for | Check | Needs | Support |
|---|---|---|---|---|
| Does not work in this mode | Skips; breakoff. The label is broad, so read the flag's own text first | INR; also TIME | **Any file.** Paradata for TIME | **Adviser's inference** |
| Not everything needed is on screen | Nothing in one file. People answer without opening a hidden definition, so the answers look complete | none | **Experiment or interviews.** Split ballot with the definition shown | **Supported.** Conrad and others: respondents rarely asked for definitions |
| Hard to answer on a phone | Longer time, more skips and more identical answers on phones than on larger screens. Who uses a phone is mixed in unless device was assigned at random | DEV | **Extra data.** Device recorded | **Supported**, in part, for grids. Revilla and others: longer time clearly; identical answers only partly |
| Too much to hold by ear | The same option chosen more when it is read last | END | **Named condition.** Rotated order, recorded. A raw last-option share only shows how popular that option is | **Supported.** Holbrook and others, 2007 |
| Interviewer instructions or privacy missing | For missing instructions: answers varying by interviewer. For missing privacy: use the row "Privacy in the mode not addressed", since loss of privacy can shift every interviewer's answers the same way | IVAR | **Extra data.** Interviewer ids. Mixed with area unless interviewers were assigned at random | **Supported**, in part. Schnell and Kreuter: interviewers added variance beyond area, which they tie to hard-to-anchor questions |
| Routing hard to follow on paper | Answers where a skip was due, and blanks where an answer was due | CONS | **Named condition.** Paper cases, the filter item, and a file not yet edited for skips | **Supported.** Redline and others |
| Differs across the modes used | A distribution that differs by mode | MODE | **Extra data.** Mode recorded, and assigned at random | **Adviser's inference** |

### Whole questionnaire

| Flag | What to look for | Check | Needs | Support |
|---|---|---|---|---|
| Hard recall or mental arithmetic | More "don't know" and skips; round numbers, consistent with estimating; longer time | INR; also HEAP, TIME | **Any file.** Open numeric item for HEAP, paradata for TIME | **Supported** for nonresponse: Forsyth and others, Maitland. Exploratory for HEAP |
| Options mismatched or unbalanced | For mismatched options: more "other" and write-ins. Bunching at one end is also what a one-sided opinion looks like, so END is used only with rotated order | OTH; also END | **Named condition.** An "other" option, or rotated order | **Adviser's inference** |
| Needless agree-disagree or grid format | Same answer down a set that contains opposite items; inconsistent answers to opposites. To show that the grid itself caused it needs the same items asked one by one | STR; also ACQ | **Named condition.** A declared set with opposite items | **Supported**, in part. Schonlau and Toepoel; Weijters and others |
| Earlier question shapes a later one | The later item's answers change with the order | none | **Experiment or interviews.** Order experiment | **Supported.** Schwarz, Strack and Mai |
| Routing leads to inapplicable questions | Skips or "other" in the group wrongly sent there; answers that another question shows cannot apply. Edited files can hide both | INR within that group; also CONS, OTH | **Named condition.** Another question that identifies the group | **Adviser's inference** |
| Scales or periods inconsistent across questions | Rarely visible. QuestionR can read it from the questionnaire; its effect needs both versions fielded | none | **Experiment or interviews.** Split ballot | **Adviser's inference** |
| Research question not measured | Nothing. It is a gap in the questionnaire | none | **Not a data matter** | **Adviser's inference** |

## Counts

| | Labels | Share of 46 | Of these, with a check in the first version |
|---|---|---|---|
| Computable from any respondent file | 8 | 17% | 8 |
| Only if a named companion item or condition exists | 15 | 33% | 9 |
| Needs extra data: mode, device, an outside figure, interviewer ids or a reinterview | 7 | 15% | 3 |
| Nothing to compute: needs an experiment or interviews | 12 | 26% | 0 |
| Nothing to compute: not a data matter | 4 | 9% | 0 |
| **All** | **46** | **100%** | **20** |

The last column counts a label if at least one of its checks is marked "Yes" in the [checks table](#checks-the-crosswalk-uses). Six "named condition" labels have none:

- measures something other than the construct, and items overlap or repeat a domain (DIM);
- agree-disagree instead of construct's terms (ACQ);
- no route for no opinion (MID);
- too much to hold by ear (END);
- options mismatched or unbalanced (OTH, END).

Two of the 9 rest only on INR split by another question: does not apply to every respondent, and no truthful answer for non-doers. If that split is not built, the 9 becomes 7. "Needless agree-disagree or grid format" counts only once the opposite-items condition is added to STR.

No row is in the third group for paradata alone. Paradata only strengthens rows that already have a check from any file.

The statement for the Methods page is this: **about one fault label in six (8 of 46) can be followed into any respondent file. If the right companion items happen to be there, the first version can follow up to 17 of 46. All the checks listed here, including those planned for later, would reach 23 of 46 without extra data. For about a third (16 of 46) there is nothing to compute.** The link between the two tools is real but partial.

These are shares of fault labels, not of flags. Some labels may be raised far more often than others. The share of flags in a real review that can be followed is not known, because nobody has measured it.

By support, 20 rows are supported at least in part, 15 are my inference and 11 are exploratory. Among the 8 "any file" rows, 6 are supported.

I counted twice: with a script that reads the table, `data/fix_18_counts.R`, and separately with a plain text search. The first-version column comes from the script only. The script stops if a review label has no row here or a row has no label. It should be run whenever either side changes.

## What published studies found

The idea of comparing reviewers' flags with field data is not new. Several studies have done it, and **the results were mixed**.

| Study | What was compared | What it found |
|---|---|---|
| Forsyth, Rothgeb and Willis 2004 (as summarised in Yan and others' Table 1) | Problems found in pretesting, by three methods, against a telephone field experiment | Items with recall or sensitivity problems had higher nonresponse in the field. But the rewritten items did not cut item nonresponse by a significant amount |
| Olson 2010 | Ratings by six experts against item nonresponse and records | The experts disagreed widely with each other. Their average still picked out questions with more nonresponse and less accurate answers. A computer tool did less consistently |
| Yan, Kreuter and Tourangeau 2012 | Five methods on 15 items | Expert ratings went with one error measure (r = .53), but items the experts rated worse had higher predicted quality on another (r = .61, the wrong direction). Most correlations ran against expectation |
| Maitland and Presser 2016, 2018 | Four review methods and cognitive interviews against reliability, missing data, answer times and interview behaviour | Methods differed in what they predicted. Using several together usually did better than one. In Maitland's slides, expert review also predicted accuracy against records |
| Tourangeau, Sun and Yan, online 2020 | A computer tool that flags hard wording, against reinterview and field data | For adults it predicted nonresponse and answer time, but was at best weakly related to reliability. For youth it predicted neither |
| Roberts and others 2026 (working paper) | A language model applying a standard appraisal form to 118 draft questions, against an expert and novices | Agreement was broadly like that between novices and the expert. The model was notably less likely to flag social desirability risks. In the parts read, it was compared with people, not with field data |

Three lessons for this page.

- Flags for recall and for sensitivity have the best support for a link to nonresponse, with some support for faulty response options.
- A link to one symptom does not mean a link to accuracy or reliability.
- A rewrite that reads better may not change the symptom.

I make no claim that this suite is the first to do anything. One search for a language-model question reviewer tested against field data found none. One search is not enough to say none exists.

## What would make this defensible

### The main design: a split ballot inside one survey

A split ballot gives random halves of the sample different wordings. Here one half gets the original question and the other half gets the rewrite. Because chance decides who gets which, a difference is due to the wording and not to the topic or the people.

1. **Choose the questions and the symptom first.** One main symptom per flag, taken from this page, with its direction. Write it down before fieldwork.
2. **Change one fault at a time.** A rewrite that fixes three faults cannot credit any one rule.
3. **Hold the rest equal**: position, mode, who is asked and response options, unless one of those is the fault.
4. **Report the difference with its interval**, allowing for the sample design and for the number of questions tested. Do not report "symptom shown" or "not shown".
5. **Know what it proves.** A smaller symptom shows that the rewrite changed the symptom. It does not show that answers became more accurate. That needs a record to check against.

**It needs a large sample.** To detect a fall in nonresponse from 8% to 5%, each half needs about 1,060 people. From 8% to 4% it needs about 550. (Run in R: simple random sample, 80% power, 5% two-sided test, one question.) A clustered design or several questions need more. A small survey cannot test a rule this way, and the tool should say so.

For rows marked "Experiment or interviews", the outcome is a difference between versions. It shows that wording or order matters. It does not show which version is right.

### The comparison of flagged with unflagged questions is descriptive only

EvaluatR may show how flagged questions compare with unflagged ones of the same type. It must not call that a test of the rules. Flags are not handed out at random, and these things are mixed in:

| Mixed in | Why it matters |
|---|---|
| Topic and sensitivity | Hard topics attract flags and also cause nonresponse |
| Length, answer format, position, tiredness, share of people asked | They drive both the flag and the symptom |
| Rewriting before fieldwork | The worst questions were fixed. Flagged questions that reach the data are those someone judged harmless or could not change |
| Several flags on one question | A symptom cannot be credited to one rule |
| Several allowed symptoms per flag | More chances of a hit by luck |
| The same people answer every question; questions sit within surveys | The evidence is the number of questions and surveys, not the number of respondents |
| Dozens of rules compared at once | Some will look good by chance |

If this comparison is ever analysed across many surveys, it needs a model that allows for survey, question and respondent, the characteristics above as controls, one main symptom per rule, and a correction for the number of rules. Even then it stays observational. HEAP, MID, STR and ACQ can be compared only among questions where they can occur.

### When a prediction counts as made in advance

Only when the review came before fieldwork, the file says so, and the plan for the comparison was recorded before the data were opened. A time stamp on the file is not enough: QuestionR can be run on a questionnaire whose data already exist. The question-flags file, specified in [15](15_handover_and_department_folder.md), therefore has one row per question reviewed, with zero or more flags each, and also carries:

- the rule set and version in force;
- question type, position, and who is asked;
- wording as reviewed, an empty slot for wording as fielded, and a "revised after review" marker;
- a questionnaire fingerprint and the date of the review;
- slots for the fieldwork start date and for "had anyone seen results when this was written".

| Case | How EvaluatR labels it |
|---|---|
| Review dated before fieldwork, no one had seen results, and a recorded plan fixed the variable, comparison questions and symptom before the data were opened | Made in advance. **Cannot be assigned yet**: see below |
| Review after fieldwork began, or results already seen | Retrospective. Description only |
| Dates, answers or the recorded plan missing | Treated as retrospective |

**No file records that plan yet.** The flags file carries the dates, whether anyone had seen results, and the symptom each flag implies. It has no place for the comparison questions, and its variable name is an empty slot that the user fills later in EvaluatR. Until a place for the plan is specified, EvaluatR must not use "Made in advance" for any flag.

My proposal, for you to decide: EvaluatR writes the plan to its own run record before it loads the data file. The plan names the variable, the comparison questions, the one main symptom and its direction, with the date. That run record is not specified in [09](09_questionr_and_evaluatr.md) or [15](15_handover_and_department_folder.md) today. The run record in [16](16_report_rules.md) is for EstimatoR's reports and has no field for this plan.

All of these are the user's own statements. A file can record them; it cannot prove them.

### What I ask of you

1. **Review every row**, starting with the 8 "any file" rows, because those would be shown most often.
2. **Rule on the exploratory rows.** My recommendation: EvaluatR shows them marked "exploratory", and none of them is used to judge a rule.
3. **Check a source before it goes on screen.** Most were seen as abstracts or summaries only.
4. **Never score QuestionR from one survey.** One questionnaire gives a handful of flagged items.

## Sources

A worker looked these up by web search for this revision. "Summary" means a search tool's summary of the abstract or record, not the paper itself. Read each paper before citing it in the product.

| Work | What was seen |
|---|---|
| Al Baghal 2014, *Survey Research Methods* 8(3) | Summary |
| Belli, Schwarz, Singer and Talarico 2000, *Applied Cognitive Psychology* 14(4) | Summary |
| Conrad, Couper, Tourangeau and Peytchev 2006, *Journal of Official Statistics* 22(2) | Summary |
| Expenditure research on recall length: US Bureau of Labor Statistics papers on the Consumer Expenditure Survey | Summary of several. They report lower spending for longer or more distant recall |
| Forsyth, Rothgeb and Willis 2004, in Presser and others (eds) | Not seen. Taken from Table 1 of Yan, Kreuter and Tourangeau. The table's layout runs over a page break, so check the finding on rewritten items against the chapter |
| Holbrook, Krosnick, Moore and Tourangeau 2007, *Public Opinion Quarterly* 71(3) | Summary. 548 telephone experiments; the effects found were mostly toward the last option, and most common in harder questions |
| Holbrook and others 2014, *Public Opinion Quarterly* 78(3) | Summary |
| Kreuter, Presser and Tourangeau 2008, *Public Opinion Quarterly* 72(5) | Summary. Random assignment to three modes, checked against university records |
| Lenzner 2012, *Field Methods* 24(4) | Summary. Web experiment; results named but no sizes seen |
| Maitland and Presser 2016 and 2018, *Journal of Survey Statistics and Methodology* 4(3) and 6(4) | Summaries |
| Maitland 2015, "A Comparison of Ex-ante, Laboratory, and Field Methods for Evaluating Survey Questions", conference slides ("Maitland" in the tables). Federal Committee on Statistical Methodology (FCSM) 2015 conference, going by the file name; the slides do not name the event. [apps.bea.gov/icsp/fcsm/assets/docs/J4_Maitland_2015FCSM.pdf](https://apps.bea.gov/icsp/fcsm/assets/docs/J4_Maitland_2015FCSM.pdf) | All 15 slides read. Slide 13 names two predictors of item nonresponse: response-category problems found with the appraisal form, and recall problems found in **cognitive interviews**, not by reviewers. It gives no sizes or signs |
| Menold 2020, *Journal of Official Statistics* 36(4) | Summary. The abstract does not mention skips or middle answers, so their absence here is lack of support, not disproof |
| Näher and Krumpal 2012, *Quality & Quantity* 46(5) | Summary of the design only |
| Olson 2010, *Field Methods* 22(4) | Summary of the abstract |
| Redline, Dillman, Dajani and Scaggs 2002, US Census Bureau report | Summary. One redesign cut wrongly answered items from 19.7% to 13.5% |
| Revilla, Toninelli and Ochoa, *Telematics and Informatics* 34 | Summary of the working paper and poster. Random assignment to device |
| Roberts and others 2026, Survey Futures Working Paper 22 | Abstract, conclusion and parts of the text read |
| Saris, Revilla, Krosnick and Shaeffer 2010, *Survey Research Methods* 4(1) | Summary |
| Schnell and Kreuter 2005, *Journal of Official Statistics* 21(3) | Summary |
| Schonlau and Toepoel 2015, *Survey Research Methods* 9(2) | Summary |
| Schwarz, Hippler, Deutsch and Strack 1985, *Public Opinion Quarterly* 49(3) | Summary. 37.5% against 16.2% reported over 2.5 hours of television; figures from later papers that cite it |
| Schwarz, Strack and Mai 1991, *Public Opinion Quarterly* 55 | Summary |
| Shaeffer, Krosnick, Langer and Merkle 2005, *Public Opinion Quarterly* 69(3) | Summary. Results from later papers only |
| Sturgis, Roberts and Smith 2014, *Sociological Methods & Research* 43(1) | Summary |
| Tourangeau, Sun and Yan, *Journal of Survey Statistics and Methodology* 9(4) | Summary of the full text |
| Weijters and Baumgartner 2012, *Journal of Marketing Research* 49(5); Weijters, Baumgartner and Schillewaert 2013, *Psychological Methods* 18(3) | Summaries |
| Yan, Kreuter and Tourangeau 2012, *Journal of Official Statistics* 28(4) | Full text extracted; Table 1, the correlations and the conclusion read in part |
| Yan and Tourangeau 2008, *Applied Cognitive Psychology* 22(1) | Summary |

**Not checked.** No search was run for the rows marked "Adviser's inference", so support for some of them may exist. The course materials that QuestionR's rules cite were not opened for data symptoms. No check here has been run on real survey data.

## Change history

**22 December 2026, revised after audit** ([research/20](research/20_plan_audit.md)).

- **Counts corrected.** The first draft said 43 labels, split 27, 5 and 11. The rule files hold 48, of which 46 can be raised in a review. Rows are now counted in five groups by what they need.
- **Seven rows moved to "nothing to compute"**, because the symptom was wrong, unsupported or invisible in one file: asks two things at once, items keyed in one direction, count or rate mismatched, vague categories, ever and current order, high answers made to look deviant, and not everything on screen.
- **Two rows moved the other way**, to a reinterview check: double meanings, and unclear what, whose, where or when.
- **Conditions and warnings added** to the remaining rows. "Few zeros" is gone as a symptom, and with it the ZERO check. Checks for interviewers (IVAR) and device (DEV) now have codes.
- **Support and Needs columns added**, with a source list that says what was actually seen.
- **The claim that no question reviewer has this evidence was removed.** Published studies exist, with mixed results.
- **The evidence plan was rewritten.** The split ballot is the main design. Comparing flagged with unflagged questions is descriptive. A time stamp alone no longer counts as a prediction made in advance.
- **Each check is marked** as in or out of EvaluatR's first version.

**22 December 2026, second correction** ([research/21](research/21_corrections_check.md)).

- **First-version reach stated.** The Methods page sentence now gives 17 of 46 for the first version beside 23 of 46 for all the checks listed. The counts table has a first-version column, computed by `data/fix_18_counts.R`. DIM is no longer described as partly usable for flags.
- **"Made in advance" is on hold.** No file records the plan it depends on. The page now says so, proposes a place, and bars the label until one is specified.
- **Labels, not flags.** The Methods page sentence now speaks of fault labels, and says the share of flags in a real review is not known.
- **The Maitland slides are identified** by title, conference and web address, with what they show about nonresponse. No Support value changed.
