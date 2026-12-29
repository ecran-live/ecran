import { createHash } from 'node:crypto';
import { readdirSync, readFileSync } from 'node:fs';
import { XMLValidator } from 'fast-xml-parser';
import { describe, expect, it } from 'vitest';
import { colours, drawings, fold, foldPaths, states, violets, wordmark } from '../src/index.ts';
import { movePath } from '../src/path.ts';

const root = new URL('../', import.meta.url);
const read = (path: string) => readFileSync(new URL(path, root), 'utf8');

describe('the colours', () => {
  it('are the chosen ones', () => {
    expect(colours).toEqual({ violet: '#8b5cf6', indigo: '#4338ca', white: '#ffffff', ink: '#15152a' });
  });

  it('have a violet for white words and one for words on a dark ground', () => {
    expect(violets).toEqual({ deeper: '#724fe7', lighter: '#b495f9' });
  });

  it('say three states, each on a light ground and on a dark one', () => {
    expect(states).toEqual({
      good: { onLight: '#047857', onDark: '#34d399' },
      heed: { onLight: '#a14908', onDark: '#fbbf24' },
      fault: { onLight: '#b91c1c', onDark: '#f87171' },
    });
  });
});

describe('the fold', () => {
  it('has the chosen numbers', () => {
    expect(fold).toEqual({
      side: 256,
      tileCorner: 56,
      corners: [
        [88, 60],
        [206, 128],
        [88, 196],
      ],
      rounding: 7,
      foldY: 128,
      lowerOpacity: 0.58,
    });
  });

  it('is two closed halves that meet on the line of the fold, the rounding in the paths', () => {
    expect(foldPaths()).toEqual({
      upper: 'M81 128L81 60A7 7 0 0 1 91.495 53.935L209.495 121.935A7 7 0 0 1 213 128Z',
      lower: 'M81 128L213 128A7 7 0 0 1 209.495 134.065L91.495 202.065A7 7 0 0 1 81 196Z',
    });
  });
});

describe('the wordmark', () => {
  it('is the word, in Comfortaa Bold', () => {
    expect(wordmark.text).toBe('ecran');
    expect(wordmark.font.family).toBe('Comfortaa');
    expect(wordmark.font.weight).toBe(700);
  });

  it('was made from the very font file that is kept here', () => {
    const font = readFileSync(new URL(wordmark.font.file, root));
    expect(createHash('sha256').update(font).digest('hex')).toBe(wordmark.font.sha256);
  });

  it('is outlines that stay inside the box it names', () => {
    const { left, top, right, bottom } = wordmark.ink;
    let points = 0;
    movePath(wordmark.path, (x, y) => {
      points += 1;
      expect(x).toBeGreaterThanOrEqual(left);
      expect(x).toBeLessThanOrEqual(right);
      expect(y).toBeGreaterThanOrEqual(top);
      expect(y).toBeLessThanOrEqual(bottom);
      return [x, y];
    });
    expect(points).toBeGreaterThan(100);
  });
});

describe('the font', () => {
  it('is a TrueType file, with its licence beside it', () => {
    const font = readFileSync(new URL(wordmark.font.file, root));
    expect(font.subarray(0, 4).toString('hex')).toBe('00010000');
    const licence = read('fonts/OFL.txt');
    expect(licence).toContain('The Comfortaa Project Authors');
    expect(licence).toContain('SIL OPEN FONT LICENSE Version 1.1');
  });

  it('is named in the NOTICE of the repository', () => {
    expect(read('../../NOTICE')).toContain('Comfortaa');
  });
});

describe('the drawings in svg/', () => {
  const kept = readdirSync(new URL('svg/', root)).sort();

  it('are the ones the code draws, and no others', () => {
    expect(kept).toEqual(Object.keys(drawings).sort());
  });

  it.each(Object.entries(drawings))('%s is what the code draws today', (name, text) => {
    expect(read(`svg/${name}`)).toBe(text);
  });

  it.each(Object.entries(drawings))('%s is well-formed', (_name, text) => {
    expect(XMLValidator.validate(text)).toBe(true);
  });

  it.each(Object.entries(drawings))(
    '%s is plain shapes: no text, no font, nothing a simple renderer gets wrong',
    (_name, text) => {
      // Only what is named here may be in a drawing: so no <text>, no
      // mask, filter or <use>, no font, stroke, transform or style.
      const plainElements = ['svg', 'defs', 'linearGradient', 'stop', 'rect', 'path'];
      const plainAttributes = [
        ...['xmlns', 'viewBox', 'id', 'x1', 'y1', 'x2', 'y2', 'offset', 'stop-color'],
        ...['width', 'height', 'rx', 'd', 'fill', 'fill-opacity'],
      ];
      const elements = [...text.matchAll(/<([a-zA-Z]+)/g)].map((match) => match[1]);
      const attributes = [...text.matchAll(/\s([a-zA-Z][\w:-]*)="/g)].map((match) => match[1]);
      expect(elements.filter((element) => !plainElements.includes(element))).toEqual([]);
      expect(attributes.filter((attribute) => !plainAttributes.includes(attribute))).toEqual([]);
    },
  );

  it('colour the word white for a dark ground and ink for a light one', () => {
    expect(drawings['wordmark-on-dark.svg']).toContain(`fill="${colours.white}"`);
    expect(drawings['wordmark-on-light.svg']).toContain(`fill="${colours.ink}"`);
    expect(drawings['lockup-on-light.svg']).toContain(`fill="${colours.ink}"`);
    expect(drawings['lockup-on-dark.svg']).not.toContain(colours.ink);
  });
});
