# ui_help.R: the content of the Methodology tab, and the best practices shown
# on it. Start here is the shared start_page() (R/shell.R), with the text in
# R/fields_svysegment.R.
#
# The method report is the PDF in www/reports/, which Shiny serves at
# reports/ with no resource path to register.

# Bold text followed by punctuation, without the space HTML would put between.
b_ <- function(x) tags$strong(x, .noWS = "after")

# Best practices, from what was the Start here page; on Methodology, under the
#   three cards.
best_practices <- function()
  bslib::card(bslib::card_header("Best practices"), tags$ul(class = "small",
    tags$li(tags$strong("Write the research question first."), " On the survey card, ",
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
            "the decisions, the evidence behind each, and the caveats.")))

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
# The limits: what the tool does not address and what has not been tested.
#   Shown on Methodology and, as METHOD_LIMITS, at the end of the report.
SEG_NOT_ADDRESSED <- tags$p(class = "small text-muted",
       "It does not address coverage, nonresponse beyond the weights supplied, question wording, or data ",
       "processing. The weights are taken as fixed. The intervals take the number of segments and the fitted ",
       "model as given; for comparisons between groups this makes them narrower than they should be. Each ",
       "question is assumed to mean the same thing in every group compared. Tests are not adjusted for the ",
       "number of variables examined. A quota or opt-in sample gets model-based intervals, which hold only if ",
       "the weights account for who was selected; the report says so.")

SEG_NOT_TESTED <- tags$p(class = "small text-muted",
       "Not tested: a real phone survey file (the interviewer design was tested with ",
       "sampling units standing in for interviewers), and the deployed server. No test compares the ",
       "intervals with a known answer, so the tests show the results are unchanged, not that the ",
       "intervals cover the truth as often as stated. The test is tests/smoke.R in the source code.")

METHOD_LIMITS <- tagList(SEG_NOT_ADDRESSED, SEG_NOT_TESTED)

# The three cards every DrSvyR tool ends with (method_ui() in shell.R):
#   what the tool is, the sources of error it addresses, and how it was tested.
method_page <- function() method_ui(
  addresses_heading = "The sources of error it addresses",
  more = best_practices(),
  what = tagList(
    tags$p("svysegment finds a small number of types of respondent in a battery of ",
           "related survey questions, places each respondent in the type their answers ",
           "fit best, and compares how common each type is across groups. The method is ",
           b_("latent class analysis"), ", fitted with the survey weights, with every ",
           "interval computed from the design the file records."),
    tags$p("The tool computes every number. A language model, where a key is supplied, explains ",
           "and drafts beside the cards; it sees only summaries the tool has already computed, ",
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
    SEG_NOT_ADDRESSED),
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
    SEG_NOT_TESTED))
