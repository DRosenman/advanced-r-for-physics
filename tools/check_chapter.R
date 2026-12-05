# Runs every evaluated code chunk of one chapter, without touching the Quarto
# project state, so several chapters can be checked at the same time.
# Usage (from the project root):  Rscript tools/check_chapter.R 04-entropy.qmd
# Prints the knitted markdown (code + output) so you can read the real results.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1, file.exists(args[1]))
out_dir <- tempfile("check_"); dir.create(out_dir)
knitr::opts_chunk$set(error = FALSE, fig.path = file.path(out_dir, "fig-"),
                      warning = TRUE, message = FALSE)
knitr::opts_knit$set(root.dir = getwd())
out <- knitr::knit(args[1], output = file.path(out_dir, "out.md"), quiet = TRUE)
cat(readLines(out), sep = "\n")
cat("\n\nCHECK OK:", args[1], "\n")
