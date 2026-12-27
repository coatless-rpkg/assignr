collected = function(dir, type = "assign", ..., include = character(0),
                     extension = "Rmd") {
  collect_files(c(...), type, dir, extension, include)
}

# Mentioned files ------------------------------------------------------------------

test_that("a file is mentioned when its path is in the document", {
  files = c("data/fuel.csv", "helpers.R", "img/tank.png", "refs.bib", "other.csv")
  x = c("---", "bibliography: refs.bib", "---", "![A tank](./img/tank.png)",
        "```{r}", "source('helpers.R')", "read.csv(\"data/fuel.csv\")", "```")
  expect_setequal(mentioned_files(x, files), files[1:4])
  expect_equal(mentioned_files("Nothing here.", files), character(0))
  expect_equal(mentioned_files(x, character(0)), character(0))
})

test_that("a path can be put together from pieces", {
  files = c("data/raw/fuel.csv", "fuel.csv")
  path = "data/raw/fuel.csv"
  expect_equal(mentioned_files("file.path(\"data\", \"raw\", \"fuel.csv\")", files), path)
  expect_equal(mentioned_files("here::here('hw00', 'data','raw','fuel.csv')", files), path)
  expect_equal(mentioned_files("paste0(\"data/\", \"raw/fuel.csv\")", files), path)
  expect_equal(mentioned_files("\"data\\\\raw\\\\fuel.csv\"", files), path)
  expect_equal(mentioned_files("../hw00/data/raw/fuel.csv", files), path)
})

test_that("only whole names count", {
  expect_equal(mentioned_files("data.csv", c("a.csv", "data.csv")), "data.csv")
  expect_equal(mentioned_files("x.csv.gz", c("x.csv", "x.csv.gz")), "x.csv.gz")
  expect_length(mentioned_files("my-x.csv, old_x.csv, v2.x.csv, x.csvy", "x.csv"), 0)
  expect_equal(mentioned_files("Open x.csv.", "x.csv"), "x.csv")
})

test_that("a file of the same name in another folder is not mentioned", {
  files = c("answers.csv", "data/answers.csv", "private/answers.csv")
  expect_equal(mentioned_files("data/answers.csv", files), "data/answers.csv")
  expect_equal(mentioned_files("Save it as answers.csv", files), "answers.csv")
  expect_equal(mentioned_files("Save it as answers.csv", files[-1]), character(0))
})

test_that("names can have spaces, symbols, and any script", {
  korean = "\ud55c\uae00.csv"
  files = c("my data (1).csv", "data (1).csv", korean, "\uae00.csv")
  expect_equal(mentioned_files("read.csv('my data (1).csv')", files), files[1])
  expect_equal(mentioned_files("[Data](my%20data%20(1).csv)", files), files[1])
  expect_equal(mentioned_files(paste0("read.csv('", korean, "')"), files), korean)
})

test_that("a name without an extension only counts in quotes", {
  expect_length(mentioned_files("Find the solution.", "solution"), 0)
  expect_equal(mentioned_files("scan('measurements')", "measurements"), "measurements")
  expect_equal(mentioned_files("scan(\"data/heights\")", "data/heights"), "data/heights")
})

test_that("web addresses are not mentions", {
  files = c("answers.pdf", "fuel.csv", "grades.csv")
  x = c("See https://stat.example.edu/hw00/grades.csv or", "[this](http://example.org/answers.pdf).",
        "read.csv(\"fuel.csv\") # from https://example.org")
  expect_equal(mentioned_files(x, files), "fuel.csv")
})

# Files in a homework folder -------------------------------------------------------

test_that("main files and what is made from them are not part of the homework", {
  homework = c("helpers.R", "hw00-data.csv", "hw00-main-part-1.Rmd", "img/water-main.png",
               "q1-soln.Rmd", "random-assign.R")
  generated = c(
    "hw00-main.Rmd", "old/hw01-main.qmd",
    # Built documents, by this version and by others
    "hw00-assign.zip", "hw00-assign/data/fuel.csv", "hw00/hw00-soln/hw00-soln.Rmd",
    "HW00-Rubric.docx", "hw01-soln.pdf",
    # What R Markdown, Quarto, and editors leave behind
    "hw00-main.nb.html", "hw00-main.knit.md", "hw00-main_files/figure-html/plot.png",
    "hw00-main_cache/html/a.rdb", "_freeze/hw00-main/execute-results/html.json",
    "_site/search.json", "hw00-main.Rmd~", "hw00-main.Rmd.bak",
    # A main file that is no longer there
    "hw07-main.html", "hw07-main-old.docx"
  )
  files = as.list(stats::setNames(rep("", 23), c(homework, generated)))
  dir = do.call(local_homework, files)
  expect_equal(homework_files(dir), homework)
})

test_that("a name can say that a file has answers", {
  answers = c("solutions.pdf", "hw00-solution.docx", "hw00_soln.R", "old/rubric.pdf",
              "answers.R", "hw1-answer-key.pdf", "key.xlsx", "hw1sol.pdf", "HW1Solutions.py",
              "MidtermKey.pdf", "solutions/part1.R", "salt-solution.csv", "SOLUTION.PNG")
  expect_equal(answers[!has_answers(answers)], character(0))

  others = c("resolution.pdf", "keyboard.csv", "monkey.png", "solver.R", "unanswered.csv",
             "slides.key", "helpers.R")
  expect_equal(others[has_answers(others)], character(0))
})

test_that("names of files can be in any script", {
  files = c("caf\u00e9.png", "\uacfc\uc81c.csv")
  dir = do.call(local_homework, as.list(stats::setNames(c("", ""), files)))
  expect_equal(homework_files(dir), files)
})

# Files that are listed --------------------------------------------------------------

test_that("include_files can list files and folders", {
  dir = local_homework("a.csv" = "", "data/b.csv" = "", "data/raw/c.csv" = "",
                       "database.csv" = "", ".Rprofile" = "")
  expect_equal(included_files(NULL, dir), character(0))
  expect_equal(included_files("a.csv", dir), "a.csv")
  expect_equal(included_files("./a.csv", dir), "a.csv")
  expect_equal(included_files(".Rprofile", dir), ".Rprofile")
  expect_setequal(included_files("data", dir), c("data/b.csv", "data/raw/c.csv"))
  expect_equal(included_files("data\\raw", dir), "data/raw/c.csv")
  expect_setequal(included_files(c("data/", "a.csv", "data/b.csv"), dir),
                  c("a.csv", "data/b.csv", "data/raw/c.csv"))
})

test_that("include_files = \".\" adds everything that is not generated", {
  dir = local_homework("a.csv" = "", "data/b.csv" = "", "hw00-main.Rmd" = "",
                       "hw00-soln/a.csv" = "")
  expect_setequal(included_files(".", dir), c("a.csv", "data/b.csv"))

  dir = local_homework("hw00-main.Rmd" = "")
  expect_equal(included_files(".", dir), character(0))
})

test_that("files named after answers have to be listed one by one", {
  dir = local_homework("a.csv" = "", "key.xlsx" = "", "data/b.csv" = "",
                       "data/salt-solution.csv" = "", "answers/a.csv" = "")
  expect_equal(included_files(".", dir), c("a.csv", "data/b.csv"))
  expect_equal(included_files("data", dir), "data/b.csv")
  expect_equal(included_files("data/salt-solution.csv", dir), "data/salt-solution.csv")
  expect_error(included_files("answers", dir),
               "`answers` only has files that are named after answers", fixed = TRUE)
})

test_that("include_files stops when it cannot do what it was asked", {
  dir = local_homework("hw00/hw00-main.Rmd" = "", "hw00/hw00-soln/hw00-soln.Rmd" = "",
                       "other/x.csv" = "")
  hw00 = file.path(dir, "hw00")
  expect_error(included_files("x.csv", hw00),
               "`include_files`: there is no file or folder `x.csv` in", fixed = TRUE)
  expect_error(included_files("../other/x.csv", hw00),
               "inside the homework folder, such as `data/fuel.csv`, not `../other/x.csv`",
               fixed = TRUE)
  expect_error(included_files("..\\other\\x.csv", hw00),
               "inside the homework folder", fixed = TRUE)
  expect_error(included_files(file.path(dir, "other"), hw00),
               "inside the homework folder", fixed = TRUE)
  expect_error(included_files("hw00-main.Rmd", hw00),
               "`hw00-main.Rmd` is never copied", fixed = TRUE)
  expect_error(included_files("hw00-soln", hw00),
               "`hw00-soln` is never copied", fixed = TRUE)
  expect_error(included_files(TRUE, hw00), "`include_files` must be", fixed = TRUE)
  expect_error(included_files("", hw00), "`include_files` must be", fixed = TRUE)

  dir.create(file.path(hw00, "empty"))
  expect_error(included_files("empty", hw00), "there are no files in `empty`", fixed = TRUE)
})

# Collecting files for a document ------------------------------------------------------

test_that("each document gets the files that it mentions", {
  dir = local_homework("hw00-main.Rmd" = "", "data/fuel.csv" = "", "key.csv" = "",
                       "grades.csv" = "")
  found = collected(dir, "assign", "read.csv('data/fuel.csv')")
  expect_equal(found$copy, "data/fuel.csv")
  expect_equal(found$left_out, c("grades.csv", "key.csv"))

  found = collected(dir, "soln", "read.csv('data/fuel.csv')", "read.csv('key.csv')")
  expect_equal(found$copy, c("data/fuel.csv", "key.csv"))
  expect_equal(found$left_out, "grades.csv")
})

test_that("listed files are added to the ones that are mentioned", {
  dir = test_path("embeddedfiles")
  found = collected(dir, "assign", readLines(file.path(dir, "hw00-main.Rmd")))
  expect_equal(found$copy, character(0))
  expect_equal(found$left_out, c("img/testfile2.txt", "tester.txt"))

  found = collected(dir, "assign", "Text", include = included_files("img", dir))
  expect_equal(found$copy, "img/testfile2.txt")
  expect_equal(found$left_out, "tester.txt")
})

test_that("students never get a document named after its answers", {
  dir = local_homework("answers.R" = "", "key.csv" = "", "salt-solution.csv" = "",
                       "solutions.pdf" = "")
  x = c("Save your code as answers.R.", "read.csv('salt-solution.csv')")

  # Data are fine when the assignment uses them
  found = collected(dir, "assign", x, include = included_files("solutions.pdf", dir))
  expect_equal(found$copy, "salt-solution.csv")
  expect_equal(found$held_back, c("answers.R", "solutions.pdf"))
  expect_equal(found$left_out, "key.csv")

  found = collected(dir, "soln", x)
  expect_equal(found$copy, c("answers.R", "salt-solution.csv"))
  expect_equal(found$held_back, character(0))
})

test_that("documents with grading notes only go with the rubric", {
  dir = local_homework("rubric.pdf" = "", "solutions.pdf" = "")
  x = "See rubric.pdf and solutions.pdf."
  expect_equal(collected(dir, "assign", x)$copy, character(0))
  expect_equal(collected(dir, "soln", x)$copy, "solutions.pdf")
  expect_equal(collected(dir, "soln", x)$held_back, "rubric.pdf")
  expect_equal(collected(dir, "rubric", x)$copy, c("rubric.pdf", "solutions.pdf"))
})

test_that("a folder that code reads is pointed out when files in it are missing", {
  dir = local_homework("data/a.csv" = "", "data/raw/b.csv" = "", "img/plot.png" = "")
  folders = function(...) collected(dir, "assign", ...)$folders
  expect_equal(folders("list.files('data', full.names = TRUE)"), "data")
  expect_equal(folders("read.csv(paste0(\"./data/raw/\", name, \".csv\"))"), "data/raw")
  expect_equal(folders("read.csv(file.path('img', name))"), "img")

  expect_equal(folders("read.csv(file.path('data', 'a.csv'))"), character(0))
  expect_equal(folders("list.files('data')", include = included_files("data", dir)),
               character(0))
  expect_equal(folders("The data are not in the img folder."), character(0))
})

test_that("child documents get the same treatment as the main file", {
  dir = local_homework(
    "parts/one.Rmd" = c("Question 1", "", "```{r, solution = TRUE}",
                        "read.csv('key.csv')", "```"),
    "parts/two.Rmd" = c("```{r}", "read.csv('data.csv')", "```",
                        "```{r, child = 'three.qmd'}", "```"),
    "three.qmd" = "Question 3",
    "key.csv" = "", "data.csv" = ""
  )
  x = c("```{r, child = c(\"parts/one.Rmd\", \"parts/two.Rmd\")}", "```")

  found = collected(dir, "assign", x)
  expect_equal(found$documents, list("parts/one.Rmd" = "Question 1"))
  expect_equal(found$copy, c("data.csv", "parts/two.Rmd", "three.qmd"))
  expect_equal(found$left_out, "key.csv")

  found = collected(dir, "soln", x)
  expect_equal(found$documents[["parts/one.Rmd"]],
               c("Question 1", "", "```{r}", "read.csv('key.csv')", "```"))
  expect_true("key.csv" %in% found$copy)
})

test_that("a text file with chunks is a child document, whatever its extension", {
  question = c("Question 1", "", "```{r, solution = TRUE}", "42", "```")
  dir = local_homework("one.txt" = question, "two.markdown" = question, "notes.txt" = "Text")
  x = c("```{r, child = c('one.txt', 'two.markdown')}", "```", "`notes.txt` and `data.txt`")
  # Data can have another encoding
  writeBin(as.raw(c(0x63, 0xe9, 0x0a)), file.path(dir, "data.txt"))

  found = collected(dir, "assign", x)
  expect_equal(found$documents, list("one.txt" = "Question 1", "two.markdown" = "Question 1"))
  expect_equal(found$copy, c("data.txt", "notes.txt"))
})

test_that("a child document in another folder stops when it has tags", {
  dir = local_homework("bank/q1.Rmd" = c("Question 1", "```{r, solution = TRUE}", "42", "```"),
                       "bank/setup.Rmd" = "Welcome", "hw00/parts/x.csv" = "")
  hw00 = file.path(dir, "hw00")
  message = "has tags, but it is not in the homework folder"
  expect_error(collected(hw00, "assign", "```{r, child = '../bank/q1.Rmd'}", "```"),
               paste("`../bank/q1.Rmd`", message), fixed = TRUE)
  expect_error(collected(hw00, "soln", "{{< include ../bank/q1.Rmd >}}", extension = "qmd"),
               message, fixed = TRUE)
  expect_error(collected(hw00, "assign", "```{r}", paste0("#| child: ", dir, "/bank/q1.Rmd"), "```"),
               message, fixed = TRUE)
  expect_error(collected(hw00, "assign", "```{r}", "#| child: [../bank/q1.Rmd]", "```"),
               message, fixed = TRUE)
  expect_error(collected(hw00, "assign", "```{r, child = \"parts/../../bank/q1.Rmd\"}", "```"),
               message, fixed = TRUE)

  # Nothing to take out, and a link brings nothing in
  expect_equal(collected(hw00, "assign", "```{r, child = '../bank/setup.Rmd'}", "```")$copy,
               character(0))
  expect_equal(collected(hw00, "assign", "[Questions](../bank/q1.Rmd)")$copy, character(0))
})

test_that("a mistake in a child document is reported with its name", {
  dir = local_homework("one.Rmd" = c("```{r, solutions = TRUE}", "```"))
  expect_error(collected(dir, "assign", "```{r, child = 'one.Rmd'}", "```"),
               "one.Rmd, line 1: `solutions` is not a tag", fixed = TRUE)
})

test_that("files that a format reads on its own come along", {
  dir = local_homework(
    "_output.yml" = c("html_document:", "  css: style.css"),
    "_brand.yml" = "logo: logo.png",
    "_extensions/a/filter.lua" = "", "_quarto.yml" = "",
    "style.css" = "", "logo.png" = ""
  )
  expect_equal(collected(dir, "assign", "Text", extension = "Rmd")$copy,
               c("_output.yml", "style.css"))
  expect_equal(collected(dir, "assign", "Text", extension = "qmd")$copy,
               c("_brand.yml", "_extensions/a/filter.lua", "logo.png"))
})

# Reading ----------------------------------------------------------------------------------

test_that("text is read as UTF-8, whatever the line endings", {
  file = withr::local_tempfile()
  korean = "\ud55c\uae00"
  writeBin(c(as.raw(c(0xef, 0xbb, 0xbf)), charToRaw(enc2utf8(paste0(korean, "\r\n\r\nx")))), file)
  expect_identical(read_text(file, "hw00-main.Rmd"), c(korean, "", "x"))
})

test_that("text in another encoding stops", {
  file = withr::local_tempfile()
  writeBin(c(charToRaw("Text\ncaf"), as.raw(0xe9), charToRaw("\n")), file)
  expect_error(read_text(file, "hw00-main.Rmd"),
               "hw00-main.Rmd, line 2: this is not UTF-8 text", fixed = TRUE)
})

# Zip files -----------------------------------------------------------------------------------

test_that("a zip file holds one folder and not itself", {
  dir = local_homework("hw00-assign/hw00-assign.Rmd" = "Text",
                       "hw00-assign/data/fuel.csv" = "1")
  folder = file.path(dir, "hw00-assign")
  contents = c("hw00-assign/data/fuel.csv", "hw00-assign/hw00-assign.Rmd")

  zip_folder(folder)
  zip_folder(folder)
  zip_file = file.path(folder, "hw00-assign.zip")
  expect_setequal(zip::zip_list(zip_file)$filename, contents)

  out = withr::local_tempdir()
  zip::unzip(zip_file, exdir = out)
  expect_equal(readLines(file.path(out, contents[2])), "Text")
})
