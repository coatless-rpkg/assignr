skip_if_no_quarto = function() {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available(), "Quarto is not available")
}

test_that("formats can have their R Markdown or their Quarto name", {
  expect_equal(format_names(c("html_document", "pdf_document"), "qmd"), c("html", "pdf"))
  expect_equal(format_names(c("html", "typst", "word_document"), "qmd"),
               c("html", "typst", "docx"))
  expect_equal(format_names(c("html", "pdf_document"), "Rmd"),
               c("html_document", "pdf_document"))
  expect_equal(format_names("bookdown::pdf_document2", "Rmd"), "bookdown::pdf_document2")
  expect_null(format_names(NULL, "Rmd"))
  expect_null(format_names(NULL, "qmd"))
})

test_that("R Markdown accepts formats as objects, Quarto only as names", {
  format = rmarkdown::html_document(toc = TRUE)
  expect_identical(format_names(format, "Rmd"), format)
  expect_error(format_names(format, "qmd"), "`output_format` must be the name")
})

test_that("R Markdown homework renders, and its output is in the zip file", {
  skip_on_cran()
  skip_if_not(rmarkdown::pandoc_available("1.12.3"))
  dir = local_homework(
    "hw00-main.Rmd" = c("---", "title: Test", "---", "", "```{r}",
                        "x = read.csv('data/x.csv')$a", "```", "", "The value is `r x`.",
                        "", "```{r}",
                        "stopifnot(identical(parent.env(environment()), globalenv()))",
                        "```"),
    "data/x.csv" = c("a", "4321")
  )
  suppressMessages(folders <- assignr(file.path(dir, "hw00-main.Rmd"), dir, "html_document"))

  html = file.path(folders[["assign"]], "hw00-assign.html")
  expect_match(paste(readLines(html), collapse = "\n"), "The value is 4321.", fixed = TRUE)
  expect_true("hw00-assign/hw00-assign.html" %in%
                zip::zip_list(file.path(folders[["assign"]], "hw00-assign.zip"))$filename)
})

test_that("the name of a homework can have spaces and symbols", {
  skip_on_cran()
  skip_if_not(rmarkdown::pandoc_available("1.12.3"))
  name = "hw 1 (R&D's)"
  dir = do.call(local_homework, stats::setNames(list("Text"), paste0(name, "-main.Rmd")))
  withr::local_dir(dir)
  suppressMessages(folders <- assignr(paste0(name, "-main.Rmd"), "out", "html_document",
                                      soln_file = FALSE))
  expect_length(list.files(folders[["assign"]], pattern = "\\.html$"), 1)
  expect_equal(list.files("."), c(paste0(name, "-main.Rmd"), "out"))
  expect_match(zip::zip_list(file.path(folders[["assign"]], paste0(name, "-assign.zip")))$filename,
               "\\.html$", all = FALSE)
})

test_that("a tag that is still there while rendering stops", {
  skip_on_cran()
  skip_if_not(rmarkdown::pandoc_available("1.12.3"))
  bank = local_homework("q1.Rmd" = c("```{r, solution = TRUE}", "42", "```"),
                        "setup.Rmd" = c("```{r, solution = FALSE}", "42", "```"))
  child = function(name) {
    c("```{r}", paste0("bank = '", bank, "'"), "```",
      paste0("```{r, child = file.path(bank, '", name, "')}"), "```")
  }
  dir = local_homework("hw00-main.Rmd" = child("q1.Rmd"), "hw01-main.Rmd" = child("setup.Rmd"))
  render = function(file) {
    capture.output(suppressMessages(
      assignr(file.path(dir, file), dir, "html_document", soln_file = FALSE)
    ))
  }
  before = knitr::opts_hooks$get()
  expect_error(render("hw00-main.Rmd"), "`q1.Rmd` still has the tag `solution`", fixed = TRUE)
  expect_identical(knitr::opts_hooks$get(), before)
  expect_no_error(render("hw01-main.Rmd"))
})

test_that("Quarto homework inside a website renders next to its source", {
  skip_if_no_quarto()
  dir = local_homework(
    "_quarto.yml" = c("project:", "  type: website"),
    "hw/hw00-main.qmd" = c("```{r}", "x = 4321", "```", "", "The value is `r x`.")
  )
  folder = file.path(dir, "hw", "hw00-assign")
  # The header lists no formats, so Quarto refuses to make two at once
  suppressMessages(
    assignr(file.path(dir, "hw", "hw00-main.qmd"), file.path(dir, "hw"),
            c("html", "docx"), soln_file = FALSE)
  )

  html = readLines(file.path(folder, "hw00-assign.html"), warn = FALSE)
  expect_match(paste(html, collapse = "\n"), "The value is 4321.", fixed = TRUE)
  expect_setequal(list.files(folder, all.files = TRUE, no.. = TRUE),
                  c("hw00-assign.qmd", "hw00-assign.html", "hw00-assign.docx",
                    "hw00-assign_files", "hw00-assign.zip"))
  expect_false(dir.exists(file.path(dir, "_site")))
})

test_that("Quarto homework can bring the settings of a website", {
  skip_if_no_quarto()
  dir = local_homework(
    "_quarto.yml" = c("project:", "  type: website", "  output-dir: docs", "execute:",
                      "  echo: false"),
    "hw 0-main.qmd" = c("```{r}", "x = 4321", "```", "", "The value is `r x`.")
  )
  suppressMessages(
    folders <- assignr(file.path(dir, "hw 0-main.qmd"), dir, "html", soln_file = FALSE,
                       include_files = "_quarto.yml")
  )
  # The value is in the text, and the code that sets it is hidden
  html = readLines(file.path(folders[["assign"]], "hw 0-assign.html"), warn = FALSE)
  expect_match(grep("4321", html, value = TRUE), "The value is 4321.", fixed = TRUE)
  expect_setequal(list.files(folders[["assign"]], all.files = TRUE, no.. = TRUE),
                  c("_quarto.yml", paste0("hw 0-assign", c(".qmd", ".html", "_files", ".zip"))))
})

test_that("a Quarto error shows what went wrong", {
  skip_if_no_quarto()
  dir = local_homework("hw00-main.qmd" = c("```{r}", "stop('the pipe burst')", "```"))
  output = capture.output(type = "output", {
    expect_error(
      suppressMessages(assignr(file.path(dir, "hw00-main.qmd"), dir, "html", soln_file = FALSE)),
      "the pipe burst"
    )
  })
})

test_that("a missing program is noticed before anything is written", {
  dir = local_homework("hw00-main.qmd" = "Text", "hw01-main.Rmd" = "Text")
  local_mocked_bindings(has_quarto = function() FALSE)
  expect_error(assignr(file.path(dir, "hw00-main.qmd"), dir), "https://quarto.org", fixed = TRUE)
  expect_equal(list.files(dir), c("hw00-main.qmd", "hw01-main.Rmd"))
  # Nothing is needed to only write the files
  suppressMessages(
    expect_message(assignr(file.path(dir, "hw00-main.qmd"), dir, render_files = FALSE), "Building")
  )
})
