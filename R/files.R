# Files that go with a document -------------------------------------------------
#
# A document is copied together with the files that it mentions. Everything else
# in the homework folder may be private (grades, answer keys), so it stays there
# unless `include_files` lists it.
#
# The names of files count too. Main files and what is made from them are never
# copied, and documents that are named after answers never reach students.

main_file = "^(.+)-main\\.(rmd|qmd)$"

# Documents that can have tagged chunks, so they are built like the main file
child_types = "\\.(rmd|qmd|rmarkdown|md|markdown|txt)$"

# Other documents and code, as opposed to data and images
document_types = paste0("\\.(ipynb|rnw|r|py|jl|sql|sas|do|html?|pdf|docx?|odt|rtf|",
                        "pptx?|key|tex|typ|zip)$")

is_child = function(files) {
  grepl(child_types, files, ignore.case = TRUE)
}

is_document = function(files) {
  is_child(files) | grepl(document_types, files, ignore.case = TRUE)
}

# Main files, and everything that is made from them: documents, notebooks,
# figures, and backups. `files` are all the files in the homework folder.
is_generated = function(files) {
  main = grep(main_file, basename(files), ignore.case = TRUE, value = TRUE)
  homework = escape(unique(sub(main_file, "\\1", main, ignore.case = TRUE)))

  patterns = c(
    # Named after a main file in this folder, with any extension
    if (length(homework) > 0) {
      paste0("(^|/)(", paste(homework, collapse = "|"),
             ")-(main|assign|soln|rubric)([^[:alnum:]-]|$)")
    },
    # Made from a main file that is somewhere else
    paste0("-main([^[:alnum:]][^/]*)?", document_types),
    # Websites and books, and the results that Quarto keeps for them
    "(^|/)_(site|book|freeze)/"
  )
  grepl(paste(patterns, collapse = "|"), files, ignore.case = TRUE)
}

# Files with a name that says that they have answers, such as "hw00-key.pdf" and
# "HW1Solutions.R", but not "resolution.pdf" or "keyboard.csv"
has_answers = function(files, words = answer_words) {
  names = sub("\\.[^./]*$", "", files)
  names = gsub("([a-z])([A-Z])", "\\1 \\2", names, perl = TRUE)
  split = strsplit(tolower(names), "[^a-z]+", perl = TRUE)
  vapply(split, function(name) any(name %in% words), NA)
}

rubric_words = c("rubric", "rubrics")
answer_words = c("solution", "solutions", "soln", "sol", "answer", "answers",
                 "answerkey", "key", rubric_words)

# Documents that the readers of another document (`type`) should not get, going by
# their name. Data and images are fine when the document uses them.
is_secret = function(files, type) {
  words = switch(type, assign = answer_words, soln = rubric_words)
  is_document(files) & has_answers(files, words)
}

# Everything in a homework folder that could go with a document, as paths from
# that folder
homework_files = function(dir) {
  files = sort_files(list.files(dir, recursive = TRUE))
  files[!is_generated(files)]
}

# In the same order everywhere, whatever the language of the computer
sort_files = function(files) {
  files[order(enc2utf8(files), method = "radix")]
}

# Is this a path out of the homework folder?
leaves_folder = function(path) {
  grepl("^([/~]|[A-Za-z]:)|(^|/)\\.\\.(/|$)", path)
}

# The files listed in `include_files`, which can also name folders. A folder
# brings no files that are named after answers. Those have to be listed.
included_files = function(include, dir) {
  if (is.null(include)) {
    return(character(0))
  }
  if (!is.character(include) || anyNA(include) || !all(nzchar(include))) {
    stop("`include_files` must be the names of files or folders.", call. = FALSE)
  }

  files = homework_files(dir)
  found = lapply(include, function(path) {
    listed = gsub("\\", "/", path, fixed = TRUE)
    if (leaves_folder(listed)) {
      stop("`include_files` takes paths inside the homework folder, such as ",
           "`data/fuel.csv`, not `", path, "`.", call. = FALSE)
    }
    listed = sub("/+$", "", sub("^(\\./+)+", "", listed))
    if (listed %in% c("", ".")) {
      return(files[!has_answers(files)])
    }

    inside = files[startsWith(files, paste0(listed, "/"))]
    if (!all(has_answers(inside))) {
      return(inside[!has_answers(inside)])
    }
    on_disk = file.path(dir, listed)
    is_folder = dir.exists(on_disk)
    is_hidden = grepl("(^|/)\\.", listed)
    if (listed %in% files || (is_hidden && file.exists(on_disk) && !is_folder)) {
      return(listed)
    }

    reason = if (!file.exists(on_disk)) {
      paste0("there is no file or folder `", path, "` in ", normalizePath(dir), ".")
    } else if (length(inside) > 0) {
      paste0("`", path, "` only has files that are named after answers. List the ",
             "ones that students may have.")
    } else if (is_folder && length(list.files(on_disk, recursive = TRUE)) == 0) {
      paste0("there are no files in `", path, "`.")
    } else {
      paste0("`", path, "` is never copied. Main files and what is made from them ",
             "can hold solutions.")
    }
    stop("`include_files`: ", reason, call. = FALSE)
  })
  unique(unlist(found))
}

# The files that the lines of a document mention
mentioned_files = function(x, files) {
  # A web address can end in the name of a file
  address = "(?<![A-Za-z0-9+.-])[A-Za-z0-9+.-]+://[^\\s\"'<>)]*"
  text = gsub(address, " ", paste(x, collapse = "\n"), perl = TRUE)
  mentioned = logical(length(files))
  # Longer paths go first and are taken out of the text, so that a mention of
  # "data/fuel.csv" is not read as one of "fuel.csv" too
  for (i in order(-nchar(files))) {
    pattern = path_pattern(files[i])
    if (grepl(pattern, text, perl = TRUE)) {
      mentioned[i] = TRUE
      text = gsub(pattern, "\n", text, perl = TRUE)
    }
  }
  files[mentioned]
}

# A regular expression for a path as documents write it: with either slash, with
# its spaces encoded in a link, or in pieces, as in file.path("data", "fuel.csv")
path_pattern = function(path) {
  pattern = gsub(" ", "(?: |%20)", escape(path), fixed = TRUE)
  pattern = gsub("/", "(?:/+|\\\\{1,2}|/?[\"']\\s*,\\s*[\"']/?)", pattern, fixed = TRUE)

  # A name such as "notes" may be an ordinary word, so it needs quotes
  if (!grepl("[./]", path)) {
    return(paste0("(?<=[\"'])", pattern, "(?=[\"'])"))
  }
  paste0("(?i)(?<![\\p{L}\\p{N}_.-])", pattern, "(?![\\p{L}\\p{N}_-]|\\.[\\p{L}\\p{N}])")
}

# Text as a regular expression that matches it
escape = function(x) {
  gsub("([][{}()+*^$|\\\\?.])", "\\\\\\1", x)
}

# Folders that a document reads although some of their files were left out. Code
# such as list.files("data") then works with fewer files, and gives no error.
incomplete_folders = function(x, copied, left_out) {
  text = paste(x, collapse = "\n")
  for (path in copied) {
    text = gsub(path_pattern(path), "", text, perl = TRUE)
  }

  folders = unique(c(dirname(left_out), sub("/.*$", "", left_out)))
  folders = setdiff(folders, c(".", left_out))
  used = logical(length(folders))
  for (i in order(-nchar(folders))) {
    pattern = paste0("[\"'](\\./)?", escape(folders[i]), "(/[^\"'/\n]*)?[\"']")
    used[i] = grepl(pattern, text, perl = TRUE)
    text = gsub(pattern, "", text, perl = TRUE)
  }
  folders[used]
}

# Collect the files that go with a document
#
# `x` holds the lines of the document, `type` says which one it is, `extension`
# is that of the main file, and `include` has the files to always add. Child
# documents are built like the main file, because their solutions would reach
# students otherwise. Returns a list with
#
# - `copy`: the files to copy,
# - `documents`: the lines of each child document to write,
# - `chunks`: the chunks in the child documents,
# - `held_back`: files that are not copied because of their name,
# - `left_out`: all other files in the homework folder, and
# - `folders`: folders that the document reads although files in them are left out.
collect_files = function(x, type, dir, extension, include = character(0)) {
  files = homework_files(dir)
  found = c(include, files[is_automatic(files, extension)])
  held_back = character(0)
  read = character(0)
  documents = list()
  chunks = list()

  repeat {
    found = union(found, mentioned_files(x, files))
    held_back = union(held_back, found[is_secret(found, type)])
    found = setdiff(found, held_back)
    is_settings = grepl("^_[^/]*\\.ya?ml$", found)
    unread = setdiff(found[is_child(found) | is_settings], read)
    if (length(unread) == 0) break

    for (path in unread) {
      lines = read_child(file.path(dir, path), path)
      if (is_child(path)) {
        in_child = find_chunks(lines, path)
        built = build_document(lines, in_child, type)
        if (!identical(built, lines)) documents[[path]] = built
        chunks = c(chunks, in_child)
        lines = built
      }
      x = c(x, lines)
    }
    read = c(read, unread)
  }
  check_children(x, dir)

  left_out = setdiff(files, c(found, held_back))
  list(
    copy = sort_files(setdiff(found, names(documents))),
    documents = documents,
    chunks = chunks,
    held_back = sort_files(held_back),
    left_out = left_out,
    folders = incomplete_folders(x, found, left_out)
  )
}

# The lines of a child document. A text file without any chunks is data, which
# has nothing to build and can have any encoding.
read_child = function(file, path) {
  if (grepl("\\.txt$", path, ignore.case = TRUE)) {
    x = readLines(file, warn = FALSE)
    if (!any(grepl("```", x, fixed = TRUE, useBytes = TRUE))) {
      return(character(0))
    }
  }
  read_text(file, path)
}

# A child document in another folder is not built. It is read from where it is, with
# its solutions.
check_children = function(x, dir) {
  brings_in = grep("child|include", x, value = TRUE)
  words = "(?<=[\"'])[^\"']+(?=[\"'])|[^\\s\"'<>(){}\\[\\],]+"
  paths = unlist(regmatches(brings_in, gregexpr(words, brings_in, perl = TRUE)))
  paths = unique(gsub("\\\\+", "/", paths))

  for (path in paths[is_child(paths) & leaves_folder(paths)]) {
    is_absolute = grepl("^([/~]|[A-Za-z]:)", path)
    file = if (is_absolute) path.expand(path) else file.path(dir, path)
    if (!file.exists(file)) next
    tags = vapply(find_chunks(read_text(file, path), path), function(chunk) chunk$tag, "")
    if (!all(is.na(tags))) {
      stop("`", path, "` has tags, but it is not in the homework folder, so its ",
           "solutions would stay in. Move it to that folder.", call. = FALSE)
    }
  }
}

# Files that R Markdown or Quarto reads without a mention in the document
is_automatic = function(files, extension) {
  if (is_quarto(extension)) {
    files == "_brand.yml" | startsWith(files, "_extensions/")
  } else {
    files == "_output.yml"
  }
}

# Read a text file as UTF-8. `source` is the name to use in error messages.
read_text = function(file, source) {
  x = readLines(file, encoding = "UTF-8", warn = FALSE)
  invalid = which(!validUTF8(x))[1]
  if (!is.na(invalid)) {
    stop_at(source, invalid, "this is not UTF-8 text. Save the file with UTF-8 ",
            "encoding and try again.")
  }
  sub("^\ufeff", "", x)
}

# Zip a folder. The zip file goes inside it, and holds the folder itself so that
# it unzips to one place.
zip_folder = function(dir) {
  dir = normalizePath(dir)
  zip_file = file.path(dir, paste0(basename(dir), ".zip"))
  unlink(zip_file)

  files = list.files(dir, recursive = TRUE, all.files = TRUE)
  zip::zip(zip_file, file.path(basename(dir), files), root = dirname(dir))
  invisible(zip_file)
}
