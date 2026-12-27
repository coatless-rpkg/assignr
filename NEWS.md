# assignr 0.1.0

This version rebuilds how a homework is read, so that nothing but a real tag on a
real chunk decides who sees what.

## Changes to check before you upgrade

- **Only files that a document mentions are copied.** Earlier versions copied
  everything in the homework folder, so grades or an answer key could reach
  students. Now `read.csv("data/fuel.csv")` brings `data/fuel.csv` along, a file
  that only the solution mentions stays out of the assignment, and a message
  lists what was left out. Use `include_files` to add files, or
  `include_files = "."` to copy the whole folder.
- Documents and code that are named after answers, such as `solutions.pdf` and
  `answers.R`, are never copied into the assignment.
- Output is named after everything before `-main`. `stat432-hw01-main.Rmd` now
  builds `stat432-hw01`, where it used to build `stat432` and overwrite the
  homework before it.
- `directions = TRUE` keeps a code chunk as a code chunk, where it used to leave
  only the code (#6).
- `solution = FALSE` and `directions = FALSE` now turn a tag off. They used to
  count as a tag.
- A misspelled tag, a tag that is not `TRUE` or `FALSE`, a chunk that is only named
  after a tag (`{r solution}`), and a chunk that never closes stop the build with
  the line number.
- A folder with the name of a document, such as `hw00-soln`, is only replaced when
  it is from an earlier build. The build stops when there are other files in it.

## New features

- Quarto homework: `assignr("hw00-main.qmd")` builds `.qmd` documents and
  renders them with Quarto.
- A third document for graders. Chunks with `rubric = TRUE` appear only in
  `hw00-rubric`, which has the solutions too. It is built when a homework has
  such a chunk (#1, #8).
- Tags can go on an option line, as in `#| solution: true`, next to the chunk
  header.
- Child documents in the homework folder can have tags, and get the same treatment
  as the main file.
- `assignr()` returns the folders that it wrote, invisibly.
- `get_example_filepath()` lists the examples when it is called without a name.
  The new `hw01-main.qmd` shows all three tags and brings a data file.
- Three vignettes, annotated diagrams, and a logo.

## Improvements and fixes

- The documents no longer show tags such as `solution = TRUE` to students (#1).
- Chunks with `results = "asis"` run instead of turning into plain text (#8).
- Removed chunks leave one blank line behind, however many there were (#18).
- Homework is parsed instead of searched for words (#17). Text and code that
  merely contain "basis", "solution =", or "directions =" are no longer mistaken
  for tags, and chunks with indentation, with more than three backticks, or
  inside a `verbatim` chunk are read the way knitr reads them.
- The variables of the package are no longer visible to the code in a homework.
- Zip files hold a single folder, and no longer need a `zip` program.
- The name of a homework can have spaces and symbols in it.
- Tags, files, and arguments are checked before anything is written, so a mistake
  in one of them leaves the earlier output alone.
- stringr and purrr are no longer needed.
- The package has tests (#4).

# assignr 0.0.2

- `output_format` picks the formats to render (#16).
- `render_files = FALSE` writes the R Markdown files without rendering them (#9).
- Files in the homework folder, and in folders inside it, are copied along with
  each document (#3, #11, #13, #14).
- Checks run on GitHub Actions (#12).

# assignr 0.0.1

## Features

- Automatically generate a solution key and an assignment from a single `.Rmd`
  file via `assignr("hwXX-main.Rmd")`.
- Compress individual the solution key and assignment files via a zip.
- Automatically deploy to a [GitHub Pages](https://pages.github.com/)
  website with the default output directory set to `/docs`.
