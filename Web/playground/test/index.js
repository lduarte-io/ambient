// `node --test Web/playground/test/` resolves this folder to this file (Node 22 takes a folder as a module, not
// as a pattern): it loads every *.test.mjs beside it into the one run, as Web/test/index.js does for the
// engine's tests. `node --test Web/playground/test/*.test.mjs` is the same suite file by file.
const { readdirSync } = require('node:fs');
for (const f of readdirSync(__dirname).filter((f) => f.endsWith('.test.mjs')).sort()) import(`./${f}`);
