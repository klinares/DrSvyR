# ui_help.R: the content of the Methodology tab, and the best practices shown
# on it. Start here is the shared start_page() (R/shell.R), with the text in
# R/fields_svymeasurement.R.
#
# The method report is the PDF in www/reports/, which Shiny serves at
# reports/ with no resource path to register. This tab is the only place that
# names methods, software and sources.

# Bold text followed by punctuation, without the space HTML would put between.
b_ <- function(x) tags$strong(x, .noWS = "after")

best_practices <- function()
  bslib::card(bslib::card_header("Best practices"), tags$ul(class = "small",
    tags$li(tags$strong("Write the research question first."), " A question written after the results tends to be the one the ",
            "results happen to answer."),
    tags$li(tags$strong("Choose a coherent battery."), " Several questions about one subject, with the same kind of answer scale. ",
            "Two questions with nearly the same wording look like a factor of their own."),
    tags$li(tags$strong("Start from what the questions ask."), " Let the search inform the structure, not decide it. Prefer the ",
            "simplest structure that matches what the questions mean."),
    tags$li(tags$strong("Do not choose a structure by fit alone."), " A model with more to adjust nearly always fits better, and a ",
            "general factor with narrower ones has the most."),
    tags$li(tags$strong("Name from the loadings, not the hope."), " A name should be true of the questions listed beside it, and ",
            "say which end is high."),
    tags$li(tags$strong("Write the hypothesis before the comparison."), " The report prints it beside the result, and counts every ",
            "comparison you made, removed ones too."),
    tags$li(tags$strong("Describe, do not explain."), " A group that is higher on a factor says who gives which answers, not why."),
    tags$li(tags$strong("Go back sparingly."), " Removing a question or adding a link to improve the fit tunes the model to this ",
            "sample. The report says so."),
    tags$li(tags$strong("Share the report, not screenshots."), " It carries the decisions, the evidence behind each, and the caveats.")))

# One link per method report found in www/reports/.
help_reports <- function() {
  reports = c("survey_cfa_report.pdf" =
                "Measuring one continuum across a clustered sample without understating its uncertainty")
  have = reports[file.exists(file.path("www", "reports", names(reports)))]
  if (!length(have))
    return(tags$p(class = "small text-muted", "The method report is not in www/reports/."))
  tagList(
    tags$ul(class = "small", purrr::imap(have, function(txt, f)
      tags$li(tags$a(href = file.path("reports", f), target = "_blank", txt, " (PDF)"),
              ": the workflow this tool grew from, with a worked example on the demonstration survey."))),
    tags$p(class = "small text-muted", "The tool departs from the report in these places:"),
    tags$ul(class = "small text-muted",
      tags$li("It fixes each factor's variance at one, where the report fixes one loading."),
      tags$li("Every refit starts from the main solution and is turned to its sign, where the report starts each one afresh. ",
              "A refit started afresh is used only when that one fails."),
      tags$li("When a refit fails, the variance is scaled up for the ones left out."),
      tags$li("It also fits second-order and bifactor models, and first checks that the data settle the model."),
      tags$li("It reports reliability, with intervals."),
      tags$li("It tests the correlation left over between each pair of items with the survey's design."),
      tags$li("It compares groups inside the model, where the report compares scores.")))
}

# ---- the Methodology tab ------------------------------------------------------
# The limits: what the tool does not address and what has not been tested.
#   Shown on Methodology and, as METHOD_LIMITS, at the end of the report.
MEAS_NOT_ADDRESSED <- tags$p(class = "small text-muted",
       "Not done: it does not test whether the questions work the same way in every group compared (measurement invariance), ",
       "so a difference between groups may partly be a difference in how a question is understood. It fits each model from one set of ",
       "starting values, except that a bifactor model is tried from two more. Its fit indices are weighted but not adjusted for how the sample was drawn. ",
       "It does not address coverage, nonresponse beyond the weights supplied, or data processing, and the weights are taken ",
       "as fixed. The intervals take the chosen structure as given, so they do not include the uncertainty of having chosen it. ",
       "Tests are not adjusted for the number of variables examined. A quota or opt-in sample gets model-based intervals, ",
       "which hold only if the weights account for who was selected; the report says so.")

MEAS_NOT_TESTED <- tags$p(class = "small text-muted",
       "Not tested: a real phone survey file, and the deployed server. The simulated surveys had known answers, but they were ",
       "well-behaved ones: they do not show how the intervals behave with very few sampling units or very small groups.")

METHOD_LIMITS <- tagList(MEAS_NOT_ADDRESSED, MEAS_NOT_TESTED)

# What is estimated and how, one topic each.
method_steps <- function() bslib::card(bslib::card_header("What is estimated, and how"), tags$ul(class = "small",
  tags$li(tags$strong("The model."), " Confirmatory factor analysis, fitted with the survey weights in the lavaan software. Answers ",
          "treated as ordered categories use weighted least squares on polychoric correlations (WLSMV), on respondents who ",
          "answered every item. Answers treated as continuous use maximum likelihood with robust corrections (MLR), and can use ",
          "respondents who skipped some items."),
  tags$li(tags$strong("How many factors."), " Eigenvalues of the weighted correlations, each with an interval, are read against ",
          "random answers (parallel analysis). The random data sets have as many rows as the sample is worth once ",
          "its design is counted, not as many as it has respondents. The exploratory solutions are rotated (geomin) and have no intervals."),
  tags$li(tags$strong("Intervals."), " The model is fitted again on every replicate of the sample, for all three kinds of design: strata and ",
          "sampling units, interviewers, or a weight alone (respondents are then put in random groups). The spread of the refits ",
          "gives the interval of every loading, correlation and reliability. A refit that gives no answer is left out and counted; one ",
          "that gives an impossible solution is kept and counted. Refits start from the main solution and stay near it, so ",
          "they cannot show that a quite different set of loadings would fit as well. That is checked first, on the main fit."),
  tags$li(tags$strong("Whether the data settle the model."), " Some models have more than one set of loadings that fits equally well, ",
          "whatever the sample size. A bifactor model with only two specific factors of three items or fewer is one, unless an item is ",
          "left on the general factor alone. The known patterns are refused before fitting. After it, the tool checks that no loadings ",
          "can move together without changing the correlations the model implies (the rank of the Jacobian). A model that fails gets ",
          "no intervals and cannot be accepted. A bifactor model is treated differently, because it is often only weakly settled on ",
          "real answers: it is refused only when that check fails outright. When it nearly fails, or when fitting the model again ",
          "from two other starting points ends in other loadings that fit at least as well, the model keeps its intervals and can ",
          "be accepted, with a warning on its card and in the report that the split between general and specific is not firm."),
  tags$li(tags$strong("Scale and sign."), " Each factor's variance is fixed at one, and no single item sets its scale. A ",
          "factor can come out upside down in a refit without meaning anything, so every refit is turned to match the main fit ",
          "before the spread is taken."),
  tags$li(tags$strong("Not determined."), sprintf(paste(" Where an interval covers at least %.0f percent of the range a quantity can take, or a",
          "group mean's interval is at least %.0f standard deviations wide, the tool prints \"not determined\" instead of a number.",
          "Both lines are conventions of this tool."), 100 * MEAS_WIDE, MEAS_WIDE_GROUP)),
  tags$li(tags$strong("Reliability."), " Omega for the total and for each factor; with a general factor, also omega hierarchical, the ",
          "share of the common variance that is general (ECV), the share of item pairs that only the general factor links (PUC), and ",
          "H for each factor. For ordered answers, omega is that of the added-up answers themselves (Green and Yang). A second-order model is ",
          "first split into general and specific parts (Schmid and Leiman). An item that runs against what a score measures is counted ",
          "in reverse in it: against the general factor for the total, or against the factor for the factor's own score. With no general ",
          "factor, a factor that runs against the others is turned as a whole in the total."),
  tags$li(tags$strong("Two items on a specific factor."), " Their loadings on it cannot both be estimated, so they are held equal in size, ",
          "with opposite signs when the two items run opposite ways once the general factor is taken out. That is settled on the main ",
          "fit and kept in every refit. Answers treated as continuous are first divided by their standard deviations, so the ",
          "units a question is coded in do not matter."),
  tags$li(tags$strong("Where the model misses."), " The correlation left over between each pair of items is tested with the replicates and ",
          "adjusted for the number of pairs (Holm). Modification indices are shown as a ranking only, because they ignore the survey design."),
  tags$li(tags$strong("Groups."), " The latent means are estimated inside the model, which is fitted again with the groups in it, on every ",
          "replicate. The other two estimates average the respondents' scores. A score is pulled toward the population average, ",
          "more so when the items are less reliable, so averages of scores understate differences between groups. Differences are ",
          "tested on the latent means and adjusted for the number of pairs (Holm). All are in standard deviations from the ",
          "population average, or, where some people are left out of a comparison, from the average of the people compared.")))

METHOD_SOURCES <- c(
  "Asparouhov, T. (2005). Sampling weights in latent variable modeling. Structural Equation Modeling.",
  "Green, S. B., and Yang, Y. (2009). Reliability of summed item scores using structural equation modeling: an alternative to coefficient alpha. Psychometrika.",
  "Holm, S. (1979). A simple sequentially rejective multiple test procedure. Scandinavian Journal of Statistics.",
  "Horn, J. L. (1965). A rationale and test for the number of factors in factor analysis. Psychometrika.",
  "Lumley, T. (2004). Analysis of complex survey samples. Journal of Statistical Software.",
  "Reise, S. P. (2012). The rediscovery of bifactor measurement models. Multivariate Behavioral Research.",
  "Rodriguez, A., Reise, S. P., and Haviland, M. G. (2016). Evaluating bifactor models: calculating and interpreting statistical indices. Psychological Methods.",
  "Rosseel, Y. (2012). lavaan: an R package for structural equation modeling. Journal of Statistical Software.",
  "Rust, K. F., and Rao, J. N. K. (1996). Variance estimation for complex surveys using replication techniques. Statistical Methods in Medical Research.",
  "Schmid, J., and Leiman, J. M. (1957). The development of hierarchical factor solutions. Psychometrika.",
  "Wolter, K. M. (2007). Introduction to Variance Estimation. Springer.")

# The three cards every DrSvyR tool ends with (method_ui() in shell.R):
#   what the tool is, the sources of error it addresses, and how it was tested.
method_page <- function() method_ui(
  addresses_heading = "The sources of error it addresses",
  more = tagList(method_steps(), best_practices(),
                 bslib::card(bslib::card_header("Sources"), tags$ul(class = "small", purrr::map(METHOD_SOURCES, tags$li)))),
  what = tagList(
    tags$p("svymeasurement checks how well a battery of related survey questions measures the one or more things behind them, places ",
           "each respondent on those things, and compares groups. The method is ", b_("confirmatory factor analysis"),
           ", fitted with the survey weights, with intervals computed from the design the file records."),
    tags$p("The analyst says which questions belong together. The structure can be one factor, several related factors, factors ",
           "that are parts of a general one, or a general factor beside narrower ones."),
    tags$p("The tool computes every number. An AI assistant, where a key is supplied, explains ",
           "and drafts beside the cards; it sees only summaries the tool has already computed, ",
           "never a respondent record, and every number it writes is checked against them."),
    tags$h6("Method report"),
    help_reports()),
  addresses = tagList(
    tags$p("In the total survey error framework an estimate is wrong for reasons of ",
           b_("representation"), " (who was reached) and of ", b_("measurement"),
           " (what their answers mean). This tool works at the analysis stage and addresses these:"),
    tags$ul(
      tags$li(tags$strong("Measurement error."), " A single answer reflects what the question is about and much else. The model separates ",
              "what related questions share from what is particular to each, and says how reliable the result is. It cannot see an error ",
              "that all the questions share."),
      tags$li(tags$strong("Sampling error."), " Where the file records strata and sampling units, the intervals come ",
              "from that design. Where it records only interviewers, or only a weight, the ",
              "intervals reflect that and no more: they cannot reflect a sample design the file does not record."),
      tags$li(tags$strong("Variation between interviewers"), " (phone surveys). With interviewer IDs, one interviewer ",
              "at a time is left out, so the intervals include the variation between interviewers. It is not reported ",
              "separately, and it is mixed with any differences between the cases each interviewer was given.")),
    MEAS_NOT_ADDRESSED),
  tested = tagList(
    tags$ul(
      tags$li(tags$strong("Known answers."), " Surveys were simulated with loadings, correlations and group differences set in advance, ",
              "for all four structures, with and without clusters, and the tool was checked against them. For one structure, the ",
              "intervals were also checked over repeated samples."),
      tags$li(tags$strong("Reliability."), " The formulas were compared with an independent calculation of them, on the same fitted models."),
      tags$li(tags$strong("Awkward cases."), " Refits that fail, factors that come out upside down, answers too rare ",
              "to stand alone, and models the data cannot settle."),
      tags$li(tags$strong("The steps."), " Each step from the design to a comparison, run on the demonstration survey with the AI assistant ",
              "replaced by fixed replies.")),
    MEAS_NOT_TESTED))
