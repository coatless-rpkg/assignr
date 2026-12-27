# Create a homework folder that is deleted when the test ends. Every argument is
# a file: its name is the path, and its value the lines to write.
local_homework = function(..., env = parent.frame()) {
  dir = withr::local_tempdir(.local_envir = env)
  files = list(...)
  for (path in names(files)) {
    dir.create(file.path(dir, dirname(path)), showWarnings = FALSE, recursive = TRUE)
    writeLines(enc2utf8(files[[path]]), file.path(dir, path), useBytes = TRUE)
  }
  dir
}
