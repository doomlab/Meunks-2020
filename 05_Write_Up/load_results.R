# Runs the code in 04_Data_Analyses/Muenks_analysis.Rmd and returns its objects, so
# the write-up files take their numbers from the analysis instead of retyping them.
# `overrides` changes any of the analysis switches, e.g. list(n_boot = 100).
# The bootstraps take a few minutes, so results are saved in results_cache/ (ignored
# by git) and reused until the analysis file, the data or this script changes.
load_results <- function(overrides = list(),
                         analysis = "../04_Data_Analyses/Muenks_analysis.Rmd") {
  inputs <- c(analysis, list.files(dirname(analysis), "\\.jasp$", full.names = TRUE),
              "load_results.R")
  key_file <- tempfile()
  writeLines(c(unname(tools::md5sum(inputs)), deparse(overrides)), key_file)
  cache <- file.path("results_cache", paste0(tools::md5sum(key_file), ".rds"))
  if (file.exists(cache)) {
    suppressMessages(invisible(lapply(
      c("tidyverse", "psych", "car", "emmeans", "effectsize", "lavaan", "knitr"),
      library, character.only = TRUE)))
    return(readRDS(cache))
  }

  script <- tempfile(fileext = ".R")
  # purl in a separate R process so it also works while another file is knitting.
  # has_class has to exist there, or purl comments out the class (eval=has_class) chunks.
  system2(file.path(R.home("bin"), "Rscript"),
          c("-e", shQuote(sprintf(
            "has_class <- TRUE; invisible(knitr::purl('%s', output = '%s', quiet = TRUE))",
            normalizePath(analysis), script))))
  code <- readLines(script)
  for (nm in names(overrides)) {
    hit <- grep(paste0("^", nm, "\\s*<-"), code)
    stopifnot(length(hit) == 1)
    code[hit] <- paste(nm, "<-", paste(deparse(overrides[[nm]]), collapse = ""))
  }
  writeLines(code, script)

  env <- new.env(parent = globalenv())
  old_opts <- knitr::opts_chunk$get()
  here <- getwd()
  old_wd <- setwd(dirname(analysis))
  grDevices::pdf(NULL)
  on.exit({
    grDevices::dev.off()
    setwd(old_wd)
    knitr::opts_chunk$restore(old_opts)
  })
  invisible(utils::capture.output(sys.source(script, envir = env)))
  dir.create(file.path(here, "results_cache"), showWarnings = FALSE)
  saveRDS(env, file.path(here, cache))
  env
}
