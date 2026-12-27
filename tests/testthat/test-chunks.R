# The tag of every chunk found in some lines
tags = function(...) {
  chunks = find_chunks(c(...), "hw00-main.Rmd")
  vapply(chunks, function(chunk) chunk$tag, character(1))
}

# What the first chunk turns into in a document that keeps it
kept = function(...) {
  find_chunks(c(...), "hw00-main.Rmd")[[1]]$lines
}

test_that("tags in the chunk header are recognized", {
  expect_equal(tags("```{r, solution = TRUE}", "x = 1", "```"), "solution")
  expect_equal(tags("```{asis, directions = TRUE}", "Hi", "```"), "directions")
  expect_equal(tags("```{r q1, rubric=TRUE}", "x = 1", "```"), "rubric")
  expect_equal(tags("```{r solution=T}", "x = 1", "```"), "solution")
  expect_equal(tags("```{python, solution = TRUE}", "x = 1", "```"), "solution")
})

test_that("a tag set to FALSE is the same as no tag", {
  expect_equal(tags("```{r, solution = FALSE}", "x = 1", "```"), NA_character_)
  expect_equal(tags("```{r}", "#| solution: false", "x = 1", "```"), NA_character_)
  expect_equal(kept("```{r, solution = FALSE}", "x = 1", "```"),
               c("```{r}", "x = 1", "```"))
})

test_that("only chunk options count, not prose or code", {
  expect_length(find_chunks(c("Let B be a basis.", "The solution = 5."), "x"), 0)
  expect_equal(tags("```{r}", "solution = solve(A, b)", "basis = 1", "```"),
               NA_character_)
  expect_equal(tags("```{r, fig.cap = \"solution = TRUE\"}", "x = 1", "```"),
               NA_character_)
})

test_that("chunks without a tag come back exactly as written", {
  lines = c("```{r  q1 ,echo=FALSE, results = 'asis' }", "cat('hi')", "```  ")
  expect_equal(kept(lines), lines)
})

test_that("start and end point at the fences", {
  chunks = find_chunks(
    c("Text", "```{r}", "x = 1", "```", "", "```{r, solution = TRUE}", "```"),
    "hw00-main.Rmd"
  )
  expect_equal(vapply(chunks, function(chunk) chunk$start, 1L), c(2L, 6L))
  expect_equal(vapply(chunks, function(chunk) chunk$end, 1L), c(4L, 7L))
})

test_that("the tag is removed from the header and nothing else changes", {
  header = function(x) kept(x, "x = 1", "```")[1]

  expect_equal(header("```{r, solution = TRUE}"), "```{r}")
  expect_equal(header("```{r q1, solution = TRUE}"), "```{r q1}")
  expect_equal(header("```{r, solution = TRUE, echo = FALSE}"),
               "```{r, echo = FALSE}")
  expect_equal(header("```{r q1, echo = FALSE, solution = TRUE}"),
               "```{r q1, echo = FALSE}")
  expect_equal(header("```{r, fig.cap = \"a, b\", solution = TRUE, dev = c(\"png\", \"pdf\")}"),
               "```{r, fig.cap = \"a, b\", dev = c(\"png\", \"pdf\")}")
  expect_equal(header("```{r, eval = x == \"},{\", solution = TRUE}"),
               "```{r, eval = x == \"},{\"}")
})

test_that("tags work as option lines in both styles", {
  expect_equal(tags("```{r}", "#| solution: true", "x = 1", "```"), "solution")
  expect_equal(tags("```{r}", "#| echo: false", "#| rubric: yes", "```"), "rubric")
  expect_equal(tags("```{r}", "#| solution = TRUE", "x = 1", "```"), "solution")
  expect_equal(tags("```{r}", "", "#| solution: true", "x = 1", "```"), "solution")
  expect_equal(tags("```{r}", "#|solution: true  # for graders", "```"), "solution")
  expect_equal(tags("```{dot}", "//| solution: true", "graph {}", "```"), "solution")
  expect_equal(tags("```{mermaid}", "%%| solution: true", "graph", "```"), "solution")
})

test_that("tag option lines are removed", {
  expect_equal(
    kept("```{r}", "#| echo: false", "#| solution: true", "x = 1", "```"),
    c("```{r}", "#| echo: false", "x = 1", "```")
  )
  expect_equal(
    kept("```{r}", "#| echo = FALSE, solution = TRUE", "x = 1", "```"),
    c("```{r}", "#| echo = FALSE", "x = 1", "```")
  )
  expect_equal(
    kept("```{r}", "#| solution = TRUE,", "#| echo = FALSE", "x = 1", "```"),
    c("```{r}", "#| echo = FALSE", "x = 1", "```")
  )
})

test_that("tagged asis chunks turn into plain text", {
  expect_equal(kept("```{asis, directions = TRUE}", "Read *this*.", "```"),
               "Read *this*.")
  expect_equal(kept("```{asis name, directions = TRUE}", "", "Text", "", "```"),
               "Text")
  expect_equal(kept("```{asis}", "#| label: q1", "#| solution: true", "Text", "```"),
               "Text")
  expect_equal(kept("```{asis, solution = TRUE}", "```"), character(0))
})

test_that("asis chunks with other options stay chunks, for knitr to evaluate", {
  expect_equal(
    kept("```{asis, solution = TRUE, echo = params$graders}", "Text", "```"),
    c("```{asis, echo = params$graders}", "Text", "```")
  )
})

test_that("results = \"asis\" does not make a chunk an asis chunk", {
  expect_equal(
    kept("```{r, solution = TRUE, echo=FALSE, results=\"asis\"}", "cat(1)", "```"),
    c("```{r, echo=FALSE, results=\"asis\"}", "cat(1)", "```")
  )
})

test_that("longer fences can hold shorter ones", {
  lines = c("````{verbatim}", "```{r, solution = TRUE}", "x = 1", "```", "````")
  chunks = find_chunks(lines, "hw00-main.Rmd")
  expect_length(chunks, 1)
  expect_equal(chunks[[1]]$tag, NA_character_)
  expect_equal(chunks[[1]]$end, 5L)

  expect_equal(
    kept("````{asis, solution = TRUE}", "```r", "x = 1", "```", "````"),
    c("```r", "x = 1", "```")
  )
})

test_that("indented and quoted chunks keep their indentation", {
  lines = c("    ```{r, solution = TRUE}", "    x = 1", "    ```")
  expect_equal(tags(lines), "solution")
  expect_equal(kept(lines), c("    ```{r}", "    x = 1", "    ```"))

  expect_equal(kept("> ```{asis, solution = TRUE}", "> Text", "> ```"), "> Text")
})

test_that("non-ASCII text and labels are left alone", {
  korean = "\uc774\uac83\uc740 \ud55c\uae00\uc774\ub2e4"
  expect_equal(kept("```{asis, solution = TRUE}", korean, "```"), korean)
  expect_equal(
    kept(paste0("```{r, fig.cap = \"", korean, "\", solution = TRUE}"), "```")[1],
    paste0("```{r, fig.cap = \"", korean, "\"}")
  )
})

test_that("unclear tags stop with the file and line number", {
  expect_error(
    tags("Text", "```{r, solution = params$show}", "x = 1", "```"),
    "hw00-main.Rmd, line 2: `solution` must be TRUE or FALSE, not `params$show`.",
    fixed = TRUE
  )
  expect_error(
    tags("```{r}", "#| echo: false", "#| solution: maybe", "```"),
    "hw00-main.Rmd, line 3: `solution` must be TRUE or FALSE, not `maybe`.",
    fixed = TRUE
  )
  expect_error(
    tags("```{r, solution = TRUE}", "#| directions: true", "```"),
    "hw00-main.Rmd, line 1: a chunk can have only one tag",
    fixed = TRUE
  )
})

test_that("misspelled tags stop instead of handing out the solution", {
  expect_error(tags("```{r, solutions = TRUE}", "```"),
               "line 1: `solutions` is not a tag. Did you mean `solution`?",
               fixed = TRUE)
  expect_error(tags("```{r, soln = TRUE}", "```"), "Did you mean `solution`?",
               fixed = TRUE)
  expect_error(tags("```{r}", "#| Solution: true", "```"),
               "line 2: `Solution` is not a tag", fixed = TRUE)
  expect_error(tags("```{asis, direction = TRUE}", "```"),
               "Did you mean `directions`?", fixed = TRUE)
})

test_that("tags with typing mistakes stop too", {
  mistakes = c("soluton", "solutoin", "soltion", "Solutio", "rubic", "rubrik", "dirctions")
  for (name in mistakes) {
    message = paste0("`", name, "` is not a tag. Did you mean")
    expect_error(tags(paste0("```{r, ", name, " = TRUE}"), "```"), message, fixed = TRUE)
    expect_error(tags("```{r}", paste0("#| ", name, ": true"), "```"), message, fixed = TRUE)
  }
})

test_that("options that are not tags are left alone", {
  for (name in c(names(knitr::opts_chunk$get()), "public", "exercise", "layout-ncol")) {
    expect_equal(tags("```{r}", paste0("#| ", name, ": true"), "```"), NA_character_)
  }
  # These are close to a tag, but are not switched on or off like one
  expect_equal(tags("```{r, resolution = 300}", "```"), NA_character_)
  expect_equal(tags("```{r}", "#| resolution: high", "```"), NA_character_)
})

test_that("a tag below the first line of code stops", {
  expect_error(
    tags("```{r}", "x = 1", "#| solution: true", "```"),
    "line 3: `solution` only works at the top of a chunk",
    fixed = TRUE
  )
  expect_equal(
    tags("````{verbatim}", "An example:", "#| solution: true", "````"),
    NA_character_
  )
})

test_that("chunks that never close stop", {
  message = "line 2: this chunk is never closed"
  expect_error(tags("Text", "```{r}", "x = 1"), message, fixed = TRUE)
  expect_error(tags("Text", "```{r}", "x = 1", "````"), message, fixed = TRUE)
  expect_error(tags("Text", "```{r}", "x = 1", "  ```"), message, fixed = TRUE)
  expect_error(
    tags("Text", "```{r, solution = TRUE}", "x = 1", "```{r}", "y = 1", "```"),
    message, fixed = TRUE
  )
})

test_that("a tag that cannot be read stops instead of being skipped", {
  message = "line 1: the tag in this chunk header could not be read"
  expect_error(tags("```{r q1 solution = TRUE}", "```"), message, fixed = TRUE)
  expect_error(tags("```{r solution: true}", "```"), message, fixed = TRUE)
  expect_error(tags("```{r, file = \"a.R\" solution = TRUE}", "```"), message,
               fixed = TRUE)
  expect_error(tags("```{r what's-this, solution = TRUE}", "```"), message,
               fixed = TRUE)
  expect_error(tags("```{r, solution = TRUE}}", "```"), message, fixed = TRUE)

  expect_error(tags("```{r}", "#| echo = FALSE solution = TRUE", "```"),
               "line 2: the tag in this option line could not be read",
               fixed = TRUE)
  expect_error(tags("```{r}", "#| echo: false solution: true", "```"),
               "line 2: the tag in this option line could not be read",
               fixed = TRUE)

  for (option in c("solution TRUE", "solution == TRUE", "\"solution\" = TRUE", "solution <- TRUE")) {
    expect_error(tags(paste0("```{r, ", option, "}"), "```"), message, fixed = TRUE)
  }
  for (option in c("solution:true", "\"solution\": true", "solution true", "rubrics:yes")) {
    expect_error(tags("```{r}", paste("#|", option), "```"),
                 "line 2: the tag in this option line could not be read", fixed = TRUE)
  }
})

test_that("a chunk that only has the name of a tag stops", {
  message = "`solution` is only the name of this chunk"
  expect_error(tags("Text", "```{r solution}", "```"), paste("line 2:", message), fixed = TRUE)
  expect_error(tags("```{asis, solution}", "```"), message, fixed = TRUE)
  expect_error(tags("```{r, echo = FALSE, solution}", "```"), message, fixed = TRUE)
  expect_error(tags("```{r}", "#| solution", "```"), message, fixed = TRUE)

  # A chunk with that name can have a tag, and longer names are clear
  expect_equal(tags("```{r solution, solution = TRUE}", "```"), "solution")
  expect_equal(tags("```{r solution}", "#| solution: false", "```"), NA_character_)
  expect_equal(tags("```{r solution-plot, echo = FALSE}", "```"), NA_character_)
  expect_equal(tags("```{r}", "#| label: solution", "```"), NA_character_)
})

test_that("spaces that only look like spaces do not hide a tag", {
  for (space in c("\u00a0", "\u202f", "\u3000")) {
    expect_equal(tags(paste0("```{r, solution", space, "= TRUE}"), "```"), "solution")
    expect_equal(tags("```{r}", paste0("#| solution:", space, "true"), "```"), "solution")
    expect_error(tags(paste0("```{r,", space, "solution = TRUE"), "```"), "valid header")
  }
  expect_equal(kept("```{r,\u00a0solution = TRUE, echo = FALSE}", "x = 1", "```"),
               c("```{r, echo = FALSE}", "x = 1", "```"))
  # They stay in text
  expect_equal(kept("```{asis, solution = TRUE}", "5\u00a0km", "```"), "5\u00a0km")
})

test_that("a tagged header that is not a chunk stops", {
  message = "line 2: this looks like a tagged chunk, but it is not a valid header"
  expect_error(tags("Text", "```{r, solution = TRUE", "x = 1", "```"), message,
               fixed = TRUE)
  expect_error(tags("Text", "~~~{r, solution = TRUE}", "x = 1", "~~~"), message,
               fixed = TRUE)
  expect_error(tags("Text", "```r, solution = TRUE", "x = 1", "```"), message,
               fixed = TRUE)
  # knitr only sees a chunk with three backticks at the start of its line
  expect_error(tags("Text", "- ```{r, solution = TRUE}", "  x = 1", "  ```"), message,
               fixed = TRUE)
  expect_error(tags("Text", "1. ```{r, solution = TRUE}", "   x = 1", "   ```"), message,
               fixed = TRUE)
  expect_error(tags("Text", "``{r, solution = TRUE}", "x = 1", "``"), message,
               fixed = TRUE)
  # and with all of its header on one line
  expect_error(tags("Text", "```{r,", "    solution = TRUE}", "x = 1", "```"), message,
               fixed = TRUE)
  expect_error(tags("Text", "```{r q1, fig.cap = \"a, b\",", "    echo = FALSE,",
                    "    solution = TRUE}", "x = 1", "```"), message, fixed = TRUE)
})

test_that("code blocks that are not chunks are left alone", {
  # Quarto's way of showing a header without running it
  expect_length(tags("```{{r, solution = TRUE}}", "x = 1", "```"), 0)
  expect_length(tags("Write `{r, solution = TRUE}` to tag a chunk."), 0)
  expect_length(tags("Write ```` ```{r, solution = TRUE} ```` to tag a chunk."), 0)
  expect_length(tags("```{.r}", "solution = solve(A, b)", "```"), 0)
  expect_length(tags("```{webr-r}", "solution = solve(A, b)", "```"), 0)
  expect_length(tags("```{=html}", "<p>solution: 5</p>", "```"), 0)
  expect_length(tags("- ```r", "  solution = solve(A, b)", "  ```"), 0)
})

test_that("a code block that ends its chunk too early stops", {
  message = "line 3: this code block ends the chunk around it"
  expect_error(
    tags("```{asis, solution = TRUE}", "Use this:", "```r", "mean(x)", "```",
         "The answer is 42.", "```"),
    message, fixed = TRUE
  )
  expect_error(tags("> ```{asis, solution = TRUE}", "> a", "> ```r", "> x", "> ```"),
               message, fixed = TRUE)
  # Everyone gets the text of a chunk without a tag, so nothing is given away
  expect_equal(tags("```{asis}", "Use this:", "```r", "mean(x)", "```"), NA_character_)
})

test_that("a text chunk that may end too early stops", {
  message = "line 3: it is not clear if the chunk ends here"
  answer = c("```{asis, solution = TRUE}", "Use this:", "```", "mean(x)")
  expect_error(tags(answer, "```", "The answer is 42.", "```"), message, fixed = TRUE)
  expect_error(tags(answer, "", "sd(x)", "```", "", "The answer is 42.", "```"), message,
               fixed = TRUE)

  # An empty line after the chunk makes it clear, and so does another chunk
  expect_equal(tags(answer[1:3], "", "This gives", "```", "[1] 3", "```"), "solution")
  expect_equal(tags(answer[1:3], "This gives", "", "```", "[1] 3", "```"), "solution")
  expect_equal(tags(answer[1:3], "Text", "```{r}", "1", "```", "Text", "```", "[1] 3", "```"),
               c("solution", NA))
  expect_equal(tags(answer[1:3], "Text", "```r", "1", "```"), "solution")
  expect_equal(tags(answer[1:3], "The end"), "solution")
  # Code has no code blocks in it
  expect_equal(tags("```{r, solution = TRUE}", "1", "```", "Text", "```", "[1] 3", "```"),
               "solution")
})

test_that("a tagged chunk inside another one stops", {
  message = "line 3: a chunk with a tag cannot be inside another one"
  expect_error(
    tags("````{asis, directions = TRUE}", "Text", "```{r, solution = TRUE}", "42", "```", "````"),
    message, fixed = TRUE
  )
  expect_error(
    tags("````{asis, directions = FALSE}", "Text", "```{r}", "#| solution: true", "42",
         "```", "````"),
    message, fixed = TRUE
  )
  expect_error(
    tags("````{asis, directions = TRUE}", "Text", "```{r, soluton = TRUE}", "42", "```", "````"),
    "line 3: `soluton` is not a tag", fixed = TRUE
  )
  # Code in a tagged text is fine without a tag of its own
  expect_equal(
    kept("````{asis, solution = TRUE}", "Run this:", "```{r}", "42", "```", "````"),
    c("Run this:", "```{r}", "42", "```")
  )
})

test_that("tag names inside option values are not tags", {
  expect_equal(tags("```{r, eval = solution == 1}", "```"), NA_character_)
  expect_equal(tags("```{r, code = f(solution = 1)}", "```"), NA_character_)
  expect_equal(
    tags("```{r}", "#| fig-cap: Find where the solution = 5", "```"),
    NA_character_
  )
})

test_that("continued option lines are part of the option above", {
  expect_equal(
    tags("```{r}", "#| fig-cap: >", "#|   Solution: a mixture.", "```"),
    NA_character_
  )
  expect_equal(
    tags("```{r}", "#| fig.cap = paste(\"a\",", "#|   \"b\"),",
         "#| solution = TRUE", "```"),
    "solution"
  )
  # One space too many is still clearly meant as a tag
  expect_equal(tags("```{r}", "#| echo: false", "#|  solution: true", "```"),
               "solution")
})

test_that("caption text that looks like a tag survives removing the real one", {
  expect_equal(
    kept("```{r}", "#| solution: true", "#| fig-cap: >", "#|   Solution: a mixture.",
         "```"),
    c("```{r}", "#| fig-cap: >", "#|   Solution: a mixture.", "```")
  )
})
