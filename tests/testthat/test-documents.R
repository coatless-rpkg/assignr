# The text of one document built from some lines of a main file
built = function(type, ...) {
  x = c(...)
  build_document(x, find_chunks(x, "hw00-main.Rmd"), type)
}

test_that("each tag appears in the right documents", {
  homework = c(
    "Everyone.",
    "",
    "```{r}", "all = 1", "```",
    "",
    "```{asis, directions = TRUE}", "For students.", "```",
    "",
    "```{r, solution = TRUE}", "answer = 1", "```",
    "",
    "```{asis, rubric = TRUE}", "Two points.", "```"
  )

  expect_equal(
    built("assign", homework),
    c("Everyone.", "", "```{r}", "all = 1", "```", "", "For students.")
  )
  expect_equal(
    built("soln", homework),
    c("Everyone.", "", "```{r}", "all = 1", "```", "",
      "```{r}", "answer = 1", "```")
  )
  expect_equal(
    built("rubric", homework),
    c("Everyone.", "", "```{r}", "all = 1", "```", "",
      "```{r}", "answer = 1", "```", "", "Two points.")
  )
})

test_that("directions can hold code", {
  homework = c("```{r, directions = TRUE}", "# your code here", "```")
  expect_equal(built("assign", homework), c("```{r}", "# your code here", "```"))
  expect_equal(built("soln", homework), character(0))
})

test_that("a tag set to FALSE is in every document, without the tag", {
  homework = c("Q1", "```{r, solution = FALSE}", "starter = 1", "```")
  for (type in c("assign", "soln", "rubric")) {
    expect_equal(built(type, homework), c("Q1", "```{r}", "starter = 1", "```"))
  }
})

test_that("text outside chunks is not touched", {
  prose = c("---", "title: Basis", "---", "", "", "On the basis of  x,", "",
            "", "", "  emphasis: solution = 5  ", "", "")
  for (type in c("assign", "soln", "rubric")) {
    expect_equal(built(type, prose), prose)
  }
})

test_that("a removed chunk leaves one blank line behind", {
  solution = c("```{r, solution = TRUE}", "x = 1", "```")

  expect_equal(built("assign", "Before", "", solution, "", "After"),
               c("Before", "", "After"))
  expect_equal(built("assign", "Before", "", solution, "", solution, "", "After"),
               c("Before", "", "After"))
  expect_equal(built("assign", "Before", "", "", solution, "", "", "", "After"),
               c("Before", "", "After"))
})

test_that("a removed chunk leaves nothing at the start or end", {
  solution = c("```{r, solution = TRUE}", "x = 1", "```")

  expect_equal(built("assign", solution, "", "After"), "After")
  expect_equal(built("assign", "Before", "", solution), "Before")
  expect_equal(built("assign", "Before", "", solution, ""), "Before")
  expect_equal(built("assign", solution), character(0))
})

test_that("blank lines away from removed chunks stay as they were", {
  solution = c("```{r, solution = TRUE}", "x = 1", "```")
  expect_equal(
    built("assign", "One", "", "", "Two", "", solution, "", "Three", "", "", "Four"),
    c("One", "", "", "Two", "", "Three", "", "", "Four")
  )
})

test_that("paragraphs on both sides of a removed chunk stay separate", {
  expect_equal(
    built("assign", "Before", "```{r, solution = TRUE}", "x = 1", "```", "After"),
    c("Before", "", "After")
  )
})

test_that("a tagged asis chunk without text leaves no gap", {
  expect_equal(
    built("soln", "Before", "", "```{asis, solution = TRUE}", "", "```", "", "After"),
    c("Before", "", "After")
  )
})

test_that("blank lines inside a kept chunk stay next to a removed one", {
  expect_equal(
    built("soln", "```{asis, solution = TRUE}", "a", "", "b", "```",
          "```{r, directions = TRUE}", "```"),
    c("a", "", "b")
  )
})

test_that("a rubric is only wanted when a chunk is tagged with it", {
  wants_rubric = function(...) has_rubric(find_chunks(c(...), "hw00-main.Rmd"))
  expect_false(wants_rubric("Text"))
  expect_false(wants_rubric("```{r, rubric = FALSE}", "```"))
  expect_true(wants_rubric("```{r, rubric = TRUE}", "```"))
})
