import outline from '../wordmark.json' with { type: 'json' };

/**
 * The word as outlines, made from the font in `fonts/` by
 * `scripts/make-wordmark.ts` and kept in `wordmark.json`.
 *
 * It is in the font's own units with the baseline at y = 0 and y running
 * down, as a drawing's does. `ink` is the box the letters fill; `advance`
 * is how far the pen travels over the whole word. `font.sha256` names the
 * very file the outlines were made from.
 */
export const wordmark = outline;

export const inkWidth = wordmark.ink.right - wordmark.ink.left;
export const inkHeight = wordmark.ink.bottom - wordmark.ink.top;
