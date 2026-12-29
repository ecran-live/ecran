# @ecran/brand

Ecran's face, kept in one place for every platform to draw from: the
mark, the word, the font and the colours.

## What is here

| | |
|---|---|
| `brand.json` | The colours, the mark's numbers, the word and its font, the lockup's proportions. Written by hand; everything else follows from it. |
| `wordmark.json` | The word `ecran` as outlines, made from the font. |
| `svg/` | The drawings (below). |
| `fonts/` | Comfortaa, a variable font (weights 300 to 700), and its licence, `OFL.txt`. |
| `src/` | The same for TypeScript: `colours`, `violets`, `states`, `fold`, `wordmark`, `drawings`. |
| `scripts/` | What makes the outlines, writes the drawings and renders them as PNG. |
| `others/` | The marks of others that an app must show, each its owner's own file, unchanged: no part of Ecran's face, and not under Ecran's licence. `tmdb.svg` is TMDB's logo ("Primary short (blue)" of TMDB's own page of logos), which TMDB's terms ask an app that shows its data to show, smaller than the app's own mark. |

### The drawings

| File | What |
|---|---|
| `svg/tile.svg` | The mark on its ground: the icon. |
| `svg/mark.svg` | The mark alone, white, on nothing: for a dark ground of the platform's own. |
| `svg/wordmark-on-dark.svg`, `svg/wordmark-on-light.svg` | The word alone, white or ink. |
| `svg/lockup-on-dark.svg`, `svg/lockup-on-light.svg` | The tile and the word right of it. |

Every one of them is plain shapes: a rounded rectangle, one linear
gradient, filled paths. No text, no mask, no filter, no stroke, no
transform, so the simplest renderer draws them as a browser does.

## The mark

"The fold": a play triangle folded along its horizontal middle, white
above the fold and white at 58% below it, on a ground that runs from
violet at the top left to indigo at the bottom right.

In the tile's 256 units the triangle's corners are at (88, 60),
(206, 128) and (88, 196); its outline stands 7 units out from them,
which rounds the corners; the fold is the line y = 128; the tile's own
corners have a radius of 56.

## The word

`ecran`, in lowercase, in Comfortaa Bold. In running text the product is
written Ecran; lowercase is the wordmark only.

**The word is never drawn in a fallback font.** A platform draws it from
the outlines here, or from the font file here, and from nothing else.
That is why the outlines are kept in the repository: no build needs a
font tool, and no device needs the font installed.

## The colours

| Name | Value | Where |
|---|---|---|
| `violet` | `#8b5cf6` | the ground's top left; the accent |
| `indigo` | `#4338ca` | the ground's bottom right |
| `white` | `#ffffff` | the mark; the word on a dark ground |
| `ink` | `#15152a` | the word on a light ground |

The violet stands 4.23 to 1 from `white` and from `ink` alike, which is
under what small words need (4.5 to 1) on either ground. So a face that
writes takes two more from it (`violets` in `brand.json`):

| Name | Value | Where |
|---|---|---|
| `deeper` | `#724fe7` | the ground of a button with white words on it |
| `lighter` | `#b495f9` | a link on a dark ground; on a light one a link is `indigo` |

And three for a state, each once for a light ground and once for a dark
one (`states`). A state is never said by its colour alone: a shape and a
word go with it.

| Name | On light | On dark | What it says |
|---|---|---|---|
| `good` | `#047857` | `#34d399` | what is well |
| `heed` | `#a14908` | `#fbbf24` | what asks to be heeded |
| `fault` | `#b91c1c` | `#f87171` | what went wrong |

## Changing it

```bash
pnpm --filter @ecran/brand make:wordmark   # wordmark.json, from the font; needs HarfBuzz
pnpm --filter @ecran/brand make:svg        # svg/, from brand.json and wordmark.json
pnpm --filter @ecran/brand render          # dist/png/, to look at; needs rsvg-convert
pnpm --filter @ecran/brand test
```

Change `brand.json`, then run `make:svg`. Run `make:wordmark` first when
the word, the font's file or its weight changed. The test fails while
the files in `svg/` are not what the code draws, or while `wordmark.json`
names another font file than the one in `fonts/`.

The scripts run on Node's own reading of TypeScript, so they need Node
22.6 or newer. `make:wordmark` needs HarfBuzz's command-line tools
(`hb-info`, `hb-shape`, `hb-vector`) and `render` needs `rsvg-convert`;
on macOS, `brew install harfbuzz librsvg`. Neither is needed to build or
to test.

The PNG files are not kept: a platform that needs an image draws it from
the SVG when it is built.

## Licences

The drawings and the code are under the Apache License 2.0, as the rest
of the repository. Comfortaa is by The Comfortaa Project Authors, under
the SIL Open Font License 1.1 (`fonts/OFL.txt`); its file is kept here
as its authors published it.
