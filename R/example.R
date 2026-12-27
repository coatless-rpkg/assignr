#' Get the path of an example homework
#'
#' The package comes with example homework to try [assignr()] on:
#'
#' - `hw00-main.Rmd`: a short R Markdown homework with one exercise.
#' - `hw01-main.qmd`: a Quarto homework with a data file and all three tags.
#'
#' @param x The name of an example. Leave it out to list the examples.
#'
#' @returns The path of the example, or the names of all examples when `x` is
#'   left out.
#' @export
#' @examples
#' get_example_filepath()
#'
#' get_example_filepath("hw00-main.Rmd")
get_example_filepath = function(x = NULL) {
  folders = system.file(c("example_rmd", "example_qmd"), package = "assignr")
  files = list.files(folders, pattern = "-main\\.[Rq]md$", full.names = TRUE)
  files = files[order(basename(files))]
  examples = basename(files)
  if (is.null(x)) {
    return(examples)
  }

  if (length(x) != 1 || !x %in% examples) {
    stop("There is no example `", paste(x, collapse = ", "), "`. Choose one of: ",
         paste(examples, collapse = ", "), ".", call. = FALSE)
  }
  files[examples == x]
}
