# Rendering ----------------------------------------------------------------------

# The same formats in R Markdown and in Quarto
quarto_formats = c(
  html_document = "html",
  pdf_document = "pdf",
  word_document = "docx",
  odt_document = "odt",
  rtf_document = "rtf",
  md_document = "md",
  github_document = "gfm",
  beamer_presentation = "beamer",
  powerpoint_presentation = "pptx"
)

is_quarto = function(extension) {
  tolower(extension) == "qmd"
}

# Give formats the name that fits the homework, so that the same call works for
# R Markdown and for Quarto
format_names = function(formats, extension) {
  if (is_quarto(extension) && !is.null(formats) && !is.character(formats)) {
    stop("`output_format` must be the name of one or more formats for a .qmd ",
         "file, such as \"html\".", call. = FALSE)
  }
  if (!is.character(formats)) {
    return(formats)
  }

  if (is_quarto(extension)) {
    known = unname(quarto_formats[formats])
  } else {
    known = names(quarto_formats)[match(formats, quarto_formats)]
  }
  ifelse(is.na(known), formats, known)
}

has_quarto = function() {
  requireNamespace("quarto", quietly = TRUE) && !is.null(quarto::quarto_path())
}

check_renderer = function(extension) {
  if (is_quarto(extension) && !has_quarto()) {
    stop("Rendering a .qmd file needs the quarto package and Quarto itself, ",
         "from https://quarto.org. Use `render_files = FALSE` to only write ",
         "the files.", call. = FALSE)
  }
  if (!is_quarto(extension) && !rmarkdown::pandoc_available("1.12.3")) {
    stop("Rendering an .Rmd file needs pandoc, which comes with RStudio and is ",
         "also at https://pandoc.org. Use `render_files = FALSE` to only write ",
         "the files.", call. = FALSE)
  }
}

render_document = function(file, formats) {
  if (is_quarto(sub("^.*\\.", "", file))) {
    return(render_quarto(file, formats))
  }

  # rmarkdown puts the output of a file with a space in its name in the working
  # directory
  home = setwd(dirname(file))
  hooks = knitr::opts_hooks$get()
  on.exit({
    setwd(home)
    knitr::opts_hooks$restore(hooks)
  })
  knitr::opts_hooks$set(Map(stop_for_tag, names(tag_documents)))

  # The homework gets an environment of its own, so that it cannot use the
  # variables of this package by accident
  rmarkdown::render(basename(file), output_format = formats, quiet = TRUE,
                    envir = new.env(parent = globalenv()))
}

# A function that knitr calls for each chunk with the option `tag`. The documents
# have no tags left, so such a chunk is in a child document that was read from
# another place than the folder of the document, and has its solutions.
stop_for_tag = function(tag) {
  function(options) {
    if (!isFALSE(options[[tag]])) {
      stop("`", knitr::current_input(), "` still has the tag `", tag, "`, because ",
           "it was not read from the folder of this document. Move it to the ",
           "homework folder, and use its path from there.", call. = FALSE)
    }
    options
  }
}

render_quarto = function(file, formats) {
  dir = dirname(file)
  present = list.files(dir, all.files = TRUE)

  # In a folder that belongs to a Quarto website, the output would go to the
  # folder of the website. A project file of its own keeps it here. Homework that
  # brings a project file keeps its settings, and gets a profile on top of them.
  has_project = any(c("_quarto.yml", "_quarto.yaml") %in% present)
  settings = if (has_project) "_quarto-assignr.yml" else "_quarto.yml"
  on.exit({
    added = setdiff(c(settings, ".quarto", ".gitignore"), present)
    unlink(file.path(dir, added), recursive = TRUE)
  })
  writeLines(c("project:", "  type: default", "  output-dir: ."),
             file.path(dir, settings))

  render = function(...) {
    profile = if (has_project) "assignr"
    # A quiet error does not say what went wrong, so fail again out loud
    tryCatch(
      quarto::quarto_render(file, ..., profile = profile, quiet = TRUE),
      error = function(e) {
        quarto::quarto_render(file, ..., profile = profile, quiet = FALSE)
      }
    )
  }

  if (is.null(formats)) {
    render()
  }
  # One format at a time, because Quarto only makes several at once for
  # documents that have formats in their header
  for (format in formats) {
    render(output_format = format)
  }
}
