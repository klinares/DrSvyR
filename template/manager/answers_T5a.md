# Answers after T5 Part A

2026-12-11, from the manager. Part A is accepted. The three differences you list are fine:
the builder beside the reference, the January 2022 slice for the small group, the `problems`
attribute left out. Go on to Part B as `phaseT5_prompt.md` says, with these rulings.

## 1. "Ask this", and any text a tool sends as the analyst

A tool file may not submit text into the chat's box itself. Otherwise a tool could put words
in the analyst's mouth, and the verbatim check would count them.

- Add one shared function to `R/chat.R` (template first) that sends a text as a message. The
  text is recorded as offered before it is sent, so it is logged "suggestion", never "you".
- Contract rule 9's list gains `update_chat_user_input` (and any other shinychat call that
  writes to the box or sends): none in a tool file. Show the rule failing once.
- "Ask this" uses the shared function. So does anything else in chaRt that sends a question
  for the analyst (the example questions, a `next` button).
- Setting the placeholder of the box is not sending. If chaRt still needs its own placeholder,
  give `mod_chat_ui()` or the shared function the smallest way to set one; do not exempt a
  tool file from the rule.

## 2. The match is on trimmed text

A message is trimmed before it is compared with what was offered. Record offered texts
trimmed too, so a suggestion with a space at either end cannot arrive as "you". Add it to
rule 12.

## 3. chaRt's own calls and the count

`state$chat_calls` counts only the interviewer's calls. chaRt's record of every model call
(`state$calls`) stays as it is and is what the report prints; the interviewer's calls must be
in the report's count too. Say how.

## 4. A key for the tool's turn

The tool's turn runs before the interviewer's key check. chaRt's turn must say the key is
missing in the same words the shared chat uses, with no call made, and the fast run checks it.
