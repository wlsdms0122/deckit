// The Finder's native module (mods/finder/native/Disk), built first, over a folder of its own: the places, a listing,
// the changes, the icons and a thumbnail, and a watch that hears a write and the folder's end. Nothing is put in the
// person's trash and nothing opens a window or a setting. The folder is made under DECKIT_TEST_FOLDER where that is
// set. Exits 1 with a line for each check that failed.
const fs = require('fs');
const os = require('os');
const path = require('path');
const zlib = require('zlib');
const { execFileSync } = require('child_process');
const { pathToFileURL } = require('url');

const CORE = path.join(__dirname, '..', '..', 'deckit');
const SCRATCH = path.join(__dirname, '..', '..', '..', '.build', 'core-test');
const PRODUCT = 'finder-Disk';

// The binding is a file of a package, which requires Node's modules as Electron's main process runs it.
globalThis.require = require;

const json = (value) => JSON.stringify(value);
const wait = (milliseconds) => new Promise((resolve) => setTimeout(resolve, milliseconds));

// A PNG of `width` by `height` opaque pixels.
function png(width, height) {
    const chunk = (type, data) => {
        const length = Buffer.alloc(4);
        length.writeUInt32BE(data.length);
        const body = Buffer.concat([Buffer.from(type, 'latin1'), data]);
        const crc = Buffer.alloc(4);
        crc.writeUInt32BE(zlib.crc32(body));
        return Buffer.concat([length, body, crc]);
    };
    const header = Buffer.alloc(13);
    header.writeUInt32BE(width, 0);
    header.writeUInt32BE(height, 4);
    header.set([8, 6, 0, 0, 0], 8);
    const row = Buffer.concat([Buffer.from([0]), Buffer.alloc(width * 4, 0xff)]);
    const rows = Buffer.concat(Array.from({ length: height }, () => row));
    return Buffer.concat([
        Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
        chunk('IHDR', header),
        chunk('IDAT', zlib.deflateSync(rows)),
        chunk('IEND', Buffer.alloc(0)),
    ]);
}

// `{ width, height }` of a PNG data URL, read from its header; null for anything else.
function shapeOf(url) {
    const prefix = 'data:image/png;base64,';
    if (typeof url !== 'string' || !url.startsWith(prefix)) return null;
    const bytes = Buffer.from(url.slice(prefix.length), 'base64');
    return bytes.length > 24 ? { width: bytes.readUInt32BE(16), height: bytes.readUInt32BE(20) } : null;
}

async function main() {
    const swift = ['--quiet', '--package-path', CORE, '--scratch-path', SCRATCH, '--product', PRODUCT];
    execFileSync('swift', ['build', ...swift], { stdio: 'inherit' });
    const bin = execFileSync('swift', ['build', '--show-bin-path', ...swift], { encoding: 'utf8' }).trim();
    const { spawnModule } = await import(
        pathToFileURL(path.join(CORE, 'deckit-electron', 'main-process', 'native.js')).href
    );
    const failed = [];
    let count = 0;
    const check = (name, ok, seen) => {
        count++;
        if (!ok) failed.push(`FAIL ${name}: ${json(seen)}`);
    };
    const rejection = async (promise) => {
        try {
            await promise;
            return null;
        } catch (error) {
            return { message: error.message, kind: error.kind };
        }
    };

    const root = fs.mkdtempSync(path.join(process.env.DECKIT_TEST_FOLDER || os.tmpdir(), 'finder-disk-'));
    const at = (...names) => path.join(root, ...names);
    fs.writeFileSync(at('.DS_Store'), 'x');
    fs.writeFileSync(at('small.PNG'), png(40, 20));
    fs.writeFileSync(at('.hidden'), 'seen');
    fs.mkdirSync(at('Thing.app'));
    fs.mkdirSync(at('watched'));
    fs.symlinkSync(at('nowhere'), at('dangling'));

    const events = [];
    const asked = [];
    const module = spawnModule(path.join(bin, PRODUCT), {
        log: (line) => process.stderr.write(`${line}\n`),
        emit: (name, args) => events.push([name, ...args]),
        page: async (member, args) => {
            asked.push([member, ...args]);
            return null;
        },
    });
    await module.start({ id: 'finder', data: root });
    const call = (method, ...args) => module.call([method], args);

    const places = await call('places');
    const home = places.places?.find((place) => place.id === 'home');
    check(
        'places answer the home first',
        typeof places.home === 'string' && home?.path === places.home && home.label === path.basename(places.home),
        places
    );
    check(
        'places are only folders that are there',
        places.places.every((place) => fs.statSync(place.path).isDirectory()),
        places
    );

    const listed = await call('list', root);
    const names = fs.readdirSync(root).filter((name) => name !== '.DS_Store');
    check(
        'list leaves .DS_Store out, in the order read',
        json(listed.map((entry) => entry.name)) === json(names),
        listed
    );
    const thing = listed.find((entry) => entry.name === 'Thing.app');
    check(
        'a package folder is one item',
        thing?.kind === 'package' && thing.extension === 'app' && thing.size === null && thing.link === false,
        thing
    );
    const small = listed.find((entry) => entry.name === 'small.PNG');
    check(
        'a file answers its size, extension and mtime',
        small?.kind === 'file' &&
            small.extension === 'png' &&
            small.size === fs.statSync(at('small.PNG')).size &&
            Math.abs(small.mtime - fs.statSync(at('small.PNG')).mtimeMs) < 1 &&
            small.path === at('small.PNG') &&
            small.hidden === false,
        small
    );
    const dangling = listed.find((entry) => entry.name === 'dangling');
    check('a dangling link is a file of no size', dangling?.link === true && dangling.size === null, dangling);
    check('a dot name is hidden', listed.find((entry) => entry.name === '.hidden')?.hidden === true, listed);
    fs.mkdirSync(at('closed'), 0o000);
    const closed = await rejection(call('list', at('closed')));
    fs.chmodSync(at('closed'), 0o755);
    check('a folder not given is NOT_PERMITTED', closed?.kind === 'NOT_PERMITTED', closed);
    const relative = await rejection(call('list', 'relative'));
    check('a relative path is refused', !!relative, relative);

    const folderMade = await call('mkdir', root);
    check('mkdir', folderMade === at('untitled folder') && fs.statSync(folderMade).isDirectory(), folderMade);
    const again = await call('mkdir', root);
    check('mkdir again takes the next name', again === at('untitled folder 2'), again);
    const renamed = await call('rename', again, 'box');
    check('rename', renamed === at('box') && fs.existsSync(renamed), renamed);
    const moved = await call('move', renamed, folderMade);
    check('move', moved === at('untitled folder', 'box') && fs.existsSync(moved), moved);
    // Nothing is put in the person's trash: what is trashed is a path that names nothing, which is refused.
    const trashed = await rejection(call('trash', at('nothing here')));
    check('a trash of what is not there is refused', !!trashed, trashed);

    const exists = [
        await call('exists', root),
        await call('exists', at('small.PNG')),
        await call('exists', at('nothing here')),
        await call('exists', 'relative'),
    ];
    check('exists', json(exists) === json(['folder', 'file', null, null]), exists);

    const icons = await call('icons', { picture: at('small.PNG'), relative: 'relative' });
    check(
        'icons answer a 64 pixel data URL, null where none',
        json(shapeOf(icons.picture)) === json({ width: 64, height: 64 }) && icons.relative === null,
        icons
    );

    const thumbnail = shapeOf(await call('thumbnail', at('small.PNG'), 64));
    check(
        "a thumbnail is in the file's own shape",
        thumbnail && thumbnail.width <= 64 && Math.abs(thumbnail.width - 2 * thumbnail.height) <= 1,
        thumbnail
    );

    const watched = await call('watch', [at('watched')]);
    check('watch answers the folders', json(watched) === json([at('watched')]), watched);
    await wait(300);
    // What the disk tells late of the writes before the watch is not this write's.
    events.length = 0;
    fs.writeFileSync(at('watched', 'note.txt'), 'plum');
    await wait(1200);
    check('a write in a watched folder is heard once', json(events) === json([['changed', at('watched')]]), events);
    events.length = 0;
    fs.rmSync(at('watched'), { recursive: true });
    await wait(1200);
    check('a removed folder is unwatched', json(events.at(-1)) === json(['unwatched', at('watched')]), events);
    const left = await call('watch', []);
    check('watch of none answers none', json(left) === json([]), left);

    await module.dispose();
    module.close();
    await module.exited;
    check('the page is asked nothing', json(asked) === json([]), asked);
    fs.rmSync(root, { recursive: true, force: true });

    for (const line of failed) console.error(line);
    console.log(`finder-disk: ${count - failed.length}/${count} passed`);
    process.exit(failed.length ? 1 : 0);
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
