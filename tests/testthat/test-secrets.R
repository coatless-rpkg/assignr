# Homework with the word SECRET in its answers. Whatever it looks like, and
# whatever is wrong with it, that word must not reach students: either the build
# stops, or the assignment is made without it.

# Does the word reach students, in any file of the assignment or of its zip file?
leaks = function(main, files = list(), extension = "Rmd", ..., folder = "hw00", output = ".",
                 render_files = FALSE) {
  name = paste0("hw00-main.", extension)
  files = c(files, stats::setNames(list(main), file.path(folder, name)))
  dir = do.call(local_homework, files)
  withr::local_dir(dir)

  # knitr prints the text it had so far when it stops
  utils::capture.output(built <- tryCatch(
    suppressMessages(assignr(file.path(folder, name), output, "html_document", soln_file = FALSE,
                             rubric_file = FALSE, render_files = render_files, ...)),
    error = function(e) NULL
  ))
  if (is.null(built)) {
    return(FALSE)
  }
  unzipped = withr::local_tempdir()
  zip::unzip(file.path(built, "hw00-assign.zip"), exdir = unzipped)
  given = list.files(c(built, unzipped), recursive = TRUE, all.files = TRUE, full.names = TRUE)
  texts = lapply(given, function(file) readLines(file, warn = FALSE, skipNul = TRUE))
  any(grepl("SECRET", unlist(texts), fixed = TRUE, useBytes = TRUE))
}

# One question with an answer in a chunk
question = function(header, ..., fence = "```", closing = fence) {
  c("Question", "", paste0(fence, header), ..., "SECRET = 42", closing, "", "The end")
}

expect_no_leak = function(homework, ...) {
  for (i in seq_along(homework)) {
    expect_false(leaks(homework[[i]], ...), label = paste(homework[[i]], collapse = "\n"))
  }
}

test_that("this test would notice a secret", {
  expect_true(leaks("SECRET"))
  expect_true(leaks(question("{r}")))
  expect_true(leaks("`data.csv`", list("hw00/data.csv" = "SECRET")))
})

test_that("tagged chunks do not reach students", {
  expect_no_leak(list(
    question("{r, solution = TRUE}"),
    question("{r solution=T}"),
    question("{python, echo = FALSE, solution = \"yes\"}"),
    question("{asis, rubric = TRUE}"),
    question("{asis, rubric = TRUE, echo = params$x}"),
    question("{r}", "#| solution: true"),
    question("{r}", "", "#| echo: false", "#| solution: true   # for later"),
    question("{r}", "#| echo = FALSE, solution = TRUE"),
    question("{sql}", "--| solution: true"),
    question("{r, solution = TRUE}", "```r", "x", fence = "````"),
    question("{r, solution = TRUE}", fence = "    ```"),
    question("{r, solution = TRUE}", fence = "> ```"),
    question("{r, solution = TRUE}", fence = "``` "),
    question("{r, solution\u00a0=\u00a0TRUE}")
  ))
})

test_that("mistakes in a tag do not hand out the answer", {
  expect_no_leak(list(
    question("{r, soluton = TRUE}"),
    question("{r, Solutions = TRUE}"),
    question("{asis, rubic = TRUE}"),
    question("{r solution}"),
    question("{asis, solution}"),
    question("{r, solution == TRUE}"),
    question("{r, solution = SHOW}"),
    question("{r, \"solution\" = TRUE}"),
    question("{r q1 solution = TRUE}"),
    question("{r, echo = FALSE; solution = TRUE}"),
    question("{r, solution = TRUE"),
    question("{r, solution = TRUE}}"),
    question("r, solution = TRUE}"),
    question("{r,", "   solution = TRUE}"),
    question("{r} solution = TRUE"),
    question("{r}", "#| solution:true"),
    question("{r}", "#| solution true"),
    question("{r}", "#| \"solution\": true"),
    question("{r}", "library(stats)", "#| solution: true"),
    question("{r, solution = TRUE}", fence = "~~~"),
    question("{r, solution = TRUE}", fence = "``"),
    question("{r, solution = TRUE}", fence = "- ```", closing = "  ```"),
    question("{r, solution = TRUE}", fence = "1) ```", closing = "   ```"),
    question("{r, solution = TRUE}", closing = "  ```"),
    question("{r, solution = TRUE}", closing = "````"),
    question("{r, solution = TRUE}", closing = character(0))
  ))
})

test_that("code inside a tagged text does not hand out the answer", {
  expect_no_leak(list(
    c("```{asis, solution = TRUE}", "Use this:", "```r", "mean(x)", "```", "It is SECRET.", "```"),
    c("```{asis, solution = TRUE}", "Use this:", "```", "mean(x)", "```", "It is SECRET.", "```"),
    c("````{asis, directions = TRUE}", "```{r, solution = TRUE}", "SECRET", "```", "````"),
    c("````{asis, directions = TRUE}", "```{r}", "#| rubric: true", "SECRET", "```", "````"),
    c("````{asis, directions = FALSE, echo = FALSE}", "```{asis, solution = TRUE}", "SECRET",
      "```", "````")
  ))
})

test_that("files with answers do not reach students", {
  homework = list("Text", "Save your work as `answers.R`, then compare it with `hw00-key.pdf`.")
  names = c("hw00-main.nb.html", "hw00-main.knit.md", "hw00-main.Rmd~", "hw00-main.Rmd.bak",
            "hw00-main_files/a.js", "_freeze/hw00-main/html.json", "_site/search.json",
            "hw00-soln/hw00-soln.html", "hw00-solutions.xlsx", "solutions/part1.py",
            "hw00-key.pdf", "answers.R", "key.csv", "Rubric.docx", "hw01-main.html")
  files = stats::setNames(rep(list("SECRET"), length(names)), file.path("hw00", names))
  expect_no_leak(homework, files)
  expect_no_leak(homework, files, include_files = ".")
  expect_no_leak("https://example.org/grades.csv", list("hw00/grades.csv" = "SECRET"))
})

test_that("child documents do not hand out their answers", {
  child = question("{r, solution = TRUE}")
  bring_in = function(path) c(paste0("```{r, child = \"", path, "\"}"), "```")
  for (name in c("q1.Rmd", "parts/q1.md", "q1.markdown", "q1.txt")) {
    files = stats::setNames(list(child), file.path("hw00", name))
    expect_no_leak(list(bring_in(name)), files)
    expect_no_leak(list(paste0("{{< include ", name, " >}}")), files, extension = "qmd")
  }
})

test_that("child documents from other folders do not hand out their answers", {
  skip_on_cran()
  skip_if_not(rmarkdown::pandoc_available("1.12.3"))
  bank = local_homework("q1.Rmd" = question("{r, solution = TRUE}"))
  files = list("bank/q1.Rmd" = question("{r, solution = TRUE}"),
               "hw00/q1.Rmd" = question("{r, solution = TRUE}"))

  expect_no_leak(render_files = TRUE, files = files, homework = list(
    # The path of the child is in the text, or knitr works it out
    c("```{r, child = '../bank/q1.Rmd'}", "```"),
    c(paste0("```{r, child = '", bank, "/q1.Rmd'}"), "```"),
    c("```{r}", paste0("bank = \"", bank, "\""), "```", "```{r, child = file.path(bank, 'q1.Rmd')}",
      "```"),
    # A folder next to the assignment, where the original of a child is
    c("```{r}", "knitr::opts_knit$set(root.dir = '../hw00')", "```",
      "```{r, child = 'q1.Rmd'}", "```")
  ))
})
