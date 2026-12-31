# Survey data repository migration briefing

Dec 30, 2026 · Kevin

## Summary

We propose moving our survey data and its technical files into one described repository that staff, Shiny apps and AI agents all read from. Each study gets a machine-readable data dictionary that records what the data means and is checked against the data on every release.

- **The model is proven.** The structure follows the LAPOP data directory at Vanderbilt: a catalogue of studies, each with the same set of files.
- **The dictionary is the new piece.** It gives a reviewed record of every change and lets an AI assistant read what a variable means before it answers.
- **AI is the main opportunity.** Surv\_AI, our survey assistant in development, can then work from a named study with a recorded sample design, where today it works from an uploaded file and an inferred one.
- **The first step is small.** One pilot study goes through the whole pipeline before anything else moves.

**Decision requested:** approval to run the inventory and a one-study pilot, and a named owner for the repository.

## Why a repository

Survey data is only as useful as its documentation, and software can use neither unless both sit in a known place in a known form. A repository fixes four problems that grow with every new study and every new app.

| Without a repository | With one |
| --- | --- |
| Each app and analysis keeps its own copy of the data and its own reading of the codebook | Every app reads the same described copy |
| Questionnaires, codebooks and technical reports are PDF or Word files that software cannot search reliably | Documents are stored as text and indexed by study |
| A change between releases is known only to whoever made it | Every change is a dated, reviewed entry |
| An AI assistant has no trustworthy account of what a variable means, so it guesses | The assistant reads the dictionary before it answers |

The first roadmap step is an inventory of our studies, their formats and where they are stored today. This briefing does not assume that picture; the inventory supplies it.

## The proposed repository

The repository is a catalogue of studies, each with the same set of described files, reached through one access layer. The model follows the [LAPOP data directory](https://www.vanderbilt.edu/center-for-global-democracy/data/directory/) at Vanderbilt, which organizes two decades of AmericasBarometer surveys this way.

**One described repository serves every app and agent**

```mermaid
flowchart TB
  A["Survey data files"] --> R
  B["Questionnaires and codebooks"] --> R
  C["Technical documents"] -->|"convert, describe, validate"| R
  subgraph R["Survey data repository: one folder per study"]
    direction LR
    R1["Catalogue<br/>Studies, files and variables, searchable"]
    R2["Data<br/>Parquet files, one version per release"]
    R3["data-dict.yaml<br/>Meaning, codes, rules and data version"]
    R4["Documents<br/>Questionnaires and reports as text"]
  end
  R --> L["Access layer<br/>One set of functions for every app and agent; access rules enforced here"]
  L --> U1["Shiny apps<br/>Browse, chart and download"]
  L --> U2["Surv_AI agents<br/>Search documents, run estimates"]
  L --> U3["Desktop AI assistants<br/>Read the dictionary, query data"]
  style R3 fill:#1C7C7D,color:#ffffff
```

Everything a study needs sits in one folder, the dictionary (highlighted) is what makes it readable by software, and every app and agent enters through the same door.

What we keep from LAPOP:

- **One record per study**, with a stable identifier used in links, citations and code.
- **A fixed set of files per study**: data, questionnaire, technical document, codebook and change log.
- **Merged files as studies of their own**, flagged as merged.
- **Search by a few plain fields**: title, year, program and notes.
- **Access terms and a citation format** stated once and attached to every study.

What we add, because LAPOP is built for people browsing a web page:

- **Predictable file locations**, so software can find a file from the catalogue without scraping a page.
- **Variable-level records**, so a question can be found across studies without opening a PDF codebook.
- **Documents stored as text**, so an AI agent can search questionnaires and technical reports.
- **A validated dictionary per study**, so what the documentation says and what the data holds cannot drift apart.

## The data dictionary: one file that describes each study

Every study in the repository carries a `data-dict.yaml` file that states what the data contains, and a validator checks that the data matches it. The format is the [data-dict specification](https://github.com/tidyverse/data-dict) from the tidyverse team. It is plain text, built to be written and read by both people and AI agents, and works across R, Python and SQL.

| What we need to know about a study | Where the dictionary records it |
| --- | --- |
| Which tables exist and what each holds | `tables`, each with a label and description |
| What each variable means | `columns`: label, description, type, units |
| Response codes and their labels | `values`, for example `{1: Yes, 2: No}` |
| Plausible values | `range` and `examples` |
| How tables join | `relationships`, with the join and its cardinality |
| Shared terms | `glossary` |
| Standard estimates and filters | `definitions`: named expressions in SQL, R or Python |
| Which release of the data this is | `version`: a number, a date or a hash |
| Variables that must not be shown | `display: restricted` on the column |
| Where the data came from | `origin`: a link to the code that produced it |

**A record of what changed.** The dictionary is a text file kept in version control, so every change to a variable, label or code is a dated, attributed, reviewable difference. The specification itself records only the data version, not a history. The history comes from version control plus a short change log per study, as LAPOP publishes.

**A contract, not a description.** The validator runs three checks: the file follows the specification, the columns and types match the data, and the data obeys the stated rules. It also renders the dictionary as a self-contained website, which gives staff a browsable codebook at no extra cost.

**How an AI assistant uses it.** An assistant running on a staff member’s machine reads the dictionary first to learn what exists, then queries only the tables and columns it needs. The specification is written with this in mind: it asks for example values because they help a language model understand a column, and the `restricted` flag steers agents away from showing sensitive values. The tool also ships two ready-made agent skills, one for reading a dictionary and one for drafting it.

**Limits to plan around.** The specification is at version 0.1.0 and its authors expect breaking changes before 1.0. The validator checks Parquet files only; database tables and Posit Connect pins are planned but not available. The repository therefore stores data as Parquet.

## Impact

The repository changes daily work for four groups, and the gain in each case is that the data and its meaning arrive together.

| Group | What changes | Benefit |
| --- | --- | --- |
| Analysts | Find a study, its questionnaire and its variables in one search | Less time locating files and decoding variables |
| Analysts | Load data with labels, codes and design already attached | Fewer design and coding errors in estimates |
| Shiny app developers | Read from the access layer, not from private copies | New apps start from the catalogue; no data handling per app |
| Data stewards | Change a study through a reviewed edit to its dictionary | A full history of what changed, when and by whom |
| Management | Access is granted by role and logged in one place | A clear answer to who can see which study |
| The organization | Documentation is checked against the data on every release | Published figures can be traced to a data version |

## Opportunities for AI agents: Surv\_AI

The repository turns Surv\_AI from an assistant that works on whatever file an analyst uploads into one that knows our studies. Surv\_AI is an AI assistant for survey work, in development, with two jobs:

- **Questions.** It answers survey methodology questions from a library of 473 documents and about 10,200 passages, with formulas and code.
- **Estimates.** It produces means and proportions with design-based margins of error. One AI role drafts the sample design, a second reviews it, the analyst approves it, and verified statistical code computes every number. The AI model never computes a figure.

**The agent looks things up in the repository and does not guess**

```mermaid
flowchart TB
  S1["Analyst asks<br/>Question or estimate"] --> S2["Agent looks it up<br/>From the repository"]
  S2 --> S3["Analyst approves<br/>The design, before use"] --> S4["Answer returned<br/>Computed, with sources"]
  S2 <-->|"reads only what it needs"| R
  subgraph R["Survey data repository"]
    direction LR
    R1["Catalogue<br/>Which study and release holds the answer"]
    R2["Dictionary<br/>Variables, codes, weights and sample design"]
    R3["Documents<br/>Question wording, fieldwork and methods"]
  end
```

The agent retrieves the study, its dictionary and its documents on request and reads only the parts the question needs. This is retrieval led by the agent, not a fixed search run before every answer.

**Why the repository matters most for estimates.** Today an analyst uploads a data file each session and the tool infers the weight, strata and cluster variables from the file. When no technical report is supplied, the design is marked as assumed. In development tests with 21 deliberately wrong designs, the checks caught 19 when documented counts and published figures were supplied. When neither was available, 13 went undetected. A repository that records the design, the counts and the published figures for every study gives those checks what they need every time.

| Opportunity | What makes it possible |
| --- | --- |
| Estimates from a named study, with no upload | Catalogue and Parquet data |
| Sample design read from the record, not inferred | Design variables recorded per study |
| Answers that cite our own questionnaires and technical reports | Documents stored as text, by study |
| Finding a question across studies and years | Variable-level records |
| The same answer for every analyst | A data version on every study |
| Assistants on analysts’ own machines | A plain-text dictionary any assistant can read |
| Document search that runs in house | The embedding models we already have at work |

**Where Surv\_AI stands.** The tool already contains code that reads and writes `data-dict.yaml`; it is not yet connected to the app. Surv\_AI has not yet run on Posit Connect or against our work AI service. The pilot study is where both are tested.

## Access and governance

Staff and the tools they use need read access to the repository, and that access is granted by role and enforced in one place. The access layer applies the rules, so no app or assistant carries its own.

| Who | Access | How |
| --- | --- | --- |
| Data stewards | Add and change studies | Changes go through review before release |
| Analysts | Read the studies their role allows | Their own account, from R, Python or SQL |
| Desktop AI assistants | The same as the analyst running them, no more | The analyst’s account |
| Shiny apps | Read the studies the app is approved for | A service account per app |
| Surv\_AI agents | Read the studies and documents the tool is approved for | A service account for the tool |

Three rules apply to AI use:

- **An assistant never sees more than its user.** It reads through the user’s own account.
- **Sensitive variables are marked in the dictionary.** The `restricted` flag keeps them out of default displays. The specification’s authors state that this steers agents but cannot guarantee protection, so sensitive columns are also withheld at the access layer.
- **What may be sent to an outside AI model is a policy decision.** The dictionary and documents describe the data; respondent-level records are a separate question that management and the data owners settle before go-live.

## Migration roadmap

The migration runs in four phases, and each phase ends at a gate that must be met before the next begins.

**A one-study pilot proves the approach before the full migration**

```mermaid
flowchart LR
  P1["1 Inventory<br/>List studies, formats, owners and access rules"] -->|"Gate: scope and pilot study agreed"| P2["2 Pilot<br/>One study end to end: data, dictionary, documents, checks"]
  P2 -->|"Gate: validator passes and Surv_AI reads it"| P3["3 Access<br/>Access layer, roles and catalogue; first app connected"]
  P3 -->|"Gate: one app live on the repository"| P4["4 Migrate<br/>Remaining studies in batches, variables linked across years"]
  P4 --> G["Gate: all studies validated"]
```

The pilot is the proof point: one study goes through the whole pipeline and both the validator and Surv\_AI must accept it. Durations are set after the inventory, when the number of studies and their condition are known.

What the work needs:

- **A data steward** who owns the dictionaries and approves changes.
- **A home for the files** that staff accounts and service accounts can both reach.
- **IT support** for roles and service accounts.
- **Developer time** for the conversion pipeline, the access layer and the first app.

## Risks and open questions

The main risk is building on a specification that is still young; the plan limits that exposure by keeping the data in a standard format that does not depend on it.

| Risk | Response |
| --- | --- |
| The data-dict specification is at version 0.1.0 and will change | Pin the version per dictionary. The data stays in Parquet and the dictionary is plain text, so neither is lost if the tool changes |
| The validator checks Parquet only | Store data as Parquet; keep the original files as the archive copy |
| The specification has no field for sample design (weight, strata, cluster, replicate weights) | Record design in a small companion file per study until the specification covers it |
| The `restricted` flag steers AI agents but does not guarantee protection | Withhold sensitive columns at the access layer as well |
| Respondent-level data could reach an outside AI model | Settle the policy before go-live; the default is that only the dictionary and documents are sent |
| Linking the same question across years takes expert judgment | Do it in batches after the pilot, most-used studies first |
| Surv\_AI is unproven on our work platform | Make it a pilot gate |

Open questions for management:

- [ ] Where will the repository be hosted, and who owns it?
- [ ] Who is the data steward?
- [ ] Which study is the pilot?
- [ ] What may be sent to an outside AI model?
- [ ] Is there an access tier beyond staff, as LAPOP has for the public and subscribers?

## For developers: back end

The back end is files in a fixed layout, a build pipeline that validates them, and one small package that every consumer calls. No new service is required to start.

**Layout.** One folder per study, named by its stable identifier.

```text
repository/
  catalogue/
    studies.parquet       one row per study
    files.parquet         one row per file
    variables.parquet     one row per variable per study
  studies/
    <study_id>/
      data-dict.yaml      the dictionary
      design.yaml         weight, strata, cluster, counts, published figures
      data/               Parquet files named in the dictionary
      documents/          questionnaire, technical report, codebook as markdown
      original/           source files as received
      CHANGELOG.md
```

**Dictionary.** An illustrative study, following the [specification](https://github.com/tidyverse/data-dict). Paths are relative to the dictionary file.

```yaml
$version: 0.1.0
name: household_survey_2025
label: Household Survey 2025
version:
  number: 1.2.0
tables:
  - name: respondents
    description: One row per completed interview.
    source:
      parquet: data/respondents.parquet
    columns:
      - name: resp_id
        type: number(id)
        constraints: [primary_key]
      - name: q12
        label: Trust in local government
        description: "How much do you trust your local government?"
        type: enum
        values: {1: Not at all, 2: A little, 3: Somewhat, 4: A lot}
      - name: wt_final
        label: Final analysis weight
        type: number
        range: [0.21, 6.84]
      - name: birth_date
        type: date
        display: restricted
```

**Pipeline.** Each step is a script; steps 5 and 6 run on every change.

1. Read the source file with its labels and value labels.
2. Write Parquet.
3. Draft the dictionary with `data-dict draft`.
4. The steward completes labels, question wording, examples and restricted flags.
5. Run `data-dict validate-spec`, `validate-meta` and `validate-data`. A failure blocks the release.
6. Render the dictionary site with `data-dict render-spec`.
7. Convert documents to markdown, split into passages and embed them.
8. Rebuild the three catalogue tables from the dictionaries.
9. Set the data version, add a change log entry and tag the release.

**Access layer.** One R package; a Python twin follows the same names if needed.

| Function | Returns |
| --- | --- |
| `search_studies(text, year, program)` | Matching rows of the studies table |
| `get_study(study_id)` | The study record, its files and citation |
| `search_variables(text, study_id)` | Variables whose label or wording matches |
| `get_dictionary(study_id)` | The parsed dictionary |
| `get_design(study_id)` | Weight, strata and cluster variables, counts, published figures |
| `search_documents(text, study_id)` | Passages with study, document and page |
| `load_data(study_id, columns)` | The requested columns, restricted ones withheld by role |

The same functions are registered as tools for the agents, so an app and an agent get identical answers.

**Rules to hold to.**

- **The catalogue is generated, never edited.** The dictionaries are the source of truth.
- **Do not put estimates in the dictionary’s `definitions`.** A plain SQL mean ignores the sample design. Surv\_AI refuses dictionaries that define metrics for this reason. Estimates run through the design-aware code.
- **Record replicate weights in `design.yaml`.** Surv\_AI currently supports linearization only and declines replicate-weight designs.
- **One embedding model at build and at query time.** The Surv\_AI library uses `intfloat/e5-large-v2` (1,024 dimensions). A mismatch falls back to keyword search without an error, so the access layer checks the dimension on load.
- **Pin the specification version** in every dictionary and upgrade all studies together.

## For developers: front end

Front-end code never opens a data file; it calls the access layer and draws what comes back. That one rule keeps every app consistent and keeps access control out of app code.

**Screens to build once and reuse.** These follow the LAPOP directory, which users in our field already know.

| Screen | What it shows | Call |
| --- | --- | --- |
| Catalogue search | A text box plus filters for year and program, and a merged-only switch | `search_studies()` |
| Study card | Title, years, type, version, citation and a copyable link | `get_study()` |
| Study tabs | Dataset on one tab; questionnaire, technical report, codebook and change log on another | `get_study()` |
| Variable search | Label, question wording and response codes, across studies | `search_variables()` |
| Codebook | The rendered dictionary site, embedded or linked | Static page from the build |
| Assistant | A chat panel whose answers cite the study, document and page | Agent tools over the same functions |

**Conventions.**

- **Use the stable study identifier in every link and bookmark**, so a link survives a new release.
- **Show the data version beside every figure and download.** A user must be able to say which release a number came from.
- **Take labels from the dictionary.** Never hard-code a variable label or response code in an app.
- **Never display a restricted column.** The access layer withholds it; the app must not offer it in a selector either.
- **Show the citation with every export**, in the format set for the study.
- **Say what the assistant read.** List the sources under each answer, and show the approved design before any estimate.
- **Handle a missing piece plainly.** If a study has no technical report or no design record, say so on the card.

**For Shiny specifically.** The catalogue tables are small enough to load at start-up; data columns are requested on demand through `load_data()`. Apps deployed to Posit Connect read with their own service account, so an app shows only the studies it is approved for.
