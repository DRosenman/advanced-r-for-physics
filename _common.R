# Shared setup, sourced (invisibly) at the top of every chapter.
# It deliberately does NOT load any packages: each chapter loads what it uses
# in code the reader can see.

# The figure theme used throughout the book: a plain journal style, with a box
# around the panel, no grid lines and inward ticks. Chapter 16 ("Figures worth
# publishing") shows the same code and explains it.
if (requireNamespace("ggplot2", quietly = TRUE)) {
  theme_physics <- function(base_size = 11, base_family = "") {
    ggplot2::theme_bw(base_size = base_size, base_family = base_family) +
      ggplot2::theme(
        panel.grid = ggplot2::element_blank(),
        axis.ticks.length = grid::unit(-0.15, "cm"),
        axis.text.x = ggplot2::element_text(margin = ggplot2::margin(t = 6)),
        axis.text.y = ggplot2::element_text(margin = ggplot2::margin(r = 6)),
        strip.background = ggplot2::element_blank(),
        strip.text = ggplot2::element_text(face = "bold"),
        legend.key = ggplot2::element_blank()
      )
  }
  ggplot2::theme_set(theme_physics())
}

options(
  dplyr.summarise.inform = FALSE,
  pillar.width = 76,
  width = 76
)

knitr::opts_chunk$set(
  fig.align = "center",
  out.width = "90%",
  collapse  = TRUE,
  comment   = "#>"
)
