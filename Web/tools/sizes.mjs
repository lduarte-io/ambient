// Prints a file's size raw, gzipped (-9) and brotli'd (quality 11) (VX-1099; Web/build.sh calls it), and
// fails over the ceiling: 3.5 MB brotli'd, the module's size target (Web/README.md, "Sizes") — so a change
// that quietly links all of Foundation, or doubles the module, stops the build.
//
//   node Web/tools/sizes.mjs <file> [ceiling in MB brotli'd, default 3.5]
import { readFileSync } from 'node:fs';
import { gzipSync, brotliCompressSync, constants } from 'node:zlib';

const file = process.argv[2];
const ceilingMB = process.argv[3] === undefined ? 3.5 : Number(process.argv[3]);
const raw = readFileSync(file);
const gz = gzipSync(raw, { level: 9 });
const br = brotliCompressSync(raw, { params: { [constants.BROTLI_PARAM_QUALITY]: 11, [constants.BROTLI_PARAM_SIZE_HINT]: raw.length } });
const mb = (n) => (n / 1048576).toFixed(2) + ' MB';
console.log(`${file.split('/').pop()}: raw ${mb(raw.length)} (${raw.length} B) · gzip ${mb(gz.length)} (${gz.length} B) · brotli ${mb(br.length)} (${br.length} B)`);
if (!(br.length <= ceilingMB * 1048576)) {
    console.error(`${file.split('/').pop()}: brotli ${mb(br.length)} is over the ${ceilingMB} MB ceiling`);
    process.exit(1);
}
