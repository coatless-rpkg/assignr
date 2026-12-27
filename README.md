# assignr <a href="https://r-pkg.thecoatlessprofessor.com/assignr/"><picture><source media="(prefers-color-scheme: dark)" srcset="man/figures/logo-animated-dark.svg"><img src="man/figures/logo-animated.svg" align="right" height="160" alt="assignr website"></picture></a>

<!-- badges: start -->
[![R-CMD-check](https://github.com/coatless-rpkg/assignr/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/coatless-rpkg/assignr/actions/workflows/R-CMD-check.yaml)
[![License: GPL (>= 2)](https://img.shields.io/badge/license-GPL%20(%3E%3D%202)-1a5bb3.svg)](https://www.gnu.org/licenses/gpl-2.0.html)
<!-- badges: end -->

Write a homework once, with the solutions and the grading notes in the same R
Markdown or Quarto file. assignr turns it into the assignment for students, the
solution to share later, and a rubric for graders. There is no need to _copy and
paste_ between them.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="man/figures/workflow-dark.svg">
  <img class="diagram" src="man/figures/workflow-light.svg" alt="A main file with four parts, and the three documents made from it. Text without a tag is in all three. A chunk with directions = TRUE is only in the assignment. A chunk with solution = TRUE is in the solution and the rubric. A chunk with rubric = TRUE is only in the rubric.">
</picture>

## Installation

assignr is available from GitHub:

```r
# install.packages("remotes")
remotes::install_github("coatless-rpkg/assignr")
```

PDF files need LaTeX, which `tinytex::install_tinytex()` can install. Quarto
homework needs [Quarto](https://quarto.org) and the quarto package.

## Usage

Give the homework a name that ends in `-main`, such as `hw01-main.Rmd` or
`hw01-main.qmd`. Then tag the chunks that are not for everyone:

````markdown
## Exercise 1

Find the longest trip.

```{r, directions = TRUE}
# Your code
```

```{r, solution = TRUE}
max(miles)
```

```{asis, rubric = TRUE}
**1 point** for max()
```
````

One call builds everything:

```r
library(assignr)

assignr("hw01-main.Rmd")
```

Each document gets a folder with the data and images that it needs, and a zip
file to share:

```
hw01
├── hw01-assign
│   ├── hw01-assign.Rmd
│   ├── hw01-assign.html
│   ├── hw01-assign.pdf
│   └── hw01-assign.zip
├── hw01-rubric
│   ├── hw01-rubric.Rmd
│   ├── hw01-rubric.html
│   ├── hw01-rubric.pdf
│   └── hw01-rubric.zip
└── hw01-soln
    ├── hw01-soln.Rmd
    ├── hw01-soln.html
    ├── hw01-soln.pdf
    └── hw01-soln.zip
```

The package comes with examples to try this on. `get_example_filepath()` lists
them:

```r
assignr(get_example_filepath("hw00-main.Rmd"))
```

## Learn more

- [Get started](https://r-pkg.thecoatlessprofessor.com/assignr/articles/assignr.html)
  builds an example step by step.
- [Decide who gets what](https://r-pkg.thecoatlessprofessor.com/assignr/articles/tags.html)
  has all the ways to tag code and text.
- [Files, folders, and zip files](https://r-pkg.thecoatlessprofessor.com/assignr/articles/files.html)
  explains which files are copied, and which never are.

## Authors

James Joseph Balamuta and David Dalpiaz

## License

GPL (>= 2)
