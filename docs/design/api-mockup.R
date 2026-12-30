# API Mockup for Proposed Redesigned Package (T-0264)
#
# Placeholder package name: `brazilhealth` with `bh_*()` prefix
# (subject to Daniela's naming and prefix decision).
# This file is a non-functional interface mockup for design review. It is
# syntax-checked with `parse()` and ignored by R CMD build via `.Rbuildignore`.

# =============================================================================
# 0. Internal Configuration and Validation Helpers (Not Exported)
# =============================================================================

bh_default_source <- function() {
  opt <- getOption("brazilhealth.source")
  if (!is.null(opt)) {
    return(bh_normalize_source(opt))
  }
  env <- Sys.getenv("BRAZILHEALTH_SOURCE", unset = "")
  if (nzchar(env)) {
    return(bh_normalize_source(env))
  }
  "ftp://ftp.datasus.gov.br/dissemin/publicos"
}

bh_default_cache_dir <- function() {
  opt <- getOption("brazilhealth.cache_dir")
  if (!is.null(opt)) {
    return(bh_validate_cache_dir(opt, "options(brazilhealth.cache_dir)"))
  }
  env <- Sys.getenv("BRAZILHEALTH_CACHE_DIR", unset = "")
  if (nzchar(env)) {
    return(bh_validate_cache_dir(env, "BRAZILHEALTH_CACHE_DIR"))
  }
  tools::R_user_dir("brazilhealth", "cache")
}

# Normalizes a single `source` string:
#   - ftp://, http://, https:// -> trailing slashes stripped (never path.expand)
#   - local/NFS directory path  -> expanded via path.expand()
bh_normalize_source <- function(source) {
  if (!is.character(source) || length(source) != 1L || is.na(source)) {
    stop("source must be a single non-empty string.", call. = FALSE)
  }
  source <- trimws(source)
  if (!nzchar(source)) {
    stop("source must be a single non-empty string.", call. = FALSE)
  }
  if (grepl("^(https?|ftp)://", source, ignore.case = TRUE)) {
    return(sub("/+$", "", source))
  }
  path.expand(source)
}

bh_is_remote_source <- function(source) {
  grepl("^(https?|ftp)://", source, ignore.case = TRUE)
}

bh_validate_cache_dir <- function(cache_dir, label = "cache_dir") {
  if (!is.character(cache_dir) || length(cache_dir) != 1L || is.na(cache_dir)) {
    stop(sprintf("%s must be a single non-empty string.", label), call. = FALSE)
  }
  cache_dir <- trimws(cache_dir)
  if (!nzchar(cache_dir)) {
    stop(sprintf("%s must be a single non-empty string.", label), call. = FALSE)
  }
  path.expand(cache_dir)
}

bh_validate_flags <- function(refresh = FALSE, offline = FALSE) {
  if (!is.logical(refresh) || length(refresh) != 1L || is.na(refresh)) {
    stop("refresh must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.logical(offline) || length(offline) != 1L || is.na(offline)) {
    stop("offline must be TRUE or FALSE.", call. = FALSE)
  }
  if (isTRUE(refresh) && isTRUE(offline)) {
    stop(
      "refresh = TRUE requires network access, which conflicts with offline = TRUE.",
      call. = FALSE
    )
  }
  invisible(list(refresh = refresh, offline = offline))
}

# Internal shared dispatcher used by the five exported domain loaders.
.bh_load <- function(
  system = c("sim", "sinasc", "sih", "cnes", "sia"),
  years,
  months = NULL,
  states = "all",
  dataset = NULL,
  lang = c("en", "pt"),
  source = bh_default_source(),
  cache_dir = bh_default_cache_dir(),
  refresh = FALSE,
  offline = FALSE
) {
  system <- match.arg(system)
  lang <- match.arg(lang)
  source <- bh_normalize_source(source)
  cache_dir <- bh_validate_cache_dir(cache_dir)
  bh_validate_flags(refresh = refresh, offline = offline)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

# =============================================================================
# 1. Layer 1: Distribution and Raw Access (1 Exported Function)
# =============================================================================

# Binary-safe downloader and cache wrapper over a single `source` string
# (https://, ftp://, or local/NFS path) and explicit `cache_dir`.
# Downloads remote .dbc files via curl to `<dest>.tmp` and atomically renames
# to `<dest>` with no sidecar files and no per-hit SHA-256 hashing.
# Returns a provenance tibble (system, dataset, year, month, state, path,
# source) with one row per resolved .dbc file, ready for read.dbc::read.dbc().
#
# For national SIM sub-datasets ("fetal", "infant", "maternal", "external"),
# DATASUS publishes national files rather than per-state files: bh_fetch()
# resolves the national file once (state = "BR") and warns if a subset of
# states was explicitly requested.
bh_fetch <- function(
  system = c("sim", "sinasc", "sih", "cnes", "sia"),
  years,
  months = NULL,
  states = "all",
  dataset = NULL,
  source = bh_default_source(),
  cache_dir = bh_default_cache_dir(),
  refresh = FALSE,
  offline = FALSE
) {
  system <- match.arg(system)
  source <- bh_normalize_source(source)
  cache_dir <- bh_validate_cache_dir(cache_dir)
  bh_validate_flags(refresh = refresh, offline = offline)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

# =============================================================================
# 2. Layer 2: Harmonized Domain Loaders (5 Exported Functions)
# =============================================================================

# Each domain loader calls bh_fetch() under the hood, reads each .dbc file via
# read.dbc::read.dbc(), aligns columns across years using declarative schema
# tables, and injects a normalized 2-letter `state` column alongside raw
# 6-digit IBGE municipality codes. For national SIM types ("fetal", "infant",
# "maternal", "external"), `state` is derived from the 2-digit IBGE UF prefix
# of CODMUNRES and filtered when states != "all".
bh_mortality <- function(
  years,
  states = "all",
  type = c("general", "fetal", "infant", "maternal", "external"),
  lang = c("en", "pt"),
  source = bh_default_source(),
  cache_dir = bh_default_cache_dir(),
  refresh = FALSE,
  offline = FALSE
) {
  type <- match.arg(type)
  .bh_load(
    system = "sim",
    years = years,
    states = states,
    dataset = type,
    lang = lang,
    source = source,
    cache_dir = cache_dir,
    refresh = refresh,
    offline = offline
  )
}

bh_births <- function(
  years,
  states = "all",
  lang = c("en", "pt"),
  source = bh_default_source(),
  cache_dir = bh_default_cache_dir(),
  refresh = FALSE,
  offline = FALSE
) {
  .bh_load(
    system = "sinasc",
    years = years,
    states = states,
    dataset = "births",
    lang = lang,
    source = source,
    cache_dir = cache_dir,
    refresh = refresh,
    offline = offline
  )
}

bh_hospitalizations <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("admissions", "services", "rejected"),
  lang = c("en", "pt"),
  source = bh_default_source(),
  cache_dir = bh_default_cache_dir(),
  refresh = FALSE,
  offline = FALSE
) {
  type <- match.arg(type)
  .bh_load(
    system = "sih",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    source = source,
    cache_dir = cache_dir,
    refresh = refresh,
    offline = offline
  )
}

bh_facilities <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("establishments", "beds", "equipment", "practitioners", "services"),
  lang = c("en", "pt"),
  source = bh_default_source(),
  cache_dir = bh_default_cache_dir(),
  refresh = FALSE,
  offline = FALSE
) {
  type <- match.arg(type)
  .bh_load(
    system = "cnes",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    source = source,
    cache_dir = cache_dir,
    refresh = refresh,
    offline = offline
  )
}

bh_outpatient <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("production", "individual", "chemotherapy", "radiotherapy", "medications"),
  lang = c("en", "pt"),
  source = bh_default_source(),
  cache_dir = bh_default_cache_dir(),
  refresh = FALSE,
  offline = FALSE
) {
  type <- match.arg(type)
  .bh_load(
    system = "sia",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    source = source,
    cache_dir = cache_dir,
    refresh = refresh,
    offline = offline
  )
}

# =============================================================================
# 3. Discovery and Bilingual Codebook (1 Exported Function)
# =============================================================================

# When `system = NULL`, returns an overview tibble of all 5 supported systems,
# English dataset types, DATASUS prefixes, granularity, and year ranges.
# When `system` is specified, returns the searchable variable, alias, valid
# year range, and description codebook for that system.
bh_dictionary <- function(
  system = NULL,
  dataset = NULL,
  lang = c("en", "pt")
) {
  if (!is.null(system)) {
    system <- match.arg(system, c("sim", "sinasc", "sih", "cnes", "sia"))
  }
  lang <- match.arg(lang)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

# =============================================================================
# 4. Example Researcher Workflows (Illustrative, not executed)
# =============================================================================

if (FALSE) {
  library(brazilhealth)
  library(dplyr)

  # --- Workflow A: Layer 1 raw download & on-demand checksum ---
  files <- bh_fetch("sim", years = 2022, states = "PR", dataset = "general")
  raw_df <- read.dbc::read.dbc(files$path[[1]])
  tools::md5sum(files$path) # or openssl::sha256(file(files$path[[1]])) on demand

  # --- Workflow B: Layer 2 international researcher quickstart ---
  deaths <- bh_mortality(years = 2021:2022, states = c("PR", "SC"))

  deaths |>
    count(state, sex, cause_of_death, sort = TRUE) |>
    slice_head(n = 10, by = state)

  # National SIM sub-dataset: fetches national file and filters by CODMUNRES UF
  maternal_pr <- bh_mortality(years = 2022, states = "PR", type = "maternal")

  # --- Workflow C: Discover systems and inspect bilingual codebook ---
  bh_dictionary()

  bh_dictionary("sih") |>
    filter(grepl("diagnosis|cost|length", description_en, ignore.case = TRUE))

  hosp <- bh_hospitalizations(years = 2023, months = 1:3, states = "SP") |>
    select(admission_date, discharge_date, primary_diagnosis, total_cost_brl)

  # --- Workflow D: Preserve original Portuguese column names ---
  births_pt <- bh_births(years = 2022, states = "RJ", lang = "pt")

  # --- Workflow E: Personal archive, local lab mirror, HTTPS mirror & offline ---
  # Point cache_dir at a synced folder (single copy, no dual writes)
  deaths_synced <- bh_mortality(
    years = 2022,
    states = "PR",
    cache_dir = "~/Dropbox/brazilhealth-cache"
  )

  # Read directly from a shared read-only NFS/lab directory (no copy to cache)
  deaths_lab <- bh_mortality(
    years = 2022,
    states = "PR",
    source = "/mnt/lab/datasus"
  )

  # Switch to an HTTPS mirror (such as HEA-0002) and force refresh
  beds <- bh_facilities(
    years = 2024,
    months = 12,
    states = "all",
    type = "beds",
    source = "https://data.mylab.edu/brazilhealth",
    refresh = TRUE
  )

  # Enforce zero network access on an air-gapped cluster or CI runner
  deaths_offline <- bh_mortality(years = 2022, states = "PR", offline = TRUE)
}
