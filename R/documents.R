# Building documents ------------------------------------------------------------

# The documents that each tag appears in. Text, and chunks without a tag, appear
# in all of them.
tag_documents = list(
  directions = "assign",
  solution = c("soln", "rubric"),
  rubric = "rubric"
)

# The lines of one document (`type` is "assign", "soln", or "rubric"), given the
# lines of the main file and its chunks
build_document = function(x, chunks, type) {
  lines = as.list(x)
  blank = !nzchar(trimws(x))
  removed = logical(length(x))

  for (chunk in chunks) {
    rows = chunk$start:chunk$end
    shown = is.na(chunk$tag) || type %in% tag_documents[[chunk$tag]]
    lines[rows] = list(character(0))
    if (shown && length(chunk$lines) > 0) {
      lines[[chunk$start]] = chunk$lines
      blank[rows] = FALSE
    } else {
      removed[rows] = TRUE
    }
  }

  # Replace each removed chunk, and the blank lines around it, with one blank
  # line. The start and the end of the document need none.
  gaps = rle(removed | blank)
  last = cumsum(gaps$lengths)
  first = last - gaps$lengths + 1
  for (gap in which(gaps$values)) {
    rows = first[gap]:last[gap]
    if (!any(removed[rows])) next
    lines[rows] = list(character(0))
    if (first[gap] > 1 && last[gap] < length(x)) lines[[first[gap]]] = ""
  }

  as.character(unlist(lines))
}

has_rubric = function(chunks) {
  any(vapply(chunks, function(chunk) identical(chunk$tag, "rubric"), NA))
}
