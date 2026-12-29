import brand from '../brand.json' with { type: 'json' };
import { colours } from './colours.ts';
import { fold, foldPaths } from './fold.ts';
import { movePath, n } from './path.ts';
import { inkHeight, inkWidth, wordmark } from './wordmark.ts';

/**
 * The drawings in `svg/`, each as the text of its file.
 *
 * They are made of plain shapes only (a rounded rectangle, one linear
 * gradient, filled paths): no text, no mask, no filter, no stroke, no
 * transform. The simplest renderer draws them as a browser does.
 */

function svg(viewBox: string, body: string[]): string {
  return [`<svg xmlns="http://www.w3.org/2000/svg" viewBox="${viewBox}">`, ...body, '</svg>', ''].join('\n');
}

/** The tile's ground: violet at the top left to indigo at the bottom right. */
function ground(): string[] {
  return [
    '  <defs>',
    '    <linearGradient id="ground" x1="0" y1="0" x2="1" y2="1">',
    `      <stop offset="0" stop-color="${colours.violet}"/>`,
    `      <stop offset="1" stop-color="${colours.indigo}"/>`,
    '    </linearGradient>',
    '  </defs>',
    `  <rect width="${n(fold.side)}" height="${n(fold.side)}" rx="${n(fold.tileCorner)}" fill="url(#ground)"/>`,
  ];
}

/** The fold's two halves, where they stand in the tile. */
function halves(): string[] {
  const { upper, lower } = foldPaths();
  return [
    `  <path d="${upper}" fill="${colours.white}"/>`,
    `  <path d="${lower}" fill="${colours.white}" fill-opacity="${n(fold.lowerOpacity)}"/>`,
  ];
}

const square = `0 0 ${n(fold.side)} ${n(fold.side)}`;

/** The fold alone, white, on nothing: for a dark ground of the platform's own. */
function mark(): string {
  return svg(square, halves());
}

/** The fold on its ground: the icon. */
function tile(): string {
  return svg(square, [...ground(), ...halves()]);
}

/** The word alone, its box the letters' own. */
function word(fill: string): string {
  const { left, top } = wordmark.ink;
  return svg(`${n(left)} ${n(top)} ${n(inkWidth)} ${n(inkHeight)}`, [`  <path d="${wordmark.path}" fill="${fill}"/>`]);
}

/** The tile and, right of it, the word, its middle on the line of the fold. */
function lockup(fill: string): string {
  const { wordHeight, gap } = brand.lockup;
  const scale = wordHeight / inkHeight;
  const left = fold.side + gap;
  const top = fold.foldY - wordHeight / 2;
  const placed = movePath(wordmark.path, (x, y) => [
    left + (x - wordmark.ink.left) * scale,
    top + (y - wordmark.ink.top) * scale,
  ]);
  const width = left + inkWidth * scale;
  return svg(`0 0 ${n(width)} ${n(fold.side)}`, [...ground(), ...halves(), `  <path d="${placed}" fill="${fill}"/>`]);
}

/** Every drawing, by the name of its file in `svg/`. */
export const drawings: Record<string, string> = {
  'mark.svg': mark(),
  'tile.svg': tile(),
  'wordmark-on-dark.svg': word(colours.white),
  'wordmark-on-light.svg': word(colours.ink),
  'lockup-on-dark.svg': lockup(colours.white),
  'lockup-on-light.svg': lockup(colours.ink),
};
