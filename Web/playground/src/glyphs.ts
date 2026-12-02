// The /playground's small pictures, drawn on a pixel grid like the scenes:
// the four season glyphs (blossom, sun, leaf, snowflake) and the two arrows.
// Monochrome (currentColor), no emoji. Each is a map of rows, '#' = a pixel;
// glyphPath() turns one into a single SVG path of whole squares, rendered
// crisp at two CSS pixels a cell. Pure (used at build time by the page).

export const GLYPHS = {
  spring: [
    '....#....',
    '...###...',
    '.#.###.#.',
    '###.#.###',
    '.##...##.',
    '...#.#...',
    '..##.##..',
    '.###.###.',
    '..#...#..',
  ],
  summer: [
    '....#....',
    '.#.....#.',
    '...###...',
    '..#####..',
    '#.#####.#',
    '..#####..',
    '...###...',
    '.#.....#.',
    '....#....',
  ],
  autumn: [
    '.....####',
    '...######',
    '..#####.#',
    '.#####.##',
    '.####.###',
    '.###.###.',
    '.##.###..',
    '.#.......',
    '#........',
  ],
  winter: [
    '....#....',
    '.#..#..#.',
    '..#.#.#..',
    '...###...',
    '####.####',
    '...###...',
    '..#.#.#..',
    '.#..#..#.',
    '....#....',
  ],
  next: ['#...', '##..', '###.', '####', '###.', '##..', '#...'],
  previous: ['...#', '..##', '.###', '####', '.###', '..##', '...#'],
} as const;

export type GlyphName = keyof typeof GLYPHS;

/** One path of unit squares, row runs merged: "M0 0h2v1h-2z…". */
export function glyphPath(rows: readonly string[]): string {
  let d = '';
  rows.forEach((row, y) => {
    let x = 0;
    while (x < row.length) {
      if (row[x] !== '#') {
        x++;
        continue;
      }
      let run = 1;
      while (row[x + run] === '#') run++;
      d += `M${x} ${y}h${run}v1h-${run}z`;
      x += run;
    }
  });
  return d;
}

export function glyphSize(rows: readonly string[]) {
  return { width: Math.max(...rows.map((r) => r.length)), height: rows.length };
}
