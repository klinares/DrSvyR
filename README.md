# DrSvyR

<img src="images/drsvyr.jpeg" alt="DrSvyR" width="300">

**Website: [klinares.github.io/DrSvyR](https://klinares.github.io/DrSvyR/)**

Shiny apps for analysing complex survey data. Each app is a self-contained
folder that runs on its own and publishes to Posit Connect on its own.

What they share is a standard: every margin of error comes from how the sample
was actually drawn (strata, clusters and weights), not from a simple-random-
sampling default. Respondent data never enters this repository, and nothing an
app computes is presented as a decision the analyst did not make.

## Apps

| App | What it does |
|---|---|
| [`svysegment`](svysegment/) | Finds respondent types in a battery of survey questions with a weighted latent class model, and compares them across groups with design-based intervals. |
| [`svymeasurement`](svymeasurement/) | Checks what a battery of survey questions measures and how well, with a weighted confirmatory factor analysis, and compares groups on it with design-based intervals. |
| [`QuestionR`](QuestionR/) | Helps a public opinion analyst draft survey items and review a questionnaire. A team of two AI roles does the work: a postdoc reviews or drafts, and a faculty reviewer checks that work and can send it back once. Each role loads skills written from survey methodology, the tool checks every reply, and every output is labelled a first draft or an expert-review appraisal, not a pretest. |
| [`Surv_ExpeRt`](SurvAI/) | One chat for survey work. It answers survey methodology questions from a library, with formulas and R code, and it returns means and proportions from a survey file with a margin of error that respects the sample design. A team of AI roles proposes the design, a reviewer checks it, and nothing that can change a result is used until the analyst approves it. The folder is `SurvAI/`. |

A related tool lives in a repository of its own: [`chaRt`](https://github.com/klinares/chaRt) turns one data file into publishable charts and a dashboard page. Its data are general, not survey microdata.


## Running an app

From the repository root:

```r
shiny::runApp("svysegment")
```

Each app's README lists the packages it needs.

## Publishing an app to Posit Connect

```r
rsconnect::deployApp("svysegment", appName = "svysegment")
```

Publish the app's folder, not the repository root. Each app folder has its own
`.rscignore` for files that should not be uploaded. The `rsconnect/` folder
that publishing creates inside an app folder is ignored by git.

## Repository layout

```
DrSvyR/
  README.md        this file
  .gitignore       shared by every app
  images/          the repository's own images (this README)
  svysegment/      one app: app.R, R/, www/, data/, README.md
  svymeasurement/  one app: app.R, R/, www/, data/, README.md
  QuestionR/       one app: app.R, R/, www/ (reflexes/, logo/), tests/ (home only), README.md
  SurvAI/          one app, Surv_ExpeRt: app.R, R/, www/ (roles/, skills/, pipeline/), build/, tests/, README.md
  store/           not an app: the survey methodology library the tools read, and how it is rebuilt
  template/        not an app to publish: the starting point for a new one, and the files every tool shares
  home/            the landing page that leads to the tools
  planning/        notes and briefs
```

## Adding an app

Give it its own top-level folder with an `app.R` (or `ui.R` and `server.R`), its
own README, and its own `.rscignore`. If it ships a demonstration data file,
let that one file back in through `.gitignore` the way `svysegment` does;
every other survey file stays out.
