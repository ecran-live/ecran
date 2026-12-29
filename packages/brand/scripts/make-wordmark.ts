// Makes wordmark.json: the word as outlines, from the font in fonts/.
//
//   pnpm --filter @ecran/brand make:wordmark
//
// Needs HarfBuzz's tools (hb-info, hb-shape, hb-vector) on the PATH. It
// is run when the word, the font's file or its weight changes, and by
// nobody else: what it makes is kept in the repository, so that neither
// a build nor a platform ever needs the font to draw the word.
//
// HarfBuzz does what a font asks for and a hand-made outline forgets: it
// takes the weight out of a variable font, and it kerns.

import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import brand from '../brand.json' with { type: 'json' };
import { movePath } from '../src/path.ts';

interface ShapedGlyph {
  /** How far the pen moves on, and where the glyph stands from the pen. */
  ax: number;
  dx: number;
  dy: number;
  /** The glyph's own box: its left, its top (y up), its width, and its height as a negative number. */
  xb: number;
  yb: number;
  w: number;
  h: number;
}

const root = new URL('../', import.meta.url);
const { text, font, weight } = brand.wordmark;
const file = fileURLToPath(new URL(font, root));
const variations = `--variations=wght=${weight}`;

function run(tool: string, args: string[]): string {
  return execFileSync(tool, args, { encoding: 'utf8' });
}

const unitsPerEm = Number(/(\d+)/.exec(run('hb-info', ['--show-upem', file]))?.[1]);
if (!Number.isInteger(unitsPerEm)) {
  throw new Error('hb-info did not say how many units the font has to the em');
}

// Where each glyph stands, kerned, in the font's units (y up).
const glyphs: ShapedGlyph[] = JSON.parse(
  run('hb-shape', [variations, '--output-format=json', '--show-extents', file, text]),
);
let pen = 0;
const ink = { left: Infinity, top: Infinity, right: -Infinity, bottom: -Infinity };
for (const glyph of glyphs) {
  const x = pen + glyph.dx + glyph.xb;
  const y = glyph.dy + glyph.yb;
  ink.left = Math.min(ink.left, x);
  ink.right = Math.max(ink.right, x + glyph.w);
  // From y up to y down: the top of the tallest glyph is the least y.
  ink.top = Math.min(ink.top, -y);
  ink.bottom = Math.max(ink.bottom, -(y + glyph.h));
  pen += glyph.ax;
}

// The outlines, one path a glyph, already where the shaping put them.
const drawn = run('hb-vector', [variations, '--margin=0', '--precision=2', file, text]);
if (!drawn.includes('scale(1,-1)')) {
  throw new Error('hb-vector no longer draws with y up; the flip below would be wrong');
}
const paths = [...drawn.matchAll(/<path d="([^"]+)"/g)].map((match) => match[1]);
if (paths.length !== glyphs.length) {
  throw new Error(`${glyphs.length} glyphs shaped, ${paths.length} drawn`);
}
const path = movePath(paths.join(''), (x, y) => [x, -y]);

const outline = {
  text,
  font: {
    family: 'Comfortaa',
    file: font,
    sha256: createHash('sha256').update(readFileSync(file)).digest('hex'),
    weight,
  },
  unitsPerEm,
  advance: pen,
  ink,
  path,
};
writeFileSync(new URL('wordmark.json', root), `${JSON.stringify(outline, null, 2)}\n`);
console.log(
  `wordmark.json: "${text}", ${glyphs.length} glyphs, ${ink.right - ink.left} by ${ink.bottom - ink.top} units`,
);
