# Build without rendering, which test-render.R covers
build = function(file, ..., render_files = FALSE) {
  suppressMessages(assignr(file, ..., render_files = render_files))
}

contents = function(dir) {
  sort(list.files(dir, recursive = TRUE, all.files = TRUE), method = "radix")
}

tagged = c(
  "Question", "",
  "```{asis, directions = TRUE}", "Write below.", "```", "",
  "```{r, solution = TRUE}", "answer = 1", "```", "",
  "```{asis, rubric = TRUE}", "One point.", "```"
)

test_that("one file becomes an assignment, a solution, and a rubric", {
  dir = local_homework("hw00-main.Rmd" = tagged)
  out = withr::local_tempdir()
  folders = build(file.path(dir, "hw00-main.Rmd"), out)

  expect_equal(folders, c(assign = file.path(out, "hw00-assign"),
                          soln = file.path(out, "hw00-soln"),
                          rubric = file.path(out, "hw00-rubric")))
  expect_equal(contents(folders[["assign"]]), c("hw00-assign.Rmd", "hw00-assign.zip"))

  lines = function(type) readLines(file.path(out, paste0("hw00-", type), paste0("hw00-", type, ".Rmd")))
  expect_equal(lines("assign"), c("Question", "", "Write below."))
  expect_equal(lines("soln"), c("Question", "", "```{r}", "answer = 1", "```"))
  expect_equal(lines("rubric"),
               c("Question", "", "```{r}", "answer = 1", "```", "", "One point."))
})

test_that("Quarto homework stays Quarto", {
  dir = local_homework("hw00-main.qmd" = tagged)
  folders = build(file.path(dir, "hw00-main.qmd"), dir, zip_files = FALSE)
  expect_equal(contents(folders[["assign"]]), "hw00-assign.qmd")
})

test_that("documents can be turned off", {
  dir = local_homework("hw00-main.Rmd" = tagged, "hw01-main.Rmd" = tagged[1:9])
  hw00 = file.path(dir, "hw00-main.Rmd")
  expect_named(build(hw00, dir, assign_file = FALSE), c("soln", "rubric"))
  expect_named(build(hw00, dir, soln_file = FALSE), c("assign", "rubric"))
  expect_named(build(hw00, dir, rubric_file = FALSE), c("assign", "soln"))

  # Homework without a rubric never gets the document
  expect_named(build(file.path(dir, "hw01-main.Rmd"), dir), c("assign", "soln"))
})

test_that("a rubric is also made when only a child document has notes for it", {
  dir = local_homework("hw00-main.Rmd" = c("```{r, child = 'part.Rmd'}", "```"),
                       "part.Rmd" = tagged)
  folders = build(file.path(dir, "hw00-main.Rmd"), dir)
  expect_named(folders, c("assign", "soln", "rubric"))
  expect_true("One point." %in% readLines(file.path(folders[["rubric"]], "part.Rmd")))
})

test_that("calls written for earlier versions still work", {
  dir = local_homework("hw00-main.Rmd" = tagged)
  folders = build(file.path(dir, "hw00-main.Rmd"), file.path(dir, "out"),
                  "html_document", TRUE, FALSE, FALSE, render_files = FALSE)
  expect_equal(contents(folders[["assign"]]), "hw00-assign.Rmd")
  expect_false("soln" %in% names(folders))
})

test_that("output goes to a folder named after the homework", {
  dir = local_homework("stat432-hw01-main.Rmd" = tagged, "stat432-hw02-main.Rmd" = tagged)
  withr::local_dir(dir)
  build("stat432-hw01-main.Rmd", zip_files = FALSE)
  build("stat432-hw02-main.Rmd", zip_files = FALSE)
  expect_true(file.exists("stat432-hw01/stat432-hw01-assign/stat432-hw01-assign.Rmd"))
  expect_true(file.exists("stat432-hw02/stat432-hw02-assign/stat432-hw02-assign.Rmd"))
})

test_that("files that are not homework stop", {
  dir = local_homework("hw00-main.Rmd" = "", "hw00-main.R" = "", "remain.Rmd" = "")
  expect_error(build(file.path(dir, "missing-main.Rmd")), "there is no file")
  expect_error(build(file.path(dir, "remain.Rmd")),
               "must be named like hw00-main.Rmd or hw00-main.qmd, not remain.Rmd",
               fixed = TRUE)
  expect_error(build(file.path(dir, "hw00-main.R")), "must be named like")
  expect_error(build(c("hw00-main.Rmd", "hw01-main.Rmd")), "one file")
  expect_error(build(NULL), "one file")
})

test_that("a mistake anywhere leaves earlier output alone", {
  dir = local_homework("hw00-main.Rmd" = tagged, "part.Rmd" = c("```{r, soln = TRUE}", "```"))
  hw00 = file.path(dir, "hw00-main.Rmd")
  build(hw00, dir)
  before = contents(dir)

  expect_error(build(hw00, dir, include_files = "missing.csv"), "missing.csv")
  writeLines(c(tagged, "```{r, solution = TRUE}"), hw00)
  expect_error(build(hw00, dir), "hw00-main.Rmd, line 14: this chunk is never closed")
  # Only the solution uses the child, but the assignment is not written either
  writeLines(c("New", "```{r, child = 'part.Rmd', solution = TRUE}", "```"), hw00)
  expect_error(build(hw00, dir), "part.Rmd, line 1: `soln` is not a tag")

  expect_equal(contents(dir), before)
  expect_equal(readLines(file.path(dir, "hw00-assign", "hw00-assign.Rmd"))[1], "Question")
})

test_that("building again replaces the earlier output", {
  dir = local_homework("hw00-main.Rmd" = c(tagged, "`data/fuel.csv`"), "data/fuel.csv" = "1",
                       "grades.csv" = "")
  hw00 = file.path(dir, "hw00-main.Rmd")
  build(hw00, dir)
  before = contents(dir)
  writeLines("", file.path(dir, "hw00-assign", "stale.csv"))

  # The output is next to the homework, and must not be copied into itself
  build(hw00, dir, include_files = ".")
  build(hw00, dir)
  expect_equal(contents(dir), before)
})

test_that("a build never deletes the homework itself", {
  dir = local_homework("hw00-assign/hw00-main.Rmd" = tagged, "hw01-soln/a/hw01-main.Rmd" = tagged)
  expect_error(build(file.path(dir, "hw00-assign", "hw00-main.Rmd"), dir),
               "would delete the folder that holds hw00-main.Rmd", fixed = TRUE)
  expect_error(build(file.path(dir, "hw01-soln", "a", "hw01-main.Rmd"), dir),
               "would delete the folder that holds hw01-main.Rmd", fixed = TRUE)
  expect_equal(contents(dir), c("hw00-assign/hw00-main.Rmd", "hw01-soln/a/hw01-main.Rmd"))
})

test_that("a build never deletes a folder that it did not make", {
  dir = local_homework("hw00-main.Rmd" = tagged, "hw00-rubric/graded/alice.pdf" = "9/10")
  hw00 = file.path(dir, "hw00-main.Rmd")
  expect_error(build(hw00, dir), "hw00-rubric has files that are not from an earlier build",
               fixed = TRUE)
  expect_equal(contents(dir), c("hw00-main.Rmd", "hw00-rubric/graded/alice.pdf"))

  # Nor a file with that name
  dir2 = local_homework("hw00-main.Rmd" = tagged, "hw00-assign" = "a script")
  expect_error(build(file.path(dir2, "hw00-main.Rmd"), dir2), "hw00-assign is a file",
               fixed = TRUE)
  expect_equal(contents(dir2), c("hw00-assign", "hw00-main.Rmd"))

  # An empty folder has nothing to lose
  unlink(file.path(dir, "hw00-rubric", "graded"), recursive = TRUE)
  expect_named(build(hw00, dir), c("assign", "soln", "rubric"))
})

test_that("output_dir has to be one folder", {
  dir = local_homework("hw00-main.Rmd" = tagged)
  for (output_dir in list("", NA_character_, c("a", "b"), 1, character(0))) {
    expect_error(build(file.path(dir, "hw00-main.Rmd"), output_dir),
                 "`output_dir` must be the path of one folder", fixed = TRUE)
  }
})

test_that("files arrive unchanged, in the same place", {
  dir = local_homework("hw00-main.Rmd" = "`data/raw/x.bin` and `part.Rmd`",
                       "part.Rmd" = tagged)
  bytes = as.raw(c(0, 255, 13, 10, 26))
  dir.create(file.path(dir, "data", "raw"), recursive = TRUE)
  writeBin(bytes, file.path(dir, "data", "raw", "x.bin"))

  folder = build(file.path(dir, "hw00-main.Rmd"), dir, zip_files = FALSE)[["assign"]]
  expect_equal(contents(folder), c("data/raw/x.bin", "hw00-assign.Rmd", "part.Rmd"))
  expect_identical(readBin(file.path(folder, "data", "raw", "x.bin"), "raw", 10), bytes)
  expect_equal(readLines(file.path(folder, "part.Rmd")), c("Question", "", "Write below."))
})

test_that("a child document that is all solution is still there, but empty", {
  dir = local_homework(
    "hw00-main.Rmd" = c("```{r, child = 'part.Rmd'}", "```"),
    "part.Rmd" = c("```{r, solution = TRUE}", "1", "```")
  )
  folder = build(file.path(dir, "hw00-main.Rmd"), dir)[["assign"]]
  expect_equal(readLines(file.path(folder, "part.Rmd")), character(0))
})

test_that("output can go next to the homework", {
  dir = local_homework("hw00-main.Rmd" = tagged)
  withr::local_dir(dir)
  build("hw00-main.Rmd", ".", zip_files = FALSE)
  expect_equal(contents("."), c("hw00-assign/hw00-assign.Rmd", "hw00-main.Rmd",
                                "hw00-rubric/hw00-rubric.Rmd", "hw00-soln/hw00-soln.Rmd"))
})

test_that("any script and any line ending comes through", {
  korean = "\ud55c\uae00"
  dir = local_homework("data/x.csv" = "")
  hw00 = file.path(dir, paste0(korean, "-main.Rmd"))
  text = c(korean, "", "```{asis, directions = TRUE}", paste(korean, "2"), "```")
  writeBin(charToRaw(enc2utf8(paste0(text, "\r\n", collapse = ""))), hw00)

  folder = build(hw00, dir)[["assign"]]
  written = file.path(folder, paste0(korean, "-assign.Rmd"))
  expect_true(file.exists(written))
  bytes = readBin(written, "raw", 1000)
  expected = charToRaw(enc2utf8(paste0(korean, "\n\n", korean, " 2\n")))
  if (.Platform$OS.type != "windows") expect_identical(bytes, expected)
  expect_identical(readLines(written, encoding = "UTF-8"), c(korean, "", paste(korean, "2")))
})

test_that("the zip file has everything but itself", {
  dir = local_homework("hw00-main.Rmd" = "`data/x.csv`", "data/x.csv" = "1")
  folder = build(file.path(dir, "hw00-main.Rmd"), dir)[["assign"]]
  expect_setequal(zip::zip_list(file.path(folder, "hw00-assign.zip"))$filename,
                  c("hw00-assign/hw00-assign.Rmd", "hw00-assign/data/x.csv"))
})

test_that("messages say what was copied and what was left out", {
  dir = local_homework("hw00-main.Rmd" = "`x.csv`", "x.csv" = "", "grades.csv" = "")
  shown = capture_messages(
    assignr(file.path(dir, "hw00-main.Rmd"), dir, soln_file = FALSE, render_files = FALSE)
  )
  expect_equal(shown, c("Building hw00-assign\n", "  Copied: x.csv\n",
                        "  Left out: grades.csv. Use `include_files` to add files.\n"))

  # In the other documents, `include_files` is not the way to add a file, because
  # students would get it too
  dir = local_homework("hw00-main.Rmd" = tagged, "grades.csv" = "")
  shown = capture_messages(
    assignr(file.path(dir, "hw00-main.Rmd"), dir, assign_file = FALSE, render_files = FALSE)
  )
  expect_equal(shown, c(
    "Building hw00-soln\n",
    "  Left out: grades.csv. A file is added when a solution chunk mentions it.\n",
    "Building hw00-rubric\n",
    "  Left out: grades.csv. A file is added when a rubric chunk mentions it.\n"
  ))

  # Nothing to say about files when there are none
  dir = local_homework("hw00-main.Rmd" = "Text")
  expect_equal(
    capture_messages(assignr(file.path(dir, "hw00-main.Rmd"), dir, soln_file = FALSE,
                             render_files = FALSE)),
    "Building hw00-assign\n"
  )
})

test_that("messages point out what may be missing", {
  dir = local_homework("hw00-main.Rmd" = c("`answers.R`", "`rubric.pdf`", "list.files('data')"),
                       "answers.R" = "", "rubric.pdf" = "", "data/a.csv" = "")
  shown = capture_messages(assignr(file.path(dir, "hw00-main.Rmd"), dir, render_files = FALSE))
  folder = "  Check the folder data. The document reads from it, but not all of its files were copied.\n"
  expect_equal(shown, c(
    "Building hw00-assign\n",
    "  Held back: answers.R, rubric.pdf. Rename a file if students may have it.\n",
    "  Left out: data/a.csv. Use `include_files` to add files.\n",
    folder,
    "Building hw00-soln\n",
    "  Copied: answers.R\n",
    "  Held back: rubric.pdf. Rename a file if students may have it.\n",
    "  Left out: data/a.csv. A file is added when a solution chunk mentions it.\n",
    folder
  ))
})

test_that("only the list of files that were left out is cut short", {
  files = sprintf("%02d.csv", 1:14)
  dir = do.call(local_homework, c(list("hw00-main.Rmd" = "Text"),
                                  stats::setNames(as.list(rep("", 14)), files)))
  shown = function(...) {
    capture_messages(assignr(file.path(dir, "hw00-main.Rmd"), dir, soln_file = FALSE,
                             render_files = FALSE, ...))[2]
  }
  expect_match(shown(), paste0(paste(files[1:10], collapse = ", "), ", and 4 more."), fixed = TRUE)
  # Everything that students get is named
  expect_equal(shown(include_files = "."),
               paste0("  Copied: ", paste(files, collapse = ", "), "\n"))
})
