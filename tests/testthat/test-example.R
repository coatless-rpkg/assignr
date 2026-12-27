test_that("examples can be listed and found", {
  expect_equal(get_example_filepath(), c("hw00-main.Rmd", "hw01-main.qmd"))
  expect_equal(basename(get_example_filepath("hw00-main.Rmd")), "hw00-main.Rmd")
  expect_true(file.exists(get_example_filepath("hw01-main.qmd")))
})

test_that("unknown examples stop with the ones there are", {
  expect_error(get_example_filepath("hw99-main.Rmd"),
               "Choose one of: hw00-main.Rmd, hw01-main.qmd", fixed = TRUE)
  expect_error(get_example_filepath(""), "Choose one of")
  expect_error(get_example_filepath(".."), "Choose one of")
})

test_that("every example builds", {
  out = withr::local_tempdir()
  for (example in get_example_filepath()) {
    suppressMessages(folders <- assignr(get_example_filepath(example), out, render_files = FALSE))
    expect_true(all(dir.exists(folders)))
  }

  # The Quarto example shows all three tags and brings a data file
  expect_named(folders, c("assign", "soln", "rubric"))
  expect_true(all(file.exists(file.path(folders, "data", "commute.csv"))))
  assignment = readLines(file.path(folders[["assign"]], "hw01-assign.qmd"))
  expect_false(any(grepl("aggregate|points|Walking", assignment)))
})
