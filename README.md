# Advanced R for Physics

*Tidy Data, Compression, and Tools That Last*, by Dave Rosenman.

A free book for working physicists (researchers, postdocs and graduate
students) who have always had to program but never wanted to become computer
scientists. It teaches the tidyverse way of working with data
in R, the time-tested compression algorithms behind every big physics data set
(Huffman coding, LZ77 and LZ78, DEFLATE, bzip2, xz, Zstandard, LZ4, Snappy and
Brotli), columnar storage with Parquet and the arrow package, DuckDB, and
figures worth publishing, using only tools and formats built to last.

Its form follows *R for Data Science* (Wickham, Çetinkaya-Rundel and
Grolemund), and it cites *Advanced R* (Wickham) for how R works underneath. It
is an independent book, not affiliated with or endorsed by Hadley Wickham or
Posit.

It is one of three related works by the same author:
[orbitr](https://orbit-r.com), his N-body simulation software, with its book
[Orbital Mechanics with R](https://book.orbit-r.com);
[R for Physics](https://rforphysics.daverosenman.com), his introduction to R
for undergraduates; and this book, which picks up where *R for Physics* stops.

## Where to read it

The GitHub Actions workflow in `.github/workflows/publish.yml` publishes the
book to GitHub Pages on every push to `main`. Before the first push, create an
empty `gh-pages` branch (Quarto's publish action needs it to exist) and set
the repository's Pages source to that branch. For now the book is served from
the repository's default github.io address. It will move to its own subdomain of
daverosenman.com later; when it does:

1. add a `CNAME` file containing the domain to the project root;
2. list `CNAME` under `project: resources` in `_quarto.yml`;
3. set `book: site-url` in `_quarto.yml`;
4. point the domain's DNS at GitHub Pages and set the custom domain in the
   repository's Pages settings.

## Building

The book is a [Quarto](https://quarto.org) book executed with R 4.5 or later.

```r
install.packages(c("tidyverse", "arrow", "duckdb", "orbitr", "lobstr"))
```

```sh
quarto render          # builds the site into _book/
quarto preview         # live preview while editing
```

- `data/` holds the three data sets the chapters use: simulated dimuon events,
  one day of magnetometer readings and a star catalog, all gzip-compressed CSV.
  They are simulated, not measured; `data-raw/make_data.R` regenerates them
  exactly.
- `tools/check_chapter.R` runs one chapter's code without rendering the book:
  `Rscript tools/check_chapter.R 04-entropy.qmd`.
- Chapters write temporary files to `scratch/`, which is ignored by git.
- Chapter 3 ("Calling your own Fortran") compiles a small Fortran
  subroutine, so re-executing that chapter needs a Fortran compiler (Rtools
  on Windows).
- Results are cached in `_freeze/` (`freeze: auto`). Commit `_freeze/` after
  rendering: the GitHub Actions job publishes from the cache and has no R.

## License

Text: CC BY-NC-ND 4.0. Code and data: MIT. See `LICENSE.md`.
