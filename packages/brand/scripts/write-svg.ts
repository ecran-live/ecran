// Writes the drawings in svg/ from brand.json and wordmark.json.
//
//   pnpm --filter @ecran/brand make:svg
//
// Run after either of those two files changes. The test fails while the
// files in svg/ are not what this would write.

import { mkdirSync, writeFileSync } from 'node:fs';
import { drawings } from '../src/drawings.ts';

const folder = new URL('../svg/', import.meta.url);
mkdirSync(folder, { recursive: true });
for (const [name, text] of Object.entries(drawings)) {
  writeFileSync(new URL(name, folder), text);
  console.log(`svg/${name}`);
}
