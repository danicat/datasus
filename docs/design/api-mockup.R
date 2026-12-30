# API Mockup for Proposed Redesigned Package (T-0264)
#
# Placeholder package name: `susdata` (subject to Daniela's naming decision).
# This file is a non-functional interface mockup for design review. It is
# syntax-checked with `parse()` and ignored by R CMD build via `.Rbuildignore`.

# =============================================================================
# 1. Proposed Function Signatures
# =============================================================================

sus_mortality <- function(
  years,
  states = "all",
  type = c("general", "fetal", "infant", "maternal", "external"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = "core",
  source = sus_source(),
  cache = TRUE,
  refresh = FALSE
) {
  type <- match.arg(type)
  sus_load(
    system = "sim",
    years = years,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    source = source,
    cache = cache,
    refresh = refresh
  )
}

sus_births <- function(
  years,
  states = "all",
  lang = c("en", "pt"),
  label = FALSE,
  cols = "core",
  source = sus_source(),
  cache = TRUE,
  refresh = FALSE
) {
  sus_load(
    system = "sinasc",
    years = years,
    states = states,
    dataset = "births",
    lang = lang,
    label = label,
    cols = cols,
    source = source,
    cache = cache,
    refresh = refresh
  )
}

sus_hospitalizations <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("rd", "sp", "er"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = "core",
  source = sus_source(),
  cache = TRUE,
  refresh = FALSE
) {
  type <- match.arg(type)
  sus_load(
    system = "sih",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    source = source,
    cache = cache,
    refresh = refresh
  )
}

sus_facilities <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("st", "lt", "eq", "pf", "sr"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = "core",
  source = sus_source(),
  cache = TRUE,
  refresh = FALSE
) {
  type <- match.arg(type)
  sus_load(
    system = "cnes",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    source = source,
    cache = cache,
    refresh = refresh
  )
}

sus_outpatient <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("pa", "bi", "aq", "ar", "am"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = "core",
  source = sus_source(),
  cache = TRUE,
  refresh = FALSE
) {
  type <- match.arg(type)
  sus_load(
    system = "sia",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    source = source,
    cache = cache,
    refresh = refresh
  )
}

sus_load <- function(
  system = c("sim", "sinasc", "sih", "cnes", "sia"),
  years,
  months = NULL,
  states = "all",
  dataset = NULL,
  lang = c("en", "pt"),
  label = FALSE,
  cols = "core",
  source = sus_source(),
  cache = TRUE,
  refresh = FALSE
) {
  system <- match.arg(system)
  lang <- match.arg(lang)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

sus_systems <- function() {
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

sus_dictionary <- function(
  system = c("sim", "sinasc", "sih", "cnes", "sia"),
  dataset = NULL,
  lang = c("en", "pt")
) {
  system <- match.arg(system)
  lang <- match.arg(lang)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

sus_states <- function(lang = c("en", "pt")) {
  lang <- match.arg(lang)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

sus_municipalities <- function(lang = c("en", "pt")) {
  lang <- match.arg(lang)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

sus_cache_dir <- function(path = NULL) {
  if (is.null(path)) {
    return(getOption("susdata.cache_dir", tools::R_user_dir("susdata", "cache")))
  }
  options(susdata.cache_dir = path.expand(path))
  invisible(path)
}

sus_cache_status <- function() {
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

sus_cache_clear <- function(system = NULL, older_than = NULL) {
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

sus_source <- function(source = NULL) {
  if (is.null(source)) {
    return(getOption("susdata.source", "auto"))
  }
  source <- match.arg(source, c("auto", "gcs", "ftp"))
  options(susdata.source = source)
  invisible(source)
}

# =============================================================================
# 2. Example Researcher Workflows (Illustrative, not executed)
# =============================================================================

if (FALSE) {
  library(susdata)
  library(dplyr)

  # --- Workflow A: International researcher quickstart (zero setup) ---
  # Download 2021-2022 mortality records for Parana and Santa Catarina
  # with English column names and readable category labels.
  deaths <- sus_mortality(
    years = 2021:2022,
    states = c("PR", "SC"),
    label = TRUE
  )

  # Summarize top ICD-10 causes of death by state and sex
  deaths |>
    count(state, sex, cause_of_death, sort = TRUE) |>
    slice_head(n = 10, by = state)

  # --- Workflow B: Inspect codebook before selecting specific columns ---
  sus_dictionary("sih") |>
    filter(grepl("diagnosis|cost|length", description_en, ignore.case = TRUE))

  hosp <- sus_hospitalizations(
    years = 2023,
    months = 1:3,
    states = "SP",
    cols = c("admission_date", "discharge_date", "primary_diagnosis", "total_cost_brl")
  )

  # --- Workflow C: Preserve original Portuguese column names ---
  births_pt <- sus_births(
    years = 2022,
    states = "RJ",
    lang = "pt",
    cols = "all"
  )

  # --- Workflow D: Explicit GCS mirror (HEA-0002) and custom cache ---
  sus_cache_dir("~/data/sus-cache")
  sus_source("gcs")
  beds <- sus_facilities(years = 2024, months = 12, states = "all", type = "lt")
}
