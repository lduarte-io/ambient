// Which scene folders the WebAssembly module carries (VX-1099; Web/build.sh calls it).
//
//   node Web/tools/folders.mjs <Sources/AmbientKit>   → one folder name per line on stdout; why, on stderr
//
// The scenes are the types Sources/AmbientKit/Web/WebScenes.swift names between its markers; each one's
// folder is the folder under Scenes/ that declares it. A carried folder may lean on another (Starlings
// runs Murmuration's flock inside itself): any folder declaring a type a carried folder's code names is
// carried too, until nothing more is needed. Comments and string literals are not read as code.
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const kit = process.argv[2];
if (!kit) { console.error('usage: folders.mjs <Sources/AmbientKit>'); process.exit(2); }
const scenesDir = join(kit, 'Scenes');

/** The code of a Swift file with comments and string literals blanked. */
function code(text) {
    return text
        .replace(/\/\*[\s\S]*?\*\//g, ' ')
        .replace(/\/\/.*$/gm, ' ')
        .replace(/"""[\s\S]*?"""/g, '""')
        .replace(/"(?:[^"\\\n]|\\.)*"/g, '""');
}

const registry = readFileSync(join(kit, 'Web', 'WebScenes.swift'), 'utf8');
// The markers are comments, so the block is cut first and read as code after: a scene line commented out
// (parked for later) is not carried.
const block = code(registry.slice(registry.indexOf('web-scenes-begin'), registry.indexOf('web-unlisted-end')));
const wanted = [...block.matchAll(/WebScene\(([A-Za-z0-9_]+)\.self/g)].map(m => m[1]);

const folders = new Map(); // name → { declares: Set, code: string }
for (const d of readdirSync(scenesDir, { withFileTypes: true })) {
    if (!d.isDirectory()) continue;
    const files = readdirSync(join(scenesDir, d.name)).filter(f => f.endsWith('.swift'));
    let all = '';
    const declares = new Set();
    for (const f of files) {
        const c = code(readFileSync(join(scenesDir, d.name, f), 'utf8'));
        all += c + '\n';
        for (const m of c.matchAll(/^\s*(?:(?:public|internal|private|fileprivate|final|indirect)\s+)*(?:class|struct|enum|protocol|typealias)\s+([A-Za-z_][A-Za-z0-9_]*)/gm)) {
            declares.add(m[1]);
        }
    }
    folders.set(d.name, { declares, code: all });
}

const carried = [];
const why = [];
for (const t of wanted) {
    const f = [...folders].find(([, v]) => v.declares.has(t));
    if (!f) { console.error(`WebScenes names ${t}, but no scene folder declares it`); process.exit(1); }
    if (!carried.includes(f[0])) { carried.push(f[0]); why.push(`${f[0]}: declares ${t}`); }
}
for (let changed = true; changed;) {
    changed = false;
    const words = new Set(carried.flatMap(f => folders.get(f).code.match(/[A-Za-z_][A-Za-z0-9_]*/g) ?? []));
    // A name a carried folder declares itself (a nested type, say) needs nothing from elsewhere.
    const own = new Set(carried.flatMap(f => [...folders.get(f).declares]));
    for (const [name, v] of folders) {
        if (carried.includes(name)) continue;
        const hit = [...v.declares].find(t => words.has(t) && !own.has(t));
        if (hit) { carried.push(name); why.push(`${name}: a carried scene uses ${hit}`); changed = true; }
    }
}
console.error('scene folders: ' + why.join('; '));
console.log(carried.join('\n'));
