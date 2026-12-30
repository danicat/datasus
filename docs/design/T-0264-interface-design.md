# Design Proposal: Modern R Interface for Brazilian Public Health Data (T-0264)

**Target distribution:** GitHub and r-universe (`danicat.r-universe.dev`)  
**Scope:** Ground-up redesign covering SIM (mortality), SIH (hospital admissions), SINASC (live births), CNES (health facilities), and SIA (outpatient care), built on `read.dbc (>= 1.2.0)` and ready for the planned public mirror (HEA-0002).

---

## 1. Verdict and Decisions Needed

**Recommendation:** Rebuild the package under an internationally recognizable, CRAN-safe name (`brazilhealth`, proposed) with **7 exported functions** organized into two layers, zero global state, and only three non-base `Imports` (`read.dbc`, `curl`, `tibble`):

- **Layer 1 (Distribution):** `bh_fetch()` downloads raw `.dbc` files in binary mode via `curl` (or resolves them from a local directory), stores them in an explicit `cache_dir`, and returns a provenance tibble (`system`, `dataset`, `year`, `month`, `state`, `path`, `source`) that callers can pass straight to `read.dbc::read.dbc()`.
- **Layer 2 (Harmonization):** Five English-first domain loaders (`bh_mortality()`, `bh_births()`, `bh_hospitalizations()`, `bh_facilities()`, `bh_outpatient()`) call `bh_fetch()` under the hood and harmonize columns across years using declarative schema tables, paired with `bh_dictionary()` for system discovery and bilingual codebooks.
- **Public Mirror (HEA-0002):** Pointing the package at the future public mirror requires no special backend class or manifest parser in v1. The mirror simply serves raw `.dbc` files over `https://` using the same relative path layout as DATASUS FTP, so switching to it is a one-string `source` change.

Approve or adjust these decisions before implementation starts:

| # | Decision | Recommendation | Alternatives |
| :--- | :--- | :--- | :--- |
| 1 | **Package name** | `brazilhealth` (all lowercase, recognizable worldwide, free on CRAN) | `pubhealthbr`, `epidemiobr`, or `susdata` |
| 2 | **Function prefix** | Short prefix `bh_*()` for collision-free tab-completion across all 7 exports | Verb-first loaders (`fetch_dbc()`, `read_mortality()`) |
| 3 | **Public mirror egress** | Apply for Google Cloud Public Datasets Program, or serve public reads from Cloudflare R2 ($0 egress) | Direct public GCS with budget caps, or Requester Pays |
| 4 | **Default language** | `lang = "en"` by default, with `lang = "pt"` preserving original DATASUS column names | `lang = "pt"` by default |
| 5 | **License** | Harmonize all files on `GPL-3` (matching `DESCRIPTION` and `LICENSE`) or switch to `MIT` | Keep current mixed headers (`R/datasus.R` says AGPL-3; others say GPL-3) |

---

## 2. Why Redesign Now

The existing `datasus` 0.1 codebase (2016) cannot cleanly support five health systems or international researchers:

- **Global mutable state:** `datasus.init()` writes `datasus.env <<- new.env()` into the global environment and requires an upfront call before any function works.
- **Broken and deprecated patterns:** `territory.load()` calls `require(dplyr)` and the deprecated `tbl_df()`. `sim.load()` uses `rbind()`, which fails when DATASUS adds or reorders columns across years, and drops unmapped columns via a hardcoded `setdiff()` workaround.
- **Incomplete coverage:** Only SIM is implemented; `cnes.lt()` is an empty stub; SIH, SINASC, and SIA do not exist.
- **FTP fragility:** Plain `download.file()` against `ftp://ftp.datasus.gov.br` has no retries, no atomic writes, and routinely times out from outside Brazil.
- **CRAN name collision:** A separate package named `datasus` (maintained by Renato Prado Siqueira) is already published on CRAN.

### Positioning in the R Ecosystem

| Package | Distribution | Primary Focus | Gap for International Researchers |
| :--- | :--- | :--- | :--- |
| **`datasus` (CRAN)** | CRAN | TabNet / OpenDataSUS web scraping | Collides with our repo name; Portuguese-oriented |
| **`microdatasus`** | CRAN / GitHub | Raw `.dbc` download and Portuguese labelling | Portuguese column names and labels; FTP-bound; monolithic `process_*()` functions |
| **`healthbR`** | CRAN | Broad wrapper across DATASUS, IBGE, and surveys | General Brazilian focus; not built around English-first codebooks or the HEA-0002 mirror |
| **This redesign (`brazilhealth`)** | GitHub + r-universe | Core 5 SUS microdata systems on hardened `read.dbc` | Reliable binary distribution (Layer 1), English-first tidyverse loaders with bilingual codebooks (Layer 2), and URL-based mirror support |

---

## 3. Package Name, R Conventions, and CRAN Collision Strategy

CRAN already hosts `datasus`. Shipping a different package named `datasus` on GitHub and r-universe creates four hazards: `install.packages("datasus")` installs the wrong package without custom `repos` ordering, lockfile tools (`renv`, `pak`) can overwrite it from CRAN, users cannot install both packages side by side, and CRAN submission is permanently blocked.

### R Package Naming Rules

- **Hard R rule** (*Writing R Extensions*): Package names may contain only ASCII letters, digits, and dots (`.`), must have at least two characters, start with a letter, and not end in a dot. Underscores (`_`) and hyphens (`-`) are illegal.
- **Modern R convention:** All lowercase letters with no separators (`brazilhealth`, `pubhealthbr`). Dots are legal (as in `read.dbc`) but discouraged for new packages because they resemble S3 methods. CRAN also enforces case-insensitive uniqueness, so `healthbr` collides with CRAN's `healthbR`.

### Candidate Name Evaluation

Outside Brazil and Latin American health-policy circles, "SUS" is unfamiliar and does not match international search terms ("Brazil health data R", "Brazilian mortality data R"). All candidates below were checked against active CRAN packages and the CRAN Archive:

| Candidate | CRAN Status | Strengths | Tradeoffs |
| :--- | :--- | :--- | :--- |
| **`brazilhealth` (Recommended)** | Free | Immediately clear worldwide; natural search terms; all lowercase | 12 characters; distinct from CRAN's `healthbR` |
| **`pubhealthbr`** | Free | Short (11 chars); signals public health + Brazil | Abbreviated; trailing `br` is less obvious than `brazil` |
| **`epidemiobr`** | Free | Concise (10 chars); resonates with epidemiologists | Narrower than scope (CNES facilities and SIA billing go beyond epidemiology) |
| **`susdata` / `brsus`** | Free | Familiar to Brazilian health researchers | Relies on knowing the "SUS" acronym |

**Recommendation:** Adopt **`brazilhealth`** (with `pubhealthbr` as runner-up). The GitHub repository can stay `danicat/datasus` with `Package: brazilhealth` in `DESCRIPTION`, or be renamed to `danicat/brazilhealth` using GitHub's automatic redirect.

```r
install.packages("brazilhealth", repos = c(
  "https://danicat.r-universe.dev",
  "https://cloud.r-project.org"
))
```

---

## 4. Target Datasets and Phased Scope

The package covers the five core SUS microdata systems:

| System | Domain | Granularity | Primary Sub-datasets | Key Quirks to Handle |
| :--- | :--- | :--- | :--- | :--- |
| **SIM** | Mortality | Annual, by state (`DO`) or national (`DOFET`, `DOINF`, `DOMAT`, `DOEXT`) | `general` (`DO`), `fetal` (`DOFET`), `infant` (`DOINF`), `maternal` (`DOMAT`), `external` (`DOEXT`) | ICD-9 (`DOR*`, pre-1996) vs. ICD-10 (`DO*`, 1996+); `DOEXT`/`DOINF`/`DOMAT` live under `DOFET/` on FTP; encoded 3-digit `IDADE` field |
| **SINASC** | Live births | Annual, by state | `births` (`DN`) | Schema expansion in 2006 and 2011; `DNR*` naming before 1996 |
| **SIH** | Hospital admissions | Monthly, by state | `admissions` (`RD`), `services` (`SP`), `rejected` (`ER`) | High file volume (27 states x 12 months = 324 files/year); ICD-10 primary/secondary diagnosis codes |
| **CNES** | Health facilities | Monthly, by state | `establishments` (`ST`), `beds` (`LT`), `equipment` (`EQ`), `practitioners` (`PF`), `services` (`SR`) | 13 sub-tables under `200508_/Dados/`; monthly snapshots from Aug 2005 onward |
| **SIA** | Outpatient care | Monthly, by state | `production` (`PA`), `individual` (`BI`), `chemotherapy` (`AQ`), `radiotherapy` (`AR`), `medications` (`AM`) | Largest files in DATASUS (SP/MG `PA` files can exceed hundreds of MB uncompressed); benefits most from HTTPS mirror downloads |

### Phased Delivery

- **Phase 1 (v0.2.0 — Core Fetcher & Annual Systems):** `bh_fetch()`, declarative schema engine, `bh_mortality()` (SIM), `bh_births()` (SINASC), `bh_dictionary()`, offline test suite, and r-universe publication.
- **Phase 2 (v0.3.0 — Monthly Hospital & Facility Systems):** `bh_hospitalizations()` (SIH) and `bh_facilities()` (CNES).
- **Phase 3 (v1.0.0 — Outpatient System & Public Mirror Default):** `bh_outpatient()` (SIA), switching the default `source` URL once HEA-0002 is live, Zenodo DOI, and English-first vignettes.

---

## 5. Proposed R Interface (7 Exported Functions)

A syntax-checked mockup of all signatures, validation helpers, and example workflows is included in [api-mockup.R](api-mockup.R).

### Why Two Layers and a Short Prefix

Separating **distribution (`bh_fetch()`)** from **harmonization (domain loaders)** solves two distinct problems without tangling them:

1. **Reliable raw files:** The most common `read.dbc` bug report is file corruption from Windows text-mode downloads or FTP timeouts. `bh_fetch()` fixes binary downloads and caching cleanly while returning untouched `.dbc` paths for researchers who want raw Ministry of Health files.
2. **Tidy international access:** The five domain loaders sit directly on top of `bh_fetch()`, translating Portuguese column names, decoding composite codes, and aligning schemas across years without hiding the underlying files.

Because R attaches package exports into a flat namespace via `library(brazilhealth)`, the short `bh_*()` prefix prevents collisions with base R and makes all 7 functions discoverable by tab-completion. Switching to verb-first names (`fetch_dbc()`, `read_mortality()`) is a mechanical rename if Daniela prefers that style.

### Explicit Configuration, Zero Session Setters

Every data function accepts the same four explicit arguments instead of session-mutating setter functions or a multi-mode cache matrix:

- **`source`** (single string): an `https://` URL (such as the HEA-0002 mirror or a lab server), an `ftp://` URL, or a local/NFS directory path. Defaults to `getOption("brazilhealth.source")`, then `BRAZILHEALTH_SOURCE`, then `ftp://ftp.datasus.gov.br/dissemin/publicos` (switched to the HEA-0002 `https://` URL once live).
- **`cache_dir`** (single string): writable directory for cached `.dbc` files. Defaults to `getOption("brazilhealth.cache_dir")`, then `BRAZILHEALTH_CACHE_DIR`, then `tools::R_user_dir("brazilhealth", "cache")`. Pointing `cache_dir` at a Dropbox, Google Drive, or external SSD folder creates a durable personal archive with no duplicate copies. Users clear cached files with standard `unlink()`.
- **`refresh = FALSE`**: when `TRUE`, re-downloads from a remote `source` and overwrites the cached `.dbc` file (useful when DATASUS replaces a recent provisional year with consolidated data).
- **`offline = FALSE`**: when `TRUE`, performs zero network I/O. Reads only from `cache_dir` (or a local `source` directory) and fails fast with the exact command needed to fetch missing files. Passing `refresh = TRUE` alongside `offline = TRUE` errors immediately.

### Exported Function Surface

#### 1. Layer 1: Raw File Fetcher

```r
bh_fetch(system = c("sim", "sinasc", "sih", "cnes", "sia"),
         years, months = NULL, states = "all", dataset = NULL,
         source = bh_default_source(), cache_dir = bh_default_cache_dir(),
         refresh = FALSE, offline = FALSE)
```

- Resolves each requested file against `cache_dir` (or directly in place when `source` is a local/NFS directory path) and downloads missing remote files via `curl::curl_download()` in binary mode to `<dest>.tmp` with retries, `.dbc`/`.DBC` case fallback on FTP, non-zero size check, and atomic rename to `<dest>`.
- Writes **no sidecar files** (`.dbc.meta.json`) and performs **no per-hit SHA-256 hashing**. Returns a plain provenance tibble with columns `system`, `dataset`, `year`, `month`, `state`, `path`, and `source` (one row per resolved `.dbc` file). Researchers who want cryptographic checksums for a Methods section can hash `files$path` on demand (for example, with `tools::md5sum(files$path)` or `openssl::sha256(file(p))`).
- For national SIM sub-datasets (`fetal`, `infant`, `maternal`, `external`), DATASUS publishes national files (`DOFET`, `DOINF`, `DOMAT`, `DOEXT`) rather than per-state files. `bh_fetch()` fetches the national file once (`state = "BR"`) and warns if a caller explicitly passes a subset of `states`.

#### 2. Layer 2: Five Domain Loaders

The package exports the five domain loaders and keeps the shared `.bh_load()` dispatcher internal so users do not face two overlapping ways to load the same table.

```r
bh_mortality(years, states = "all",
             type = c("general", "fetal", "infant", "maternal", "external"),
             lang = c("en", "pt"),
             source = bh_default_source(), cache_dir = bh_default_cache_dir(),
             refresh = FALSE, offline = FALSE)

bh_births(years, states = "all",
          lang = c("en", "pt"),
          source = bh_default_source(), cache_dir = bh_default_cache_dir(),
          refresh = FALSE, offline = FALSE)

bh_hospitalizations(years, months = 1:12, states = "all",
                    type = c("admissions", "services", "rejected"),
                    lang = c("en", "pt"),
                    source = bh_default_source(), cache_dir = bh_default_cache_dir(),
                    refresh = FALSE, offline = FALSE)

bh_facilities(years, months = 1:12, states = "all",
              type = c("establishments", "beds", "equipment", "practitioners", "services"),
              lang = c("en", "pt"),
              source = bh_default_source(), cache_dir = bh_default_cache_dir(),
              refresh = FALSE, offline = FALSE)

bh_outpatient(years, months = 1:12, states = "all",
              type = c("production", "individual", "chemotherapy", "radiotherapy", "medications"),
              lang = c("en", "pt"),
              source = bh_default_source(), cache_dir = bh_default_cache_dir(),
              refresh = FALSE, offline = FALSE)
```

- **Normalized `state` column:** Raw DATASUS `.dbc` files contain 6-digit IBGE municipality codes but no 2-letter state abbreviation. Every Layer 2 loader injects a 2-letter `state` column (`"PR"`, `"SC"`, etc.) using an internal 27-row IBGE UF lookup—derived from the partition state for state-partitioned files, and from the 2-digit IBGE prefix of `CODMUNRES` (filtered to `states` when `states != "all"`) for national SIM files.
- **No bundled geographic table exports:** Researchers needing full IBGE municipality or boundary tables can join with `geobr` or official IBGE tables, avoiding stale bundled lookup maintenance.

#### 3. Discovery and Bilingual Codebook

```r
bh_dictionary(system = NULL, dataset = NULL, lang = c("en", "pt"))
```

- When `system = NULL`, returns an overview tibble of all five supported systems, English `type` names, DATASUS file prefixes, granularity, and available year ranges.
- When `system` is provided, returns the searchable variable, alias, valid-year range, and description codebook for that system.

### Deferred Beyond v1

To keep v1 focused and easy to maintain, the following features are explicitly deferred to post-v1 releases:

- **Code-to-label substitution (`label = TRUE`):** v1 returns compact codes documented in `bh_dictionary()`.
- **Column subsetting (`cols`):** v1 reads all columns so no data is silently omitted; users can select columns with base R or `dplyr::select()` after loading.
- **Interactive download prompts:** v1 stays non-interactive and script-friendly.
- **Manifest verification and Tier 2 Parquet readers:** Deferred until the HEA-0002 mirror specification is finalized.

---

## 6. Handling Data Quality and Schema Drift

In the 2016 codebase, multi-year column drift forced ad-hoc `setdiff()` exclusions and fragile `rbind()` calls. The redesign replaces hidden workarounds with declarative, lossless rules:

### 1. Era-Aware Declarative Schema Tables

Each system ships an internal schema table (exposed directly via `bh_dictionary()`) with columns:

`col_en` | `col_pt` | `aliases` | `valid_from` | `valid_to` | `type` | `parser` | `description_en` | `description_pt`

- **Renamed columns across years:** Handled through explicit `aliases` (for example, a pre-1996 column name mapped to the same canonical `col_en`), rather than scattered `if` branches.
- **Columns that appear or disappear:** A small base-R row-binding helper aligns the union of columns across years and fills absent years with typed `NA`. No column is ever silently dropped.
- **Historical empty columns:** Preserved as typed `NA` with `valid_from`/`valid_to` metadata in `bh_dictionary()`.

### 2. Lossless Parsing and Loud Diagnostics

- **No silent data loss:** Every column in the `.dbc` file is preserved. When `lang = "en"`, documented columns are renamed to English `snake_case` and undocumented columns keep their original names. When `lang = "pt"`, all original DATASUS names are kept.
- **Keep raw codes alongside decoded values:** Composite fields such as SIM's 3-digit `IDADE` (`445` = 45 years, `306` = 6 months, `502` = 102 years) produce a numeric `age_years` column *next to* the raw `age_code`, never overwriting the original value.
- **Visible parse warnings:** CP1252/Latin-1 strings are converted to UTF-8 and `ddmmyyyy`/`yyyymmdd` dates are parsed to `Date`. Any unparseable values become `NA` with a concise `warning()` reporting the affected count and file.

---

## 7. Direct URL/Path Resolution and Public Mirror Architecture (HEA-0002)

### Why a Public Mirror Still Matters

A live check from a UK (`GB`) IP address confirmed that anonymous FTP listing (`ftp://ftp.datasus.gov.br/dissemin/publicos/SIM/CID10/DORES/`) and file retrieval (`DOAC2022.dbc`, 330 KB) currently work without a VPN. However, international users and CI runners still hit intermittent geo-throttling, port-21/passive-FTP firewall blocks on university and cloud networks, and server timeouts under load. Running the HEA-0002 sync job from a Brazilian cloud region (`southamerica-east1` in São Paulo) avoids international throttling during upstream sync.

### Direct Resolution Flow (No S3 Backend Layer)

Every fetch uses one direct path: check `cache_dir`, or resolve from the single `source` string via `curl` (`https://`, `http://`, `ftp://`) or the local filesystem.

```mermaid
flowchart LR
    L1["Layer 1: bh_fetch()"] --> S{"Local source path?"}
    S -- Yes --> P["Provenance tibble<br/>(path, state, source)"]
    S -- No --> C{"Cached in cache_dir<br/>and refresh = FALSE?"}
    C -- Hit --> P
    C -- Miss --> O{"offline = TRUE?"}
    O -- Yes --> E["Fail fast with<br/>fetch command"]
    O -- No --> D["curl binary download<br/>to .tmp -> atomic rename"]
    D --> P

    L2["Layer 2: bh_mortality(), etc."] --> L1
    P --> R["Per-file read.dbc::read.dbc()"]
    R --> N["Declarative schema normalizer<br/>UTF-8, types, aliases, state, lang"]
    N --> T["Harmonized tibble"]
```

- **Personal synced archive:** Pass `cache_dir = "~/Dropbox/brazilhealth-cache"` (or set `BRAZILHEALTH_CACHE_DIR` in `.Renviron`).
- **Shared lab or university mirror:** Pass `source = "/mnt/lab/datasus"` (read directly in place, no copying) or `source = "https://data.mylab.edu/brazilhealth"` (or set `BRAZILHEALTH_SOURCE` in `.Renviron`).
- **HEA-0002 public mirror:** Serves raw `.dbc` files over public `https://` using the exact same `<system>/<dataset>/<year>/<file>.dbc` layout, requiring zero mirror-specific client code in v1.

### Public Mirror Cost and Egress Strategy (HEA-0002)

Across the five core systems, the full compressed `.dbc` archive is roughly **410 GiB** (SIM ~6.5 GiB, SINASC ~4 GiB, CNES ~55 GiB, SIH ~87 GiB, SIA ~256 GiB).

Storage is inexpensive; **public internet egress (`$0.08–$0.12/GiB` on GCS after the 100 GiB/month North America free tier) is the real cost risk**:

| Scenario | Storage / mo | Compute / mo | Egress / mo (1 TiB downloaded) | Risk Profile |
| :--- | :--- | :--- | :--- | :--- |
| **All 5 systems raw `.dbc` (~410 GiB) on GCS** | ~$8.20 | ~$1–$2 | ~$80–$120 per TiB | Popular post or CI loop (10 TiB) = $800–$1,200 bill |
| **Google Cloud Public Datasets Program** | **$0** (if approved) | ~$1–$2 | **$0** (hosted by program) | Best native GCP option; requires program approval |
| **GCS sync + Cloudflare R2 public serving (~410 GiB)** | ~$6.15 (R2) | ~$1–$2 | **$0** (R2 has zero egress fees) | Predictable indie-maintainer budget; same model used by `healthbR` |
| **GCS with Requester Pays (~410 GiB)** | ~$8.20 | ~$1–$2 | **$0** (paid by caller) | Breaks anonymous `curl` (every researcher needs a GCP billing project) |

**Recommendation for HEA-0002:**
1. Publish an immutable **Tier 1 raw `.dbc` archive** first (with Object Versioning enabled on the bucket so silent DATASUS updates to provisional years never overwrite history) and run a weekly Cloud Run Job in `southamerica-east1` to sync new or modified files.
2. Apply to the **Google Cloud Public Datasets Program**, or serve public reads from **Cloudflare R2** (`$0` egress) so maintainer costs stay predictable. Avoid Requester Pays for the primary R package endpoint.
3. Keep optional pre-harmonized Parquet views (Tier 2) outside the v1 R package contract. If HEA-0002 later publishes Parquet views, researchers can query them directly with `arrow` or DuckDB without changing v1 package behavior.

---

## 8. Legal Guardrails and Researcher Trust

*Note: This is a policy and technical summary of Brazilian open-data precedent, not formal legal counsel.*

Mirroring public DATASUS microdata is well-established in Brazil under the Access to Information Law (Law No. 12.527/2011), Federal Open Data Policy (Decree No. 8.777/2016), and Copyright Law (Law No. 9.610/1998, Art. 8, IV), with open precedent from Base dos Dados, Fiocruz PCDaS, `healthbR`, and `PySUS`. The HEA-0002 mirror should follow four guardrails:

1. **LGPD boundary (Law No. 13.709/2018):** Mirror only official pre-anonymized public FTP files, prohibit re-identification attempts in the mirror's README, and keep a fast takedown procedure if the Ministry of Health ever retracts a file.
2. **Attribution and non-endorsement:** Credit **DATASUS / Ministério da Saúde** prominently and state that the mirror is an independent community project.
3. **Byte-for-byte integrity:** Never alter mirrored `.dbc` files, so researchers can verify bit-for-bit identity against the official FTP at any time.
4. **Polite sync and transparency:** Sync incrementally on a low-concurrency weekly schedule, publish the sync script openly on GitHub, and mint Zenodo DOIs for major package releases.

---

## 9. Dependencies, Testing, and Package Hygiene

### Lean Dependency Footprint

Keeping `Imports` minimal makes r-universe binary builds fast across Linux, macOS, and Windows:

- **`Imports`:** `read.dbc (>= 1.2.0)`, `curl`, `tibble`, `tools`, `utils`
- **`Suggests`:** `dplyr`, `testthat (>= 3.0.0)`, `withr`, `knitr`, `rmarkdown`
- **Minimum R version:** `R (>= 4.1.0)` (matches current `DESCRIPTION` and enables native pipe `|>`).

### Testing Strategy

- **100% offline unit test suite:** Bundle small synthetic `.dbc` fixtures and local directory `source` fixtures so `R CMD check` never touches the live DATASUS FTP server.
- **Contract tests for edge cases:**
  - Binary-safe download, `.dbc`/`.DBC` case fallback, and atomic `.tmp` cleanup on failure
  - Direct `source` resolution (`https://`, `ftp://`, local/NFS path) and `cache_dir` overrides
  - `offline = TRUE` fail-fast behavior and `offline = TRUE` + `refresh = TRUE` conflict error
  - National SIM `states` filtering and normalized 2-letter `state` column injection
  - Multi-year schema drift, column alias binding, CP1252-to-UTF-8 conversion, and lossless `IDADE` decoding
- **Opt-in live smoke tests:** Gated behind `BRAZILHEALTH_LIVE_TESTS=true` in a scheduled GitHub Actions workflow to catch upstream DATASUS FTP layout changes early.

### License Cleanup

`DESCRIPTION` and `LICENSE` declare `GPL-3`, while `R/datasus.R` carries an `AGPL-3` header. Standardize all files on one license (`GPL-3` or `MIT`, per Daniela's preference).

---

## 10. Open Questions for Daniela

1. **Package name:** Confirm `brazilhealth` (or pick `pubhealthbr` / `epidemiobr` / another name), and confirm whether the GitHub repo should stay `danicat/datasus` or be renamed to match.
2. **Function prefix:** Keep the uniform `bh_*()` prefix across all 7 exports, or switch to verb-first loaders (`fetch_dbc()` + `read_mortality()`)?
3. **Public mirror hosting strategy (HEA-0002):** Pursue the Google Cloud Public Datasets Program, pair GCS sync with Cloudflare R2 (`$0` egress) for public reads, or run direct GCS with hard budget caps?
4. **License:** Harmonize on `GPL-3` across all files, or relicense the ground-up rewrite under `MIT`?
