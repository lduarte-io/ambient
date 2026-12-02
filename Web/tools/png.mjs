// A tiny PNG writer for RGBA frames (VX-1099): 8-bit RGBA, no filter, zlib-compressed. Node only.
import { deflateSync, crc32 } from 'node:zlib';

function chunk(type, data) {
    const len = Buffer.alloc(4);
    len.writeUInt32BE(data.length);
    const td = Buffer.concat([Buffer.from(type, 'ascii'), data]);
    const crc = Buffer.alloc(4);
    crc.writeUInt32BE(crc32(td) >>> 0);
    return Buffer.concat([len, td, crc]);
}

/** PNG bytes for an RGBA frame of `width` × `height`, optionally each pixel a `scale` × `scale` block. */
export function encodePNG(rgba, width, height, scale = 1) {
    const W = width * scale, H = height * scale;
    const raw = Buffer.alloc((W * 4 + 1) * H);
    for (let y = 0; y < H; y++) {
        const row = y * (W * 4 + 1);
        raw[row] = 0;
        const sy = Math.floor(y / scale);
        for (let x = 0; x < W; x++) {
            const s = (sy * width + Math.floor(x / scale)) * 4, d = row + 1 + x * 4;
            raw[d] = rgba[s]; raw[d + 1] = rgba[s + 1]; raw[d + 2] = rgba[s + 2]; raw[d + 3] = rgba[s + 3];
        }
    }
    const ihdr = Buffer.alloc(13);
    ihdr.writeUInt32BE(W, 0);
    ihdr.writeUInt32BE(H, 4);
    ihdr[8] = 8; ihdr[9] = 6; ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
    return Buffer.concat([
        Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
        chunk('IHDR', ihdr),
        chunk('IDAT', deflateSync(raw, { level: 9 })),
        chunk('IEND', Buffer.alloc(0)),
    ]);
}
