# Build the drawings in man/figures and the icons in pkgdown/favicon
#
# Run this from the root of the package after changing a file in tools/figures:
#
#   Rscript tools/figures/build.R
#
# It needs the packages rsvg and magick, for the PNG and ICO files.

read_source = function(file) {
  readLines(file.path("tools", "figures", file), encoding = "UTF-8")
}

# Write a drawing with its styles inside, because an image on a page cannot load
# a style sheet. Only the colors that the drawing uses are kept.
build_drawing = function(name, mode, output, extra) {
  drawing = read_source(paste0(name, ".svg"))
  classes = regmatches(drawing, gregexpr('(?<=class=")[^"]*', drawing, perl = TRUE))
  classes = unlist(strsplit(unlist(classes), " "))

  colors = read_source(paste0(mode, ".css"))
  selector = sub("^\\.([a-z0-9-]+) .*$", "\\1", colors)
  styles = c(colors[selector %in% classes], unlist(lapply(extra, read_source)))

  start = grep(">", drawing, fixed = TRUE)[1]
  drawing = append(drawing, c("  <style>", paste0("    ", styles), "  </style>"), start)
  writeLines(enc2utf8(drawing), file.path("man", "figures", output), useBytes = TRUE)
}

dir.create("man/figures", showWarnings = FALSE, recursive = TRUE)
for (mode in c("light", "dark")) {
  suffix = if (mode == "dark") "-dark" else ""
  build_drawing("logo", mode, paste0("logo", suffix, ".svg"), NULL)
  build_drawing("logo", mode, paste0("logo-animated", suffix, ".svg"), "logo-animated.css")
  rsvg::rsvg_png(
    file.path("man", "figures", paste0("logo", suffix, ".svg")),
    file.path("man", "figures", paste0("logo", suffix, ".png")),
    width = 480
  )

  drawings = setdiff(list.files("tools/figures", "\\.svg$"), c("logo.svg", "favicon.svg"))
  for (name in sub("\\.svg$", "", drawings)) {
    build_drawing(name, mode, paste0(name, "-", mode, ".svg"), "text.css")
  }
}

# Icons. pkgdown puts every file in this folder at the root of the site.
icons = file.path("pkgdown", "favicon")
dir.create(icons, showWarnings = FALSE, recursive = TRUE)
file.copy(file.path("tools", "figures", "favicon.svg"), icons, overwrite = TRUE)
draw_icon = function(size) {
  magick::image_read(rsvg::rsvg_png(file.path(icons, "favicon.svg"), width = size))
}
save_icon = function(image, file) {
  magick::image_write(image, file.path(icons, file), format = tools::file_ext(file))
}

save_icon(draw_icon(96), "favicon-96x96.png")
save_icon(c(draw_icon(16), draw_icon(32), draw_icon(48)), "favicon.ico")
save_icon(draw_icon(192), "web-app-manifest-192x192.png")
save_icon(draw_icon(512), "web-app-manifest-512x512.png")
# Phones show this one on a square, so it needs a background
apple = magick::image_blank(180, 180, "white")
save_icon(magick::image_composite(apple, draw_icon(148), offset = "+16+16"), "apple-touch-icon.png")
writeLines(
  c('{',
    '  "name": "assignr",',
    '  "short_name": "assignr",',
    '  "icons": [',
    '    { "src": "web-app-manifest-192x192.png", "sizes": "192x192", "type": "image/png" },',
    '    { "src": "web-app-manifest-512x512.png", "sizes": "512x512", "type": "image/png" }',
    '  ],',
    '  "theme_color": "#1d2f50",',
    '  "background_color": "#ffffff",',
    '  "display": "browser"',
    '}'),
  file.path(icons, "site.webmanifest")
)
