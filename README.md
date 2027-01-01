# DrSvyR

<img src="images/drsvyr.jpeg" alt="DrSvyR" width="300">

**Website: [klinares.github.io/DrSvyR](https://klinares.github.io/DrSvyR/)**

A suite of Shiny apps for analysing complex survey data, with the survey
methodology library their skills are written from and the engine they share.
Each app is a self-contained folder that runs on its own and publishes to
Posit Connect on its own.

What they share is a standard: every margin of error comes from how the sample
was actually drawn (strata, clusters and weights), not from a simple-random-
sampling default. Respondent data never enters this repository, and nothing an
app computes is presented as a decision the analyst did not make.

## Apps

| App | What it does |
|---|---|
| [`svysegment`](tools/svysegment/) | Finds respondent types in a battery of survey questions with a weighted latent class model, and compares them across groups with design-based intervals. |
| [`svymeasurement`](tools/svymeasurement/) | Checks what a battery of survey questions measures and how well, with a weighted confirmatory factor analysis, and compares groups on it with design-based intervals. |
| [`QuestionR`](tools/QuestionR/) | Helps a public opinion analyst draft survey items and review a questionnaire. A team of two AI roles does the work: a postdoc reviews or drafts, and a faculty reviewer checks that work and can send it back once. Each role loads skills written from survey methodology, the app checks every reply, and every output is labelled a first draft or an expert-review appraisal, not a pretest. |
| [`Surv_ExpeRt`](tools/SurvAI/) | One chat for survey work. It answers survey methodology questions from a library, with formulas and R code, and it returns means and proportions from a survey file with a margin of error that respects the sample design. A team of AI roles proposes the design, a reviewer checks it, and nothing that can change a result is used until the analyst approves it. The folder is `tools/SurvAI/`. |

A related app lives in a repository of its own: [`chaRt`](https://github.com/klinares/chaRt) turns one data file into publishable charts and a dashboard page. Its data are general, not survey microdata.

## How the suite fits together

| Part | Where | What it is |
|---|---|---|
| Library | `store/` | Survey methodology as text: methods, formulas and worked R examples, catalogued so they can be searched. It does three jobs: it is the knowledge the office shares, analysts ask it about a topic through Surv_ExpeRt, and the skills are written from its materials. |
| Skills | `www/skills/` in `tools/QuestionR/` and `tools/SurvAI/` | Short written methods, one task each. A role loads the ones its task needs. `svysegment` and `svymeasurement` carry theirs as reflex files in `www/reflexes/`. |
| Roles | `www/roles/`, and `www/reflexes/interviewer.md` in every app | The AI assistants inside an app, each with a narrow written job: an interviewer fills the fields, a postdoc does the first pass, a faculty reviewer checks it. |
| Engine | `template/` | The code every app shares: the pages, the chat, the fields, the model calls, the report and the contract test. It runs each step in a fixed order, checks what a model returns and holds every decision for the analyst's Approve. |
| Apps | `tools/` | What an analyst opens. Each holds its own copy of the engine and its own skills, because Posit Connect publishes one folder. |

Each app computes its own numbers in R. No model writes an estimate.

## The library

`store/` holds 473 documents as checked text (`markdown/`) with their catalog (`catalog/`): about
10,000 passages, 4,200 formulas and 5,100 code examples. One command builds the searchable store from
them, with no model and no key:

```
cd store
Rscript --no-init-file build/make.R
```

[`store/BUILD.md`](store/BUILD.md) gives the whole build as step-by-step instructions for Claude Code on
another machine: what to copy over, what each step should print, and how to hand the store to
Surv_ExpeRt. [`store/README.md`](store/README.md) has the measured search scores and what is not known.

## Building on another machine

In this order: the library, then the tools. [`store/BUILD.md`](store/BUILD.md) builds and tests the
library and gives it to Surv_ExpeRt. [`tools/BUILD.md`](tools/BUILD.md) then tests each tool, points
it at the office's endpoint, rehearses it and publishes it. Both are written as instructions for
Claude Code, and neither makes a paid call before a model and a cap are named.

## Running an app

From the repository root:

```r
shiny::runApp("tools/svysegment")
```

Each app's README says how to run it; where it lists no packages, the `library()` calls in its `app.R` name them.

## Publishing an app to Posit Connect

```r
rsconnect::deployApp("tools/svysegment", appName = "svysegment")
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
  tools/           the apps, one folder each
    svysegment/      app.R, R/, www/, data/, tests/, manager/, README.md
    svymeasurement/  app.R, R/, www/, data/, tests/, manager/, README.md
    QuestionR/       app.R, R/, www/ (roles/, skills/, reflexes/), tests/ (home only), README.md
    SurvAI/          Surv_ExpeRt: app.R, R/, www/ (roles/, skills/, pipeline/), build/, tests/, README.md
  store/           not an app: the survey methodology library, and how it is rebuilt (BUILD.md)
  template/        not an app to publish: the engine every app shares, and the starting point for a new one
  home/            the landing page that leads to the apps
  planning/        the survey data repository pitch and one test to run at work (earlier plans are in git history)
```

## Adding an app

Start from `template/`, which is a small working app, write the new app's
skills from the library in `store/`, and use a finished app such as
`tools/svysegment/` as the example.

Give it its own folder under `tools/` with an `app.R` (or `ui.R` and `server.R`), its
own README, and its own `.rscignore`. If it ships a demonstration data file,
let that one file back in through `.gitignore` the way `svysegment` does;
every other survey file stays out.
