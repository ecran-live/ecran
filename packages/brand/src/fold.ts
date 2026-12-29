import brand from '../brand.json' with { type: 'json' };
import { n } from './path.ts';

/**
 * The mark, "the fold": a play triangle folded along its horizontal
 * middle, the half above the fold lit and the half below in shade.
 *
 * Its numbers are in the tile's own units (a square of `side`): the
 * triangle's three corners, how far its outline stands out from them
 * (which is what rounds them), the line of the fold, and how strong the
 * lower half is.
 */
export const fold = brand.fold;

/**
 * The two halves as closed paths, the rounding worked into them: lines
 * and arcs only, so that no renderer needs a mask or a stroke to draw
 * the mark.
 *
 * The triangle points right and is the same above the fold as below it:
 * its first and last corners stand one over the other, and its tip is on
 * the fold.
 */
export function foldPaths(): { upper: string; lower: string } {
  const { rounding: r, foldY } = fold;
  const [top, tip, bottom] = fold.corners;
  if (top[0] !== bottom[0] || tip[1] !== foldY || top[1] + bottom[1] !== 2 * foldY) {
    throw new Error('the triangle is not the same above the fold as below it');
  }

  // The outline is the triangle grown by r: each edge moved out by r,
  // each corner an arc of radius r about the corner itself.
  const length = Math.hypot(tip[0] - top[0], tip[1] - top[1]);
  const outX = (r * (tip[1] - top[1])) / length;
  const outY = (r * (tip[0] - top[0])) / length;
  const left = top[0] - r;
  const right = tip[0] + r;
  const arc = `A${n(r)} ${n(r)} 0 0 1`;

  const upper = [
    `M${n(left)} ${n(foldY)}`,
    `L${n(left)} ${n(top[1])}`,
    `${arc} ${n(top[0] + outX)} ${n(top[1] - outY)}`,
    `L${n(tip[0] + outX)} ${n(tip[1] - outY)}`,
    `${arc} ${n(right)} ${n(foldY)}`,
    'Z',
  ].join('');
  const lower = [
    `M${n(left)} ${n(foldY)}`,
    `L${n(right)} ${n(foldY)}`,
    `${arc} ${n(tip[0] + outX)} ${n(tip[1] + outY)}`,
    `L${n(bottom[0] + outX)} ${n(bottom[1] + outY)}`,
    `${arc} ${n(left)} ${n(bottom[1])}`,
    'Z',
  ].join('');
  return { upper, lower };
}
