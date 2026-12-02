// Where the page finds its files, as paths relative to the page (Web/playground/index.html).
// Pure: the markup (./markup.ts, at build time) and the page (./page.ts) both read it.
//
// The engine is Web/dist, this repo's one copy of it (Web/README.md says how it is built):
// the folder beside the page's own. The page loads it in place — the loader and the module
// (./engine.ts), and each scene's thumbnail, the still shown until the show is live — and
// copies nothing of it. Served without that folder beside it, the page shows no scene.
//
// A larger still of a scene than its thumbnail may sit beside the page as
// `<scene>-still.png`; the build lists the ones there (none ship).
//
// (On the site this page came from, these were the site's own /playground/ files: the engine
// copied in by a script, the module renamed by its bytes.)

/** The engine's folder: Web/dist, from Web/playground/. */
export const ENGINE = '../dist/';

/** A scene's thumbnail (the engine's own, 288 × 187 scene pixels). */
export const thumbPath = (scene: string) => `${ENGINE}thumbs/${scene}.png`;

/** The still the page shows for a scene before its show is live: a larger one where one sits
 *  beside the page, else its thumbnail. */
export const stillPath = (scene: string, bigStills: { has(scene: string): boolean }) =>
  bigStills.has(scene) ? `${scene}-still.png` : thumbPath(scene);
