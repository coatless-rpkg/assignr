# Logo and drawings

This folder holds the sources of the logo, the icons, and the drawings on the
site. Edit the files here, never the copies in `man/figures` and
`pkgdown/favicon`. Then build them from the root of the package:

```sh
Rscript tools/figures/build.R
```

The script needs the R packages rsvg and magick.

| File | What it holds |
|---|---|
| `logo.svg`, `favicon.svg` | the logo, and a simpler version for browser tabs |
| `workflow.svg`, `tag-anatomy.svg`, `folder.svg` | the drawings on the site |
| `light.css`, `dark.css` | the colors, with the same class names in both |
| `text.css` | the fonts and sizes of the text in the drawings |
| `logo-animated.css` | the animation of the logo |

A new `.svg` file in this folder becomes two files in `man/figures`:
`name-light.svg` and `name-dark.svg`. In a vignette, use the light one. The site
swaps it for the dark one when a reader changes to dark mode.

## Colors

Blue, orange, and green mean the same thing everywhere: directions, solution, and
rubric. They can be told apart with the common kinds of color blindness, and no
drawing relies on color alone.

## Lettering

The letters in the logo are drawn as shapes, so it needs no font. They come from
Zilla Slab Bold, which is available under the SIL Open Font License. The "r" is
drawn by hand.
