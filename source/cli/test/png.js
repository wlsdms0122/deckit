// A PNG read to its pixels: 8-bit RGBA, not interlaced, each row by any of the five filters. Run by node alone, it
// checks itself on a picture it makes.
const zlib = require('zlib');

const paeth = (left, up, corner) => {
    const guess = left + up - corner;
    const [toLeft, toUp, toCorner] = [left, up, corner].map((value) => Math.abs(guess - value));
    if (toLeft <= toUp && toLeft <= toCorner) return left;
    return toUp <= toCorner ? up : corner;
};

// `{ width, height, pixels }` of `png`, a Buffer: the pixels four bytes each, red, green, blue and alpha, row by row.
function readPng(png) {
    let width = 0;
    let height = 0;
    const data = [];
    for (let at = 8; at < png.length;) {
        const length = png.readUInt32BE(at);
        const type = png.toString('ascii', at + 4, at + 8);
        const body = png.subarray(at + 8, at + 8 + length);
        if (type === 'IHDR') {
            [width, height] = [body.readUInt32BE(0), body.readUInt32BE(4)];
            if (body[8] !== 8 || body[9] !== 6 || body[12] !== 0)
                throw new Error('a PNG read is 8-bit RGBA, rows in order');
        } else if (type === 'IDAT') data.push(body);
        at += length + 12;
    }
    const rows = zlib.inflateSync(Buffer.concat(data));
    const stride = width * 4;
    const pixels = Buffer.alloc(stride * height);
    for (let y = 0; y < height; y++) {
        const filter = rows[y * (stride + 1)];
        const from = y * (stride + 1) + 1;
        const to = y * stride;
        for (let x = 0; x < stride; x++) {
            const left = x >= 4 ? pixels[to + x - 4] : 0;
            const up = y > 0 ? pixels[to - stride + x] : 0;
            const corner = x >= 4 && y > 0 ? pixels[to - stride + x - 4] : 0;
            const predicted = [0, left, up, (left + up) >> 1, paeth(left, up, corner)][filter];
            pixels[to + x] = (rows[from + x] + predicted) & 255;
        }
    }
    return { width, height, pixels };
}

module.exports = { readPng };

if (require.main === module) {
    const assert = require('assert');
    const [width, height] = [7, 10];
    const pixels = Buffer.from(Array.from({ length: width * height * 4 }, (_, at) => (at * 37 + (at >> 3) * 11) & 255));
    const stride = width * 4;
    const rows = [];
    for (let y = 0; y < height; y++) {
        const filter = y % 5;
        const row = [filter];
        for (let x = 0; x < stride; x++) {
            const at = y * stride + x;
            const left = x >= 4 ? pixels[at - 4] : 0;
            const up = y > 0 ? pixels[at - stride] : 0;
            const corner = x >= 4 && y > 0 ? pixels[at - stride - 4] : 0;
            const predicted = [0, left, up, (left + up) >> 1, paeth(left, up, corner)][filter];
            row.push((pixels[at] - predicted) & 255);
        }
        rows.push(...row);
    }
    const chunk = (type, body) => {
        const length = Buffer.alloc(4);
        length.writeUInt32BE(body.length);
        return Buffer.concat([length, Buffer.from(type, 'ascii'), body, Buffer.alloc(4)]);
    };
    const header = Buffer.alloc(13);
    header.writeUInt32BE(width, 0);
    header.writeUInt32BE(height, 4);
    header.set([8, 6, 0, 0, 0], 8);
    const png = Buffer.concat([
        Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
        chunk('IHDR', header),
        chunk('IDAT', zlib.deflateSync(Buffer.from(rows))),
        chunk('IEND', Buffer.alloc(0)),
    ]);
    const read = readPng(png);
    assert.deepStrictEqual([read.width, read.height], [width, height]);
    assert.ok(read.pixels.equals(pixels), 'every pixel is read as made, by each of the five filters');
    console.log(`png: a ${width}x${height} picture read as made, rows by each of the five filters`);
}
