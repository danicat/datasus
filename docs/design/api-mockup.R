# API Mockup for Proposed Redesigned Package (T-0264)
#
# Placeholder package name: `brazilhealth` with `bh_*()` prefix
# (subject to Daniela's naming and prefix decision).
# This file is a non-functional interface mockup for design review. It is
# syntax-checked with `parse()` and ignored by R CMD build via `.Rbuildignore`.

# =============================================================================
# 1. Layer 1: Distribution and Raw Access
# =============================================================================

# Binary-safe downloader and local cache wrapper over DATASUS FTP / GCS mirror.
# Returns cached file paths and metadata by default (read = FALSE), or the
# untouched raw tibble from read.dbc::read.dbc() when read = TRUE.
bh_fetch <- function(
  system = c("sim", "sinasc", "sih", "cnes", "sia"),
  years,
  months = NULL,
  states = "all",
  dataset = NULL,
  source = bh_source(),
  cache = c("use", "refresh", "none"),
  read = FALSE
) {
  system <- match.arg(system)
  cache <- match.arg(cache)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

# =============================================================================
# 2. Layer 2: Harmonized Domain Loaders
# =============================================================================

bh_mortality <- function(
  years,
  states = "all",
  type = c("general", "fetal", "infant", "maternal", "external"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  source = bh_source(),
  cache = c("use", "refresh", "none")
) {
  type <- match.arg(type)
  bh_load(
    system = "sim",
    years = years,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    source = source,
    cache = cache
  )
}

bh_births <- function(
  years,
  states = "all",
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  source = bh_source(),
  cache = c("use", "refresh", "none")
) {
  bh_load(
    system = "sinasc",
    years = years,
    states = states,
    dataset = "births",
    lang = lang,
    label = label,
    cols = cols,
    source = source,
    cache = cache
  )
}

bh_hospitalizations <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("admissions", "services", "rejected"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  source = bh_source(),
  cache = c("use", "refresh", "none")
) {
  type <- match.arg(type)
  bh_load(
    system = "sih",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    source = source,
    cache = cache
  )
}

bh_facilities <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("establishments", "beds", "equipment", "practitioners", "services"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  source = bh_source(),
  cache = c("use", "refresh", "none")
) {
  type <- match.arg(type)
  bh_load(
    system = "cnes",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    source = source,
    cache = cache
  )
}

bh_outpatient <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("production", "individual", "chemotherapy", "radiotherapy", "medications"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  source = bh_source(),
  cache = c("use", "refresh", "none")
) {
  type <- match.arg(type)
  bh_load(
    system = "sia",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    source = source,
    cache = cache
  )
}

bh_load <- function(
  system = c("sim", "sinasc", "sih", "cnes", "sia"),
  years,
  months = NULL,
  states = "all",
  dataset = NULL,
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  source = bh_source(),
  cache = c("use", "refresh", "none")
) {
  system <- match.arg(system)
  lang <- match.arg(lang)
  cache <- match.arg(cache)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

# =============================================================================
# 3. Discovery, Codebooks, Reference Tables, and Cache Configuration
# =============================================================================

bh_systems <- function() {
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

bh_dictionary <- function(
  system = c("sim", "sinasc", "sih", "cnes", "sia"),
  dataset = NULL,
  lang = c("en", "pt")
) {
  system <- match.arg(system)
  lang <- match.arg(lang)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

# Bundled static IBGE reference tables (work offline; updated on package release).
bh_states <- function(lang = c("en", "pt")) {
  lang <- match.arg(lang)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

bh_municipalities <- function(lang = c("en", "pt")) {
  lang <- match.arg(lang)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

bh_cache_dir <- function(path = NULL) {
  if (is.null(path)) {
    opt <- getOption("brazilhealth.cache_dir")
    if (!is.null(opt) && nzchar(opt)) {
      return(opt)
    }
    env <- Sys.getenv("BRAZILHEALTH_CACHE_DIR", unset = "")
    if (nzchar(env)) {
      return(path.expand(env))
    }
    return(tools::R_user_dir("brazilhealth", "cache"))
  }
  expanded <- path.expand(path)
  options(brazilhealth.cache_dir = expanded)
  invisible(expanded)
}

bh_cache_clear <- function(system = NULL) {
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

bh_source <- function(source = NULL) {
  if (is.null(source)) {
    return(getOption("brazilhealth.source", "auto"))
  }
  source <- match.arg(source, c("auto", "gcs", "ftp"))
  options(brazilhealth.source = source)
  invisible(source)
}

# =============================================================================
# 4. Example Researcher Workflows (Illustrative, not executed)
# =============================================================================

if (FALSE) {
  library(brazilhealth)
  library(dplyr)

  # --- Workflow A: Layer 1 raw download (binary-safe, zero transformations) ---
  files <- bh_fetch("sim", years = 2022, states = "PR", dataset = "general")
  raw_df <- read.dbc::read.dbc(files$path[[1]])

  # --- Workflow B: Layer 2 international researcher quickstart ---
  # Download 2021-2022 mortality records for Parana and Santa Catarina
  # with English column names and readable category labels.
  deaths <- bh_mortality(
    years = 2021:2022,
    states = c("PR", "SC"),
    label = TRUE
  )

  # Summarize top ICD-10 causes of death by state and sex
  deaths |>
    count(state, sex, cause_of_death, sort = TRUE) |>
    slice_head(n = 10, by = state)

  # --- Workflow C: Inspect codebook (including aliases and valid years) ---
  bh_dictionary("sih") |>
    filter(grepl("diagnosis|cost|length", description_en, ignore.case = TRUE))

  hosp <- bh_hospitalizations(
    years = 2023,
    months = 1:3,
    states = "SP",
    cols = c("admission_date", "discharge_date", "primary_diagnosis", "total_cost_brl")
  )

  # --- Workflow D: Preserve original Portuguese column names ---
  # Loads all columns by default (cols = NULL).
  births_pt <- bh_births(
    years = 2022,
    states = "RJ",
    lang = "pt"
  )

  # --- Workflow E: Explicit GCS mirror (HEA-0002), custom cache, and refresh ---
  bh_cache_dir("~/data/brazilhealth-cache")
  bh_source("gcs")
  beds <- bh_facilities(
    years = 2024,
    months = 12,
    states = "all",
    type = "beds",
    cache = "refresh"
  )
}
