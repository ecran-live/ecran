// Draws the drawings in svg/ as PNG files, into dist/png/.
//
//   pnpm --filter @ecran/brand render             every drawing, 256 and 1024 high
//   pnpm --filter @ecran/brand render 512 96      at the heights given
//
// Needs rsvg-convert (librsvg) on the PATH. The files are named
// <drawing>-<height>.png and are not kept in the repository: a platform
// that needs an image draws it from the SVG when it is built.

import { execFileSync } from 'node:child_process';
import { mkdirSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const root = new URL('../', import.meta.url);
const from = new URL('svg/', root);
const to = new URL('dist/png/', root);

const asked = process.argv.slice(2).map(Number);
if (asked.some((height) => !Number.isInteger(height) || height <= 0)) {
  console.error('render: a height is a whole number of pixels');
  process.exit(2);
}
const heights = asked.length > 0 ? asked : [256, 1024];

mkdirSync(to, { recursive: true });
for (const name of readdirSync(from).filter((file) => file.endsWith('.svg'))) {
  for (const height of heights) {
    const png = `${name.slice(0, -'.svg'.length)}-${height}.png`;
    execFileSync('rsvg-convert', [
      '--height',
      String(height),
      '--keep-aspect-ratio',
      fileURLToPath(new URL(name, from)),
      '--output',
      fileURLToPath(new URL(png, to)),
    ]);
    console.log(`dist/png/${png}`);
  }
}
