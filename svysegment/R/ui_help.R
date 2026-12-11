# ui_help.R: the Start here tab, in cards (what the method is and the problem
# it solves, who decides what, how to use the tool, and best practice), and
# the content of the Methodology tab. The office logo is in ui_shell.R.
#
# The method report is the PDF in www/reports/, which Shiny serves at
# reports/ with no resource path to register.

# Bold text followed by punctuation, without the space HTML would put between.
b_ <- function(x) tags$strong(x, .noWS = "after")

# key is the key box (mod_key_ui()), which sits at the top beside a short
#   account of the tool. The method and its testing are on Methodology; what a
#   number on a card means is a question for the chat.
help_ui <- function(key = NULL) {
  tagList(
    bslib::layout_columns(
      col_widths = c(7, 5),
      bslib::card(
        bslib::card_header("What this tool does"),
        tags$p(
          "It finds a small number of ", b_("types of respondent"), ", called ",
          "segments, in a set of related survey questions, places each respondent ",
          "in the segment their answers fit best, and compares how common each ",
          "segment is across groups such as region, age or education. Every ",
          "interval is computed from the design the file records."),
        tags$p(class = "small text-muted mb-0",
               "The method is on the Methodology page. With a key, the chat on the ",
               "right answers questions about the open card.")),
      key),

    bslib::layout_columns(
      col_widths = c(7, 5),
      bslib::card(
        bslib::card_header("Using the tool"),
        tags$ol(class = "mb-2",
          tags$li(tags$strong("Setup."), " Upload a file or use the demonstration ",
                  "survey, say how the sample was drawn, choose the questions and ",
                  "write your research question, then approve the plan."),
          tags$li(tags$strong("Workspace."), " Four cards, each opening once the one ",
                  "before is decided: how many segments, which items, their names, ",
                  "and the groups to compare."),
          tags$li(tags$strong("Download."), " The report is the one download. You review ",
                  "any drafted paragraph first.")),
        tags$p(class = "small text-muted mb-0",
               "Closing or refreshing this tab ends the session and deletes its ",
               "work, so download the report first. The search on the Workspace ",
               "takes a few minutes; leave the tab open while it runs.")),
      bslib::card(
        bslib::card_header("Who decides what"),
        tags$ul(class = "small mb-0",
          tags$li(tags$strong("You make every decision."), " Each is recorded with the ",
                  "evidence you had in front of you."),
          tags$li(tags$strong("R computes every number"), " and decides which groups differ."),
          tags$li(tags$strong("The chat explains and drafts."), " It cannot press a button."),
          tags$li(tags$strong("No respondent record reaches a model,"), " and no standard ",
                  "error: only summaries R has already computed."),
          tags$li(tags$strong("Drafted paragraphs are marked"), " in the report until you ",
                  "review them. The model's instructions are in ",
                  tags$a(href = "ai_reflexes.md", target = "_blank", "ai_reflexes.md"), ".")))),

    bslib::accordion(
      open = FALSE, class = "mb-3",
      bslib::accordion_panel(
        "Best practices",
        tags$ul(class = "small",
          tags$li(tags$strong("Write the research question first."), " On Items, ",
                  "before you see any result. A question written afterwards tends to ",
                  "be the one the results happen to answer."),
          tags$li(tags$strong("Choose a coherent battery."), " Several questions ",
                  "about one subject, with the same kind of answer scale. Drop a ",
                  "question nearly everyone answers the same way; it cannot tell ",
                  "people apart."),
          tags$li(tags$strong("Pick the number of segments on more than one ",
                              "number."), " Prefer the size where the criterion ",
                  "levels off, every segment is a meaningful share of the population, ",
                  "and the profiles differ in ways you can describe."),
          tags$li(tags$strong("Check the model fits the battery."), " If people ",
                  "differ mostly in how much they agree with everything, a single ",
                  "scale describes them better than types. Card 2 shows this; read ",
                  "it before naming anything."),
          tags$li(tags$strong("Name from the profile, not the hope."), " A name ",
                  "should be true of the plot beside it."),
          tags$li(tags$strong("Write the hypothesis before the comparison."), " The ",
                  "report prints it beside the result, and counts every variable you ",
                  "examined."),
          tags$li(tags$strong("Describe, do not explain."), " A segment that is more ",
                  "common in one group says who is in it, not why."),
          tags$li(tags$strong("Go back sparingly."), " Removing a question to ",
                  "improve the fit tunes the model to this sample. The report says so."),
          tags$li(tags$strong("Share the report, not screenshots."), " It carries ",
                  "the decisions, the evidence behind each, and the caveats.")))))
}

# One link per method report found in www/reports/.
help_reports <- function() {
  reports = c("survey_lca_report.pdf" =
                "Segmenting a survey population without overstating what the design supports")
  have = reports[file.exists(file.path("www", "reports", names(reports)))]
  if (!length(have))
    return(tags$p(class = "small text-muted", "The method report is not in www/reports/."))
  tags$ul(class = "small", purrr::imap(have, function(txt, f)
    tags$li(tags$a(href = file.path("reports", f), target = "_blank", txt, " (PDF)"),
            ": the full methodology and a worked example on the demonstration survey.")))
}

# ---- the Methodology tab ------------------------------------------------------
# The three cards every DrSvyR tool ends with (method_ui() in ui_shell.R):
#   what the tool is, the sources of error it addresses, and how it was tested.
method_page <- function() method_ui(
  addresses_heading = "The sources of error it addresses",
  what = tagList(
    tags$p("svysegment finds a small number of types of respondent in a battery of ",
           "related survey questions, places each respondent in the type their answers ",
           "fit best, and compares how common each type is across groups. The method is ",
           b_("latent class analysis"), ", fitted with the survey weights, with every ",
           "interval computed from the design the file records."),
    tags$p("R computes every number. A language model, where a key is supplied, explains ",
           "and drafts beside the cards; it sees only summaries R has already computed, ",
           "never a respondent record, and every number it writes is checked against them."),
    tags$h6("Method report"),
    help_reports()),
  addresses = tagList(
    tags$p("In the total survey error framework an estimate is wrong for reasons of ",
           b_("representation"), " (who was reached) and of ", b_("measurement"),
           " (what their answers mean). This tool works at the analysis stage and addresses these:"),
    tags$ul(
      tags$li(tags$strong("Sampling error."), " Where the file records strata and sampling units, every interval comes ",
              "from replicate weights built from that design, and the degrees of freedom are the design's. Intervals ",
              "that ignore the design are too narrow. Where the file records only interviewers, or only a weight, the ",
              "intervals reflect that and no more: they cannot reflect a sample design the file does not record."),
      tags$li(tags$strong("Variation between interviewers"), " (phone surveys). With interviewer IDs, one interviewer ",
              "at a time is left out, so the intervals include the variation between interviewers. It is not reported ",
              "separately, and it is mixed with any differences between the cases each interviewer was given."),
      tags$li(tags$strong("Uncertain placement."), " The segments are a model's summary of the answers, not something ",
              "that could be observed directly. Placing a respondent in one segment can be wrong, so the tool reports ",
              "how certain the placements are and shows estimates corrected for wrong placements beside the ",
              "uncorrected ones. Differences between groups are tested on the uncorrected ones.")),
    tags$p(class = "small text-muted",
           "It does not address coverage, nonresponse beyond the weights supplied, question wording, or data ",
           "processing. The weights are taken as fixed. The intervals take the number of segments and the fitted ",
           "model as given; for comparisons between groups this makes them narrower than they should be. Each ",
           "question is assumed to mean the same thing in every group compared. Tests are not adjusted for the ",
           "number of variables examined. A quota or opt-in sample gets model-based intervals, which hold only if ",
           "the weights account for who was selected; the report says so.")),
  tested = tagList(
    tags$ul(
      tags$li(tags$strong("Estimates against saved references."), " A test run on the ",
              "demonstration survey reproduces two saved sets of results exactly, so a ",
              "change to the code that moved an estimate would fail it."),
      tags$li(tags$strong("The design."), " Three kinds of design (strata and sampling ",
              "units, interviewers only, weights only), their checks and their degrees ",
              "of freedom."),
      tags$li(tags$strong("Recodes."), " Each rule a regrouping must pass before it is ",
              "applied."),
      tags$li(tags$strong("The chat."), " The facts it is given on every card, the checks ",
              "on its replies, and a full run of the Workspace with the model replaced ",
              "by a stub. It has also been run against a real model, with every reply read.")),
    tags$p(class = "small text-muted",
           "Not tested: a real phone survey file (the interviewer design was tested with ",
           "sampling units standing in for interviewers), and the deployed server. No test compares the ",
           "intervals with a known answer, so the tests show the results are unchanged, not that the ",
           "intervals cover the truth as often as stated. The test is tests/smoke.R in the source code.")))
