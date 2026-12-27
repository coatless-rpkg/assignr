#' Build the documents for a homework
#'
#' Write a homework once, with its solutions and grading notes in the same file.
#' `assignr()` turns that file into the documents that students and graders get,
#' renders them, and packs each one in a zip file with the data and images it
#' needs.
#'
#' @param file The homework: an R Markdown or Quarto file with a name that ends
#'   in `-main.Rmd` or `-main.qmd`.
#' @param output_dir The folder to write to. The default is a folder in the
#'   working directory with the name of the homework, so `hw00-main.Rmd` is
#'   written to `hw00`.
#' @param output_format The formats to render. Either kind of homework takes the
#'   names from R Markdown (`"html_document"`) and from Quarto (`"html"`). R
#'   Markdown homework takes any `output_format` of [rmarkdown::render()].
#' @param assign_file,soln_file,rubric_file Whether to build the assignment, the
#'   solution, and the rubric. A rubric is only built when a chunk has the
#'   `rubric` tag.
#' @param zip_files Whether to add a zip file to each folder.
#' @param render_files Whether to render the documents. With `FALSE`, only the
#'   `.Rmd` or `.qmd` files are written, which is much faster.
#' @param include_files Files and folders to copy into every document's folder,
#'   even though the document does not mention them, as paths from the folder of
#'   the homework. With `"."`, the whole folder is copied. Files that are named
#'   after answers have to be listed one by one.
#'
#' @returns The path of the folder for each document, invisibly, as a character
#'   vector with the names `assign`, `soln`, and `rubric`.
#'
#' @section Tags:
#' A tag is a chunk option that decides which documents a chunk is in. Text
#' outside of chunks is in all of them.
#'
#' | **Chunk option**    | **Assignment** | **Solution** | **Rubric** |
#' |:--------------------|:--------------:|:------------:|:----------:|
#' | none                | yes            | yes          | yes        |
#' | `directions = TRUE` | yes            | no           | no         |
#' | `solution = TRUE`   | no             | yes          | yes        |
#' | `rubric = TRUE`     | no             | no           | yes        |
#'
#' Tags work in the chunk header, as in `{r, solution = TRUE}`, and on a line of
#' their own at the top of a chunk, as in `#| solution: true`. To tag text
#' instead of code, put it in a chunk with the `asis` engine, such as
#' `{asis, solution = TRUE}`. The documents get the text without the chunk
#' around it.
#'
#' No document keeps the tags themselves. A tag that is misspelled, or is not
#' `TRUE` or `FALSE`, stops the build with its line number.
#'
#' @section Files:
#' Each document gets a folder of its own inside `output_dir`, such as
#' `hw00-assign`, `hw00-soln`, and `hw00-rubric`. **Building a homework again
#' replaces these folders**, so make changes in the main file and not in them.
#'
#' Data, images, and other files are copied into the folder of a document when
#' that document mentions their path, as in `read.csv("data/fuel.csv")`. A file
#' that only the solution mentions does not reach students. A message lists what
#' was copied and what was left out, and `include_files` adds files that are not
#' mentioned.
#'
#' The name of a file counts too. Main files, and what is made from them, are
#' never copied. Documents and code with a name such as `solutions.pdf` or
#' `answers.R` are never copied into the assignment.
#'
#' Child documents (`.Rmd`, `.qmd`, `.md`, and `.txt` files) can have tags too,
#' and get the same treatment as the main file. They have to be in the folder of
#' the homework, or in a folder inside it.
#'
#' @seealso [get_example_filepath()] for homework to try this on.
#' @export
#' @examples
#' homework = get_example_filepath("hw00-main.Rmd")
#' output = file.path(tempdir(), "hw00")
#'
#' # Write the assignment and the solution, without rendering them
#' assignr(homework, output, render_files = FALSE)
#' list.files(output, recursive = TRUE)
#'
#' # This is what students get
#' writeLines(readLines(file.path(output, "hw00-assign", "hw00-assign.Rmd")))
#'
#' @examplesIf rmarkdown::pandoc_available("1.12.3")
#' # Render the assignment as HTML only
#' assignr(homework, output, "html_document", soln_file = FALSE)
#'
#' \dontshow{
#' unlink(output, recursive = TRUE)
#' }
assignr = function(file,
                   output_dir = NULL,
                   output_format = c("html_document", "pdf_document"),
                   assign_file = TRUE,
                   soln_file = TRUE,
                   zip_files = TRUE,
                   render_files = TRUE,
                   rubric_file = TRUE,
                   include_files = NULL) {

  # Read and check everything first, so that a mistake leaves the output of an
  # earlier build as it was
  homework = read_homework(file)
  if (is.null(output_dir)) {
    output_dir = homework$name
  }
  if (!is.character(output_dir) || length(output_dir) != 1 || output_dir %in% c("", NA)) {
    stop("`output_dir` must be the path of one folder.", call. = FALSE)
  }

  types = c(
    if (assign_file) "assign",
    if (soln_file) "soln",
    if (rubric_file) "rubric"
  )
  include = included_files(include_files, homework$dir)
  documents = lapply(types, prepare_document, homework = homework, include = include)
  names(documents) = types
  if (!has_rubric(documents$rubric$chunks)) {
    documents$rubric = NULL
  }

  types = names(documents)
  folders = file.path(output_dir, sprintf("%s-%s", homework$name, types))
  names(folders) = types
  check_folders(folders, homework)

  if (render_files) {
    output_format = format_names(output_format, homework$extension)
    check_renderer(homework$extension)
  }

  for (type in types) {
    message("Building ", basename(folders[[type]]))
    report_files(documents[[type]], type)
    document_file = write_document(documents[[type]], folders[[type]], homework)

    if (render_files) {
      render_document(document_file, output_format)
    }
    if (zip_files) {
      zip_folder(folders[[type]])
    }
  }

  invisible(folders)
}

# Read a main file and find its chunks
read_homework = function(file) {
  if (!is.character(file) || length(file) != 1 || is.na(file)) {
    stop("`file` must be the path of one file.", call. = FALSE)
  }

  source = basename(file)
  if (!grepl(main_file, source, ignore.case = TRUE)) {
    stop("`file` must be named like hw00-main.Rmd or hw00-main.qmd, not ",
         source, ".", call. = FALSE)
  }
  if (!file.exists(file)) {
    stop("`file`: there is no file ", file, ".", call. = FALSE)
  }

  lines = read_text(file, source)
  list(
    source = source,
    name = sub(main_file, "\\1", source, ignore.case = TRUE),
    extension = sub(main_file, "\\2", source, ignore.case = TRUE),
    dir = dirname(file),
    lines = lines,
    chunks = find_chunks(lines, source)
  )
}

# The folders are replaced, so there may be nothing in them but an earlier build
check_folders = function(folders, homework) {
  home = paste0(normalizePath(homework$dir, "/"), "/")
  for (folder in folders[file.exists(folders)]) {
    if (!dir.exists(folder)) {
      stop("`output_dir`: ", folder, " is a file, and building would delete it. ",
           "Move it to another folder first.", call. = FALSE)
    }
    if (startsWith(home, paste0(normalizePath(folder, "/"), "/"))) {
      stop("`output_dir`: replacing ", folder, " would delete the folder that ",
           "holds ", homework$source, ".", call. = FALSE)
    }

    files = list.files(folder, all.files = TRUE, no.. = TRUE)
    built = paste0(basename(folder), c(".rmd", ".qmd", ".zip"))
    if (length(files) > 0 && !any(tolower(files) %in% tolower(built))) {
      stop("`output_dir`: ", folder, " has files that are not from an earlier ",
           "build, and building would delete them. Move them to another folder ",
           "first.", call. = FALSE)
    }
  }
}

# Work out the lines of a document and the files that go with it
prepare_document = function(type, homework, include) {
  lines = build_document(homework$lines, homework$chunks, type)
  files = collect_files(lines, type, homework$dir, homework$extension, include)
  files$chunks = c(homework$chunks, files$chunks)
  c(list(lines = lines), files)
}

# Write a document and its files to a new folder. Returns the document's path. The
# document goes first, because it marks the folder as one that can be replaced.
write_document = function(document, folder, homework) {
  if (unlink(folder, recursive = TRUE) != 0) {
    stop("Could not replace ", folder, ". Is one of its files open?", call. = FALSE)
  }
  dir.create(folder, recursive = TRUE)

  main = paste0(basename(folder), ".", homework$extension)
  texts = c(stats::setNames(list(document$lines), main), document$documents)
  for (path in names(texts)) {
    to = file.path(folder, path)
    dir.create(dirname(to), showWarnings = FALSE, recursive = TRUE)
    writeLines(enc2utf8(texts[[path]]), to, useBytes = TRUE)
  }

  for (path in document$copy) {
    to = file.path(folder, path)
    dir.create(dirname(to), showWarnings = FALSE, recursive = TRUE)
    if (!file.copy(file.path(homework$dir, path), to, copy.date = TRUE)) {
      stop("Could not copy ", path, " to ", folder, ".", call. = FALSE)
    }
  }

  file.path(folder, main)
}

# Say what happened to the files. Everything that was copied is listed, so that
# nothing private gets away unseen.
report_files = function(document, type) {
  copied = c(document$copy, names(document$documents))
  if (length(copied) > 0) {
    message("  Copied: ", paste(copied, collapse = ", "))
  }
  if (length(document$held_back) > 0) {
    message("  Held back: ", paste(document$held_back, collapse = ", "),
            ". Rename a file if students may have it.")
  }
  if (length(document$left_out) > 0) {
    # `include_files` adds a file to every document, so it is the wrong advice for
    # one that students should not get
    advice = switch(
      type,
      assign = "Use `include_files` to add files.",
      soln = "A file is added when a solution chunk mentions it.",
      rubric = "A file is added when a rubric chunk mentions it."
    )
    message("  Left out: ", shorten(document$left_out), ". ", advice)
  }
  for (folder in document$folders) {
    message("  Check the folder ", folder, ". The document reads from it, but not ",
            "all of its files were copied.")
  }
}

shorten = function(files, max = 10) {
  more = length(files) - max
  paste0(
    paste(files[seq_len(min(length(files), max))], collapse = ", "),
    if (more > 0) paste0(", and ", more, " more")
  )
}
