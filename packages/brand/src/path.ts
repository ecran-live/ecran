/** A number as a drawing writes it: three decimals at most, no trailing zeros. */
export function n(value: number): string {
  return String(Number(value.toFixed(3)));
}

/**
 * A path with every point of it moved by `move`.
 *
 * Only the absolute commands M, L, Q, C and Z are understood, which is
 * all an outline made from a font has; anything else is refused, so that
 * a path this cannot move rightly is never moved wrongly.
 */
export function movePath(d: string, move: (x: number, y: number) => [number, number]): string {
  if (/[^MLQCZ0-9eE.,\s-]/.test(d)) {
    throw new Error('a path with commands other than M, L, Q, C and Z');
  }
  return d.replace(/([MLQCZ])([^MLQCZ]*)/g, (_whole, command: string, rest: string) => {
    const numbers = rest
      .split(/[\s,]+/)
      .filter(Boolean)
      .map(Number);
    if (numbers.length % 2 !== 0 || numbers.some(Number.isNaN)) {
      throw new Error(`a path whose ${command} does not hold whole points`);
    }
    const points: string[] = [];
    for (let i = 0; i < numbers.length; i += 2) {
      const [x, y] = move(numbers[i], numbers[i + 1]);
      points.push(`${n(x)},${n(y)}`);
    }
    return command + points.join(' ');
  });
}
