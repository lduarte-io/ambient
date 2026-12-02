// A watcher for devicePixelRatio, on its own so that home's title can use it
// before (or without) the stage's code: ./stage.ts comes with the engine.

/** Call `fn` whenever devicePixelRatio changes (a zoom, or the window moving to
 *  another screen — the second fires no resize). Answers the way to stop. */
export function onDevicePixelRatioChange(fn: () => void): () => void {
  let mq: MediaQueryList | null = null;
  const arm = () => {
    mq = matchMedia(`(resolution: ${window.devicePixelRatio || 1}dppx)`);
    mq.addEventListener('change', fire, { once: true });
  };
  const fire = () => {
    fn();
    arm();
  };
  arm();
  return () => mq?.removeEventListener('change', fire);
}
