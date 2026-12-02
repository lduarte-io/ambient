// The /playground keys, as in Ambient (its KeyRule), made for a web page.
// Pure (scripts/playground.test.mjs): the page feeds key-downs and acts on the answer.
//
//   Space or →   the next scene          ←   the scene before   (Space even on a focused control: "space to go next")
//   R            the same scene afresh   ↑ ↓ one speed step (½ 1 2 4 8 16 32)
//   1            back to 1×              F   fullscreen
//   G            the scene strip         Esc the strip closes (with nothing open, the browser's own)
//
// What differs from the Mac, on purpose: Tab is never bound (it moves the
// keyboard through the page's controls, as on every web page); a key held with
// ⌘, Ctrl, ⌥ or ⇧ is left to the browser (⌘R reloads, ⌘← goes back); and
// nothing is swallowed — a key the page doesn't use does what it always does.
// A held key acts once, except ↑ and ↓, which climb the steps (Ambient's rule).

export type KeyAction =
  | 'next'
  | 'previous'
  | 'restart'
  | 'faster'
  | 'slower'
  | 'normalSpeed'
  | 'fullscreen'
  | 'strip'
  | 'escape';

export interface KeyInput {
  key: string;
  metaKey?: boolean;
  ctrlKey?: boolean;
  altKey?: boolean;
  shiftKey?: boolean;
  repeat?: boolean;
}

export function keyAction(e: KeyInput): KeyAction | null {
  if (e.metaKey || e.ctrlKey || e.altKey || e.shiftKey) return null;
  let action: KeyAction | null = null;
  switch (e.key) {
    case ' ':
    case 'Spacebar':
    case 'ArrowRight':
      action = 'next';
      break;
    case 'ArrowLeft':
      action = 'previous';
      break;
    case 'ArrowUp':
      action = 'faster';
      break;
    case 'ArrowDown':
      action = 'slower';
      break;
    case 'Escape':
    case 'Esc':
      action = 'escape';
      break;
    default:
      switch (e.key.toLowerCase()) {
        case 'r':
          action = 'restart';
          break;
        case '1':
          action = 'normalSpeed';
          break;
        case 'f':
          action = 'fullscreen';
          break;
        case 'g':
          action = 'strip';
          break;
      }
  }
  if (e.repeat && action !== 'faster' && action !== 'slower') return null;
  return action;
}

/** The scene `step` places along the play order from `current` (wrapping);
 *  an unknown current scene counts as standing before the first. */
export function stepScene(order: readonly string[], current: string, step: number): string {
  if (order.length === 0) return current;
  const i = order.indexOf(current);
  const from = i < 0 ? (step > 0 ? -1 : 0) : i;
  const n = order.length;
  return order[(((from + step) % n) + n) % n];
}
