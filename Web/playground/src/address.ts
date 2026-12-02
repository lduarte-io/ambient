// What the address asks of the playground beyond its scene (the #scene is
// ./config.ts's startScene). Pure (scripts/playground.test.mjs).
//
//   ?title     the title stays up through every scene (for filming)
//   ?hour=15   the scenes' clock starts at that hour today (0 … 23.99), so the
//              koi pond, the reef and the city wear that hour's light whatever
//              the hour really is (for filming too: at night the pond is dark)
//
// Read forgivingly: a browser or a hand often leaves a slash after the last
// word (`/playground/?title/#koi-color`), and that must still be `title`.

/** The query's keys in lower case, and its values, each without trailing slashes. */
function asked(search: string): Map<string, string> {
  const trim = (s: string) => s.replace(/\/+$/, '');
  const out = new Map<string, string>();
  for (const [key, value] of new URLSearchParams(search)) out.set(trim(key).toLowerCase(), trim(value));
  return out;
}

/**
 * Whether the address asks the title to stay: `/playground?title` keeps "planet
 * lillian" up through every scene; without it the title leaves the first time
 * the visitor moves on. Any value counts (`?title`, `?title=stay`), and so do a
 * trailing slash and capitals (`?title/`, `?Title`).
 */
export function titleStays(search: string): boolean {
  return asked(search).has('title');
}

/** The hour the address pins the scenes' clock to (`?hour=15`, `?hour=6.5`), or null: the visitor's own. */
export function clockHour(search: string): number | null {
  const raw = asked(search).get('hour');
  if (raw === undefined || raw.trim() === '') return null;
  const hour = Number(raw);
  return Number.isFinite(hour) && hour >= 0 && hour < 24 ? hour : null;
}

/** The instant the scenes' clock starts at: now, or today at the pinned hour (local time). */
export function clockStart(now: Date, hour: number | null): Date {
  if (hour === null) return now;
  const at = new Date(now);
  at.setHours(Math.floor(hour), Math.floor((hour % 1) * 60), 0, 0);
  return at;
}
