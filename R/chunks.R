# Finding chunks and their tags -------------------------------------------------
#
# A homework is read line by line. Only two places can tag a chunk: its header,
# such as ```{r, solution = TRUE}, and the option lines at its top, such as
# #| solution: true. Prose and code are never searched for tags.
#
# A tag that is misread hands a solution to students, so anything that looks
# like a tag but cannot be read as one stops with its line number.

# A chunk header as knitr defines it. The groups are everything up to the end of
# the engine name, the fence (indentation and backticks), the backticks, the
# engine name, and the options.
chunk_header = "^(([\t >]*(```+))\\s*\\{([a-zA-Z0-9_]+))((?: *[ ,].*)?)\\}\\s*$"

# An option line such as "#| echo: false", with any engine's comment characters.
# The groups are the comment characters, the spaces after them, and the option.
option_line = "^([\t >]*[^[:alnum:][:space:]|>]{1,3} ?\\|)(\\s*)(.*)$"

# An option written as "name = value" or as "name: value"
r_option = "^\\s*([A-Za-z.][A-Za-z0-9._]*)\\s*=(?!=)\\s*(.*?)\\s*$"
yaml_option = "^([A-Za-z][A-Za-z0-9._-]*)\\s*:(?:\\s+(.*?))?\\s*$"

# Engines that show their contents, which may be an example of a tagged chunk
display_engines = c("asis", "comment", "embed", "verbatim")

# Find every chunk in a homework
#
# Returns a list with, for each chunk, the lines of its opening and closing
# fences (`start` and `end`), its `tag` (NA when it has none), and the `lines` to
# write in a document that keeps the chunk, where the tag has been removed.
# `source` is the file name used in error messages.
find_chunks = function(x, source) {
  headers = match_groups(chunk_header, plain_spaces(x))
  starts = which(lengths(headers) > 0)
  backticks = nchar(vapply(headers[starts], `[`, "", 4))
  trimmed = sub("\\s+$", "", x)

  chunks = list()
  outside = rep(TRUE, length(x))
  for (start in starts) {
    # A header inside the previous chunk is part of its contents
    if (!outside[start]) next

    header = headers[[start]]
    end = which(trimmed == header[3] & seq_along(x) > start)[1]

    # Contents can only hold headers with a shorter fence. A header with a fence
    # this long means that the closing one was forgotten.
    next_chunk = starts[starts > start & backticks >= nchar(header[4])][1]
    if (is.na(end) || (!is.na(next_chunk) && next_chunk < end)) {
      stop_at(source, start, "this chunk is never closed. Its closing fence ",
              "needs the same indentation and number of backticks as its ",
              "opening one.")
    }

    chunk = read_chunk(x[start:end], header, start, source)
    if (header[5] == "asis" && !is.na(chunk$tag)) {
      check_end(trimmed, header[3], end, source)
    }
    chunks[[length(chunks) + 1]] = chunk
    outside[start:end] = FALSE
  }

  check_lookalikes(x, outside, source)
  chunks
}

# Read one chunk, given all of its lines
read_chunk = function(x, header, start, source) {
  body = x[-c(1, length(x))]
  engine = header[5]
  in_header = read_header_options(header[6], start, source)
  in_body = read_option_lines(body, start, source)
  at_top = attr(in_body, "at_top")
  if (!engine %in% display_engines) {
    check_misplaced(body, at_top, start, source)
  }

  options = c(in_header, unlist(in_body, recursive = FALSE))
  on = vapply(options, function(option) isTRUE(option$tag), NA)
  tag = unique(option_names(options)[on])
  if (length(tag) > 1) {
    stop_at(source, start, "a chunk can have only one tag, but this one has ",
            paste0("`", tag, "`", collapse = " and "), ".")
  }

  if (!any(is_tag(options))) {
    check_label(options, source)
  } else {
    if (length(tag) == 1) {
      check_fences(body, header[3], start, source)
    }
    if (engine == "asis") {
      check_nested(body, start, source)
    }
    if (engine == "asis" && !has_other_options(options)) {
      # Without options, an asis chunk is only text
      x = trim_blank_lines(body[seq_along(body) > at_top])
    } else {
      x = remove_tags(x, header[2], in_header, in_body)
    }
  }

  list(
    start = start,
    end = start + length(body) + 1L,
    tag = if (length(tag) == 1) tag else NA_character_,
    lines = x
  )
}


# Reading options ---------------------------------------------------------------

# An option is a list with its `name` (empty for a chunk label), its `value`, the
# `text` it was written as, its `line`, whether it `continues` the option line
# above it, and its `tag`: TRUE or FALSE when it is a tag that is on or off, and
# NA when it is not a tag.

# The options in a chunk header, separated by commas
read_header_options = function(text, line, source) {
  split = split_options(text)
  options = lapply(split$parts, read_option, pattern = r_option, line = line)

  unread = resembles_tag(options) |
    (mentions_tag(split$bare, "(=(?!=)|:)") & !is_tag_name(option_names(options)))
  if (any(unread) || (!split$balanced && mentions_tag(text, "="))) {
    stop_at(source, line, "the tag in this chunk header could not be read. ",
            "Write it like {r, solution = TRUE}, with a comma between options.")
  }
  mark_tags(options, source)
}

# The option lines at the top of a chunk, as a list with the options of each. A
# line holds one option in YAML style (name: value), or any number in R style
# (name = value, name = value).
read_option_lines = function(body, start, source) {
  matched = match_groups(option_line, plain_spaces(body))
  is_option = lengths(matched) > 0
  at_top = sum(cumprod(is_option | is_blank(body)))
  rows = which(is_option & seq_along(body) <= at_top)
  indents = nchar(vapply(matched[rows], `[`, "", 3))

  lines = vector("list", length(rows))
  depth = 0
  for (i in seq_along(rows)) {
    line = start + rows[i]
    text = matched[[rows[i]]][4]

    if (grepl(yaml_option, text, perl = TRUE)) {
      continues = indents[i] > indents[1]
      options = list(read_option(text, yaml_option, line, continues))
      unread = !continues && !is_tag_name(options[[1]]$name) &&
        mentions_tag(drop_quoted(options[[1]]$value), ":(\\s|$)")
    } else {
      split = split_options(text)
      # A line can be the middle of a value, such as a vector with a line for each
      # of its elements
      options = lapply(split$parts, read_option, pattern = r_option, line = line,
                       continues = depth > 0)
      unread = split$balanced &&
        any(resembles_tag(options) |
              (mentions_tag(split$bare, "=(?!=)") & !is_tag_name(option_names(options))))
      depth = max(0, depth + split$depth)
    }

    if (unread) {
      stop_at(source, line, "the tag in this option line could not be read. ",
              "Give it a line of its own, like #| solution: true.")
    }
    lines[[i]] = mark_tags(options, source)
  }

  structure(lines, rows = rows, at_top = at_top)
}

read_option = function(text, pattern, line, continues = FALSE) {
  matched = match_groups(pattern, text)[[1]]
  named = length(matched) > 0
  list(
    name = if (named) matched[2] else "",
    value = if (named) matched[3] else trimws(text),
    text = text,
    line = line,
    continues = continues
  )
}

mark_tags = function(options, source) {
  lapply(options, function(option) {
    option$tag = read_tag(option, source)
    option
  })
}

read_tag = function(option, source) {
  value = sub("\\s+#.*$", "", option$value)
  value = switch(
    tolower(gsub("^[\"']|[\"']$", "", value)),
    true = , t = , yes = , on = TRUE,
    false = , f = , no = , off = FALSE,
    NA
  )

  tag = closest_tag(option$name)
  if (is.na(tag) && !is.na(value)) {
    tag = mistyped_tag(option$name)
  }
  if (is.na(tag)) {
    return(NA)
  }
  exact = option$name == tag

  # In a caption that spans lines, "Solution: a mixture" is only text
  if (option$continues && (!exact || is.na(value))) {
    return(NA)
  }
  if (!exact) {
    stop_at(source, option$line, "`", option$name, "` is not a tag. Did you ",
            "mean `", tag, "`?")
  }
  if (is.na(value)) {
    stop_at(source, option$line, "`", tag, "` must be TRUE or FALSE, not `",
            option$value, "`.")
  }
  value
}

# The tag that a name is, or another form of
closest_tag = function(name) {
  tags = c(solution = "solution", soln = "solution", sol = "solution",
           direction = "directions", rubric = "rubric")
  unname(tags[sub("s$", "", tolower(name))])
}

is_tag_name = function(name) {
  !is.na(closest_tag(name))
}

# The tag that a name is with a typing mistake, or two in the longer ones. The
# options of knitr and Quarto are not that close to a tag.
mistyped_tag = function(name) {
  tags = names(tag_documents)
  mistakes = utils::adist(tolower(name), tags)
  tags[mistakes <= ifelse(nchar(tags) > 6, 2, 1)][1]
}

# Options without a name that start like a tag, such as `solution true`
resembles_tag = function(options) {
  pattern = paste0("^[\"'`]?([A-Za-z]++)[\"'`]?\\s*",
                   "(?:[:=<(]|(?i:true|false|t|f|yes|no|on|off)$)")
  vapply(options, function(option) {
    word = match_groups(pattern, option$value)[[1]][2]
    !nzchar(option$name) && !option$continues && !is.na(word) &&
      (is_tag_name(word) || !is.na(mistyped_tag(word)))
  }, NA)
}

# Is there a tag name followed by a sign, as if it were meant to be a tag?
mentions_tag = function(x, sign) {
  pattern = paste0("(?i)\\b(solutions?|soln|directions?|rubrics?)\\s*", sign)
  grepl(pattern, x, perl = TRUE)
}

option_names = function(options) {
  vapply(options, function(option) option$name, "")
}

is_tag = function(options) {
  !is.na(vapply(options, function(option) option$tag, NA))
}

has_other_options = function(options) {
  any(!is_tag(options) & !option_names(options) %in% c("", "label"))
}


# Catching mistakes ---------------------------------------------------------------

# knitr only reads option lines at the top of a chunk, so it ignores a tag that
# is further down
check_misplaced = function(body, at_top, start, source) {
  matched = match_groups(option_line, body)
  below = seq_along(body) > at_top & lengths(matched) > 0
  for (row in which(below)) {
    name = sub("\\s*[:=].*$", "", matched[[row]][4])
    if (grepl("[:=]", matched[[row]][4]) && name %in% names(tag_documents)) {
      stop_at(source, start + row, "`", name, "` only works at the top of a ",
              "chunk, before any code.")
    }
  }
}

# A chunk without a tag that has the name of one, such as ```{r solution}
check_label = function(options, source) {
  for (option in options) {
    if (!nzchar(option$name) && !option$continues && is_tag_name(option$value)) {
      stop_at(source, option$line, "`", option$value, "` is only the name of this ",
              "chunk. Write `", closest_tag(option$value), " = TRUE` to tag it, or ",
              "give it another name.")
    }
  }
}

# A code block with the same fence as the chunk that it is in. knitr takes the end
# of the block for the end of the chunk, and what comes after it for text.
check_fences = function(body, fence, start, source) {
  row = which(startsWith(body, fence) & !startsWith(body, paste0(fence, "`")))[1]
  if (!is.na(row)) {
    stop_at(source, start + row, "this code block ends the chunk around it, so ",
            "everyone would see the rest of that chunk. Give the chunk more ",
            "backticks than the code block, like ````{asis, solution = TRUE}.")
  }
}

# The same mistake with a code block that has no language. Its first fence looks
# like the end of the chunk, but then there is code right after it, and the next
# fence comes right after code too.
check_end = function(x, fence, end, source) {
  after = x[-seq_len(end)]
  row = which(startsWith(after, fence))[1]
  if (!is.na(row) && row > 1 && after[row] == fence &&
      !is_blank(after[1]) && !is_blank(after[row - 1])) {
    stop_at(source, end, "it is not clear if the chunk ends here. If it does, ",
            "leave the next line empty. If this is a code block inside the chunk, ",
            "give the chunk more backticks, like ````{asis, solution = TRUE}.")
  }
}

# The text of an asis chunk can have chunks in it, but only one tag can decide
# where they go. The empty lines in front keep the line numbers right.
check_nested = function(body, start, source) {
  for (chunk in find_chunks(c(character(start), body), source)) {
    if (!is.na(chunk$tag)) {
      stop_at(source, chunk$start, "a chunk with a tag cannot be inside another ",
              "one. End the outer chunk before it.")
    }
  }
}

# A tag in something that knitr does not see as a chunk: its header has no closing
# brace, goes on in the next line, or has a list marker in front of it. Headers in
# double braces are examples that Quarto only shows.
check_lookalikes = function(x, outside, source) {
  fence = "^(?:[\t >]*(?:```|~~~)|[^`]*(?:`+|~~~+)\\s*\\{)[^`]*$"
  rows = which(outside & grepl(fence, x, perl = TRUE) & !grepl("{{", x, fixed = TRUE))
  for (row in rows) {
    header = x[row]
    if (grepl("\\{[^}]*$", header)) {
      header = paste(x[row:min(row + 9, length(x))], collapse = " ")
      header = sub("\\}.*$", "", header)
    }
    if (mentions_tag(plain_spaces(drop_quoted(header)), "(=(?!=)|:)")) {
      stop_at(source, row, "this looks like a tagged chunk, but it is not a ",
              "valid header, so students would see its contents. Write it like ",
              "```{r, solution = TRUE}, at the start of a line.")
    }
  }
}


# Rewriting chunks ----------------------------------------------------------------

# Rewrite a chunk without its tag. `opening` is the header up to its options.
remove_tags = function(x, opening, in_header, in_body) {
  kept = option_text(in_header)
  x[1] = paste0(opening, sub("[\\s,]+$", "", kept, perl = TRUE), "}")

  empty = integer(0)
  for (i in seq_along(in_body)) {
    if (!any(is_tag(in_body[[i]]))) next
    row = attr(in_body, "rows")[i] + 1
    kept = trimws(option_text(in_body[[i]]))
    if (nzchar(kept)) {
      x[row] = sub(option_line, paste0("\\1 "), x[row], perl = TRUE)
      x[row] = paste0(x[row], kept)
    } else {
      empty = c(empty, row)
    }
  }
  if (length(empty) > 0) x[-empty] else x
}

# The options that are not tags, as they were written
option_text = function(options) {
  kept = options[!is_tag(options)]
  paste(vapply(kept, function(option) option$text, ""), collapse = ",")
}


# Helpers -------------------------------------------------------------------------

# Split options at the commas that are not inside quotes or brackets. Also
# returns each part with quoted and bracketed text blanked out (`bare`), how many
# brackets were left open (`depth`), and whether every quote and bracket was
# closed (`balanced`).
split_options = function(text) {
  characters = strsplit(text, "")[[1]]
  outside = logical(length(characters))
  depth = 0
  quote = ""

  for (i in seq_along(characters)) {
    character = characters[i]
    if (nzchar(quote)) {
      escaped = i > 1 && characters[i - 1] == "\\"
      if (character == quote && !escaped) quote = ""
    } else if (character %in% c("\"", "'", "`")) {
      quote = character
    } else if (character %in% c("(", "[", "{")) {
      depth = depth + 1
    } else if (character %in% c(")", "]", "}")) {
      depth = depth - 1
    } else {
      outside[i] = depth == 0
    }
  }

  commas = which(outside & characters == ",")
  first = c(1, commas + 1)
  last = c(commas - 1, length(characters))
  characters[!outside] = " "

  list(
    parts = substring(text, first, last),
    bare = substring(paste(characters, collapse = ""), first, last),
    depth = depth,
    balanced = depth == 0 && !nzchar(quote)
  )
}

# Text that was copied from a web page or a chat can have spaces that only look
# like the normal ones
plain_spaces = function(x) {
  gsub("(?!\t)\\h", " ", x, perl = TRUE)
}

drop_quoted = function(x) {
  gsub("\"[^\"]*\"|'[^']*'", "", x)
}

is_blank = function(x) {
  grepl("^[\t >]*$", x)
}

trim_blank_lines = function(x) {
  text = which(!is_blank(x))
  if (length(text) == 0) character(0) else x[min(text):max(text)]
}

# The whole match and each group, for every element of `x`
match_groups = function(pattern, x) {
  regmatches(x, regexec(pattern, x, perl = TRUE))
}

stop_at = function(source, line, ...) {
  stop(source, ", line ", line, ": ", ..., call. = FALSE)
}
