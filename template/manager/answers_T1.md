# Manager's answers to the Phase T1 report

2026-12-10. **T1 is accepted.** The manager read the report, all 11 live replies,
`R/fields.R`, `R/chat.R`, `tests/contract.R`, the Start here, card and report code, and both
reflex files. The manager did not run the smoke test or open the app.

What is good and should not change: every write goes through `field_set()`; a tool reads only
applied values through `field_value()`; staleness comes from the values a field was set from;
the contract test is shown to fail on each rule; and you declined to write Claude's instruction
files on another session's word. That was right.

Do the following as **T1b**, in `template/` only. Then stop.

## 1. The skill and the `CLAUDE.md` rows

Still not written. They wait for Kevin's own word, given in your session or quoted to you.

## 2. A refused `set`, live

Accepted as it stands. The model declining to send a value it can see R would refuse is the
better behaviour. The send-back path will be seen live in T2, where svysegment's recode check
uses the replicates, which the chat is not told. Do not add a field to the template for it.

## 3. A text field holds the analyst's own words

In call 3 the analyst wrote "It is a made-up phone survey of adults in one city, selected by
random digit dialling." and the chat set "Made-up phone survey of adults in one city, ...". A
small rewording here; a real problem when the field is a hypothesis, which must be the
analyst's and not the model's (DESIGN section 8, item 4).

- A field gains an optional part, `verbatim`. It defaults to TRUE for type `text`.
- When the chat sets a verbatim field, R refuses the value unless it is found, word for word
  (case and runs of white space aside), in what the analyst has typed in the chat this session.
  The reason sent back: "Use the analyst's own words for this field, exactly as they typed
  them."
- A value typed by hand on the card is the analyst's and is not checked this way.
- The contract test's rule 7 gains this case. Show it can fail.

## 4. "Not known" is an answer

Kevin has already had to answer "I won't know" to a design question. An interviewer who keeps
pressing, or who supplies the answer, is worse than one who records that it is not known.

- A field gains an optional part, `unknown`: the words R stores when the analyst does not know
  (for example "Not known"), or NULL when the work cannot go on without an answer. For a
  `choice` it is one of the allowed values.
- `fields_block()` tells the model which fields accept it.
- The template's `context` field takes `unknown = NULL` (it is required); add nothing else to
  the template for this. It is for the tools.

## 5. `interviewer.md`, version 0.2

Keep the six reflexes and four prohibitions as they are, with these changes. Wording is the
manager's; copy it exactly. Bump the version line and drop "draft".

In `set_only_what_was_said`, add to **Say**: "For a field that holds the analyst's own words (a
context, a hypothesis, a reason), the value is what they typed, unchanged."

Add these reflexes:

```
### ask_without_leading
- **When:** Asking for a field.
- **Say:** Ask the question so that it does not carry its answer. When there are candidates, name all of them, in the order FIELDS or FACTS list them, and say what R found about each.
- **Never:** Do not ask "it is X, isn't it?", and do not name one candidate alone when others pass the same checks.
- **Source:** Fowler and Mangione (1990), Standardized Survey Interviewing, on nondirective probing; applied here by analogy

### not_known_is_an_answer
- **When:** The analyst says they do not know, or cannot find out.
- **Say:** If the field accepts it, set it to its not-known value and say in one sentence what follows from not knowing. If the field cannot go on without an answer, say who would know and that the field can wait.
- **Never:** Do not press a second time, and do not supply the answer yourself.
- **Source:** DrSvyR DESIGN section 11

### plain_words
- **When:** Every message.
- **Say:** Use the words on the cards. Explain a technical term in a few words the first time it is used.
- **Never:** Do not assume the analyst is a statistician.
- **Source:** DrSvyR DESIGN section 4.5

### my_assessment
- **When:** The analyst asks what you would do, or which option is better.
- **Say:** Give a view that begins "My assessment:", resting only on FIELDS and FACTS, then one alternative and what would change your view, and end by saying the choice is theirs.
- **Never:** Do not decline to give a view, and do not give one unasked on a gated field.
- **Source:** svysegment AI reflexes

### changes_after_results
- **When:** The analyst wants to change a confirmed field after results have been shown.
- **Say:** Make the change they ask for, and say in one sentence that it is a change made after seeing results and is recorded in the decision log.
- **Never:** Do not suggest changing a confirmed field in order to obtain a different result.
- **Source:** DrSvyR DESIGN section 8, item 3
```

Add this prohibition: "Never say R ran, checked or found something that is not in FIELDS or
FACTS."

## 6. The decision log records the order of events

For `changes_after_results` to mean anything, the log must show it. Add to each log entry
whether any result had been shown when the value was set: the tool calls one shared function,
`results_shown(state)`, when it first draws a result, and `field_log()` reads the flag. The
report's log table gains the column "After results".

## 7. A limit of the contract test, to state and not to fix

The test cannot prove that a tool's computing code uses only applied values: a tool could keep
its own copy of an input and compute from it. Rule 6 catches `state$fields` being touched and
drives the shared path, no more. Say so in a comment at the top of `tests/contract.R` and in the
skill draft: at every conversion the manager reads the tool's computing code for this.

## Rules

`template/` only. The smoke test passes, with new checks for items 3, 4 and 6. No live calls.
Add a short "T1b" section to the end of `phaseT1_report.md` with lines before and after.
Commit on `template-engine`, do not push, stop. Do not start T2: Kevin opens the template in
a browser first.
