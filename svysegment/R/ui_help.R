# ui_help.R: the Start here tab, in cards (what the method is and the problem
# it solves, who decides what, how to use the tool, and best practice), and
# the content of the Methodology tab. The office logo is in ui_shell.R.
#
# The method report is the PDF in www/reports/, which Shiny serves at
# reports/ with no resource path to register.

# Bold text followed by punctuation, without the space HTML would put between.
b_ <- function(x) tags$strong(x, .noWS = "after")

help_ui <- function() {
  tagList(
    bslib::layout_columns(
      col_widths = c(7, 5),
      bslib::card(
        bslib::card_header("What this tool does"),
        tags$p(
          "Surveys often ask a set of related questions, a ", b_("battery"),
          ", about one subject: trust in institutions, financial worries, views on ",
          "a policy. Reading those answers one question at a time misses the ",
          "patterns in how people answer them together. This tool looks for a ",
          "small number of distinct ", b_("types of respondent"),
          ", called segments, each with its own way of answering the set, places ",
          "every respondent it can in the segment their answers fit best, and ",
          "compares how common each segment is across the groups you care about, ",
          "such as region, age or education."),
        tags$p(
          "The method is ", b_("latent class analysis"), ". It treats ",
          "each person's answers as imperfect signals of a type nobody can observe ",
          "directly, so a segment is described by probabilities, for example ",
          "“members of this segment say they trust the courts a lot 62% of ",
          "the time”, rather than by a fixed rule."),
        tags$p(
          "The problem it solves is the interval around each estimate. Survey ",
          "samples are not drawn one person at a time: people are chosen in ",
          "clusters, within strata, and weighted. Standard software ignores that ",
          "and can report intervals that are too narrow, so a difference between ",
          "groups looks firmer than the data support. Here every interval is ",
          "computed from what the file records about how the survey was collected, ",
          "and the report says how much that changed the results. Where the file ",
          "records only an interviewer or only a weight, as many phone surveys do, ",
          "the intervals are built from those, and the report says what they do ",
          "and do not reflect. For a quota or opt-in sample they are model-based, ",
          "and the report says so.")),
      bslib::card(
        class = "border-primary",
        bslib::card_header(class = "bg-primary text-white", "Who decides what"),
        tags$ul(class = "small mb-0",
          tags$li(tags$strong("You make every decision:"), " the design, the questions, ",
                  "how many segments, which items stay, the names, and which groups to ",
                  "compare and how their categories combine. Each is recorded with the ",
                  "evidence you had in front of you."),
          tags$li(tags$strong("R computes every number"), " and decides which groups differ."),
          tags$li(tags$strong("The chat explains and drafts."), " With a key, a language ",
                  "model beside the cards answers questions about the open card, points ",
                  "to a row, and drafts names, readings and groupings for you to accept ",
                  "or edit. It cannot press a button."),
          tags$li(tags$strong("No respondent record reaches a model,"), " and no standard ",
                  "error: only summaries R has already computed, and every number it ",
                  "writes is checked against them."),
          tags$li(tags$strong("Drafted paragraphs are marked"), " “drafted by AI, not ",
                  "reviewed” in the report until you review them at download. Its ",
                  "instructions are in ", tags$a(href = "ai_reflexes.md", target = "_blank",
                                                  "ai_reflexes.md"), ".")))),

    bslib::layout_columns(
      col_widths = c(7, 5),
      bslib::card(
        bslib::card_header("Using the tool"),
        tags$ol(
          tags$li(tags$strong("Project."), " The first four steps are on Setup. Upload an ",
                  "SPSS or Stata file, or use the ",
                  "demonstration survey."),
          tags$li(tags$strong("Design."), " Say how the sample was drawn: strata and ",
                  "sampling units in the file, interviewers only, or neither (weights ",
                  "only). Tick the quota box for a quota or opt-in sample."),
          tags$li(tags$strong("Items."), " Describe the survey, write your research ",
                  "question, choose the battery and the codes that mean don't know."),
          tags$li(tags$strong("Review."), " Check the plan and approve it."),
          tags$li(tags$strong("Workspace."), " Four cards, each opening once the one ",
                  "before is decided: how many segments (fit a range, then choose); ",
                  "items (keep them, or remove some once with a reason); names (write ",
                  "or draft them, then accept, which places every respondent); and ",
                  "compare groups (add a variable with your hypothesis, combine its ",
                  "categories, and see the segments compared). The chat on the right ",
                  "answers questions about the open card."),
          tags$li(tags$strong("Download."), " The report is the one download. You review ",
                  "any drafted paragraph first.")),
        tags$p(class = "small text-muted",
               "Closing or refreshing this tab ends the session and deletes its ",
               "work, so download the report first. The search on the Workspace ",
               "takes a few minutes; leave the tab open while it runs."),
        tags$h6("Method report"),
        help_reports()),
      bslib::card(
        bslib::card_header("Best practices"),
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
#   what the tool is, the source of error it addresses, and how it was tested.
method_page <- function() method_ui(
  what = tagList(
    tags$p("svysegment finds a small number of types of respondent in a battery of ",
           "related survey questions, places each respondent in the type their answers ",
           "fit best, and compares how common each type is across groups. The method is ",
           b_("latent class analysis"), ", fitted with the survey weights, with every ",
           "interval computed from how the sample was collected."),
    tags$p("R computes every number. A language model, where a key is supplied, explains ",
           "and drafts beside the cards; it sees only summaries R has already computed, ",
           "never a respondent record, and every number it writes is checked against them."),
    tags$h6("Method report"),
    help_reports()),
  addresses = tagList(
    tags$p("In the total survey error framework an estimate is wrong for reasons of ",
           b_("representation"), " (who was reached) and of ", b_("measurement"),
           " (what their answers mean). This tool works at the analysis stage and ",
           "addresses two sources:"),
    tags$ul(
      tags$li(tags$strong("Sampling error, stated honestly."), " Respondents are drawn in ",
              "clusters, within strata, and weighted. Intervals that ignore this are too ",
              "narrow. Here every interval comes from replicate weights built from the ",
              "design the file records, and the degrees of freedom are the design's."),
      tags$li(tags$strong("Measurement error in the answers."), " Each answer is treated ",
              "as an imperfect signal of a type nobody observes directly. Placing a ",
              "respondent in one segment can be wrong, so the tool reports how certain ",
              "the placements are and shows estimates corrected for wrong placements ",
              "beside the uncorrected ones.")),
    tags$p(class = "small text-muted",
           "It does not address coverage, nonresponse beyond the weights supplied, ",
           "question wording, or data processing. A quota or opt-in sample gets ",
           "model-based intervals, and the report says so.")),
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
              "by a stub. It has also been run against a real model, twice, with every ",
              "reply read.")),
    tags$p(class = "small text-muted",
           "Not tested: a real phone survey file (the interviewer design was tested with ",
           "sampling units standing in for interviewers), and the deployed server. The ",
           "test is tests/smoke.R in the source code.")))
