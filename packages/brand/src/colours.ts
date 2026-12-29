import brand from '../brand.json' with { type: 'json' };

/**
 * The colours, as `#rrggbb`.
 *
 * `violet` to `indigo` is the tile's ground, from its top left to its
 * bottom right; `violet` alone is the accent. `white` is the mark and
 * the word on a dark ground, `ink` the word on a light one.
 */
export const colours = brand.colours;

export type ColourName = keyof typeof colours;

/**
 * The violet as it is stands 4.23 to 1 from `white` and from `ink`
 * alike: under what small words need, on either ground and under white
 * words. `deeper` is the ground of a button with white words on it;
 * `lighter` is a link on a dark ground. A link on a light ground is
 * `indigo`.
 */
export const violets = brand.violets;

/**
 * What a face says of a state, each for a light ground and for a dark
 * one: `good` for what is well, `heed` for what asks to be heeded,
 * `fault` for what went wrong. A state is never said by its colour
 * alone: a shape and a word go with it.
 */
export const states = brand.states;

export type StateName = keyof typeof states;
