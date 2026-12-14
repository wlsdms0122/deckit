// The Note's native module (mods/note/native/NotesFolder), built first, over a notes folder of its own: the tree and
// a listing, a write kept with its byte-order mark and CRLF, a restore, the changes, the refusals, a search and its
// stop, and a watch that hears a write from outside and not the module's own. Nothing is put in the person's trash
// and nothing opens a window. The folder is made under DECKIT_TEST_FOLDER where that is set. Exits 1 with a line for
// each check that failed.
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');
const { pathToFileURL } = require('url');

const CORE = path.join(__dirname, '..', '..', 'deckit');
const SCRATCH = path.join(__dirname, '..', '..', '..', '.build', 'core-test');
const PRODUCT = 'note-NotesFolder';

// The binding is a file of a package, which requires Node's modules as Electron's main process runs it.
globalThis.require = require;

const json = (value) => JSON.stringify(value);
const wait = (milliseconds) => new Promise((resolve) => setTimeout(resolve, milliseconds));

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
    const kindOf = async (promise) => {
        try {
            await promise;
            return null;
        } catch (error) {
            return error.kind ?? error.message;
        }
    };

    const folder = fs.mkdtempSync(path.join(process.env.DECKIT_TEST_FOLDER || os.tmpdir(), 'note-notes-folder-'));
    const data = path.join(folder, 'data');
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
    await module.start({ id: 'note', data });
    const call = (method, ...args) => module.call([method], args);

    const { root } = await call('root');
    check('root is the data folder, made', root === fs.realpathSync(data), root);
    const at = (...names) => path.join(root, ...names);

    const created = await call('create', '');
    check('create', created.path === 'Untitled.md' && created.name === 'Untitled', created);
    const made = await call('mkdir', '', 'Ideas');
    check('mkdir', json(made) === json({ path: 'Ideas', name: 'Ideas' }), made);

    const text = 'Plan\nfirst line\nsecond line';
    const saved = await call('write', 'Untitled.md', text, created.mtime, { bom: true, eol: '\r\n' });
    const bytes = fs.readFileSync(at('Untitled.md'));
    check(
        'write keeps the byte-order mark and CRLF',
        bytes.subarray(0, 3).equals(Buffer.from([0xef, 0xbb, 0xbf])) &&
            bytes.subarray(3).toString('utf8') === text.replace(/\n/g, '\r\n') &&
            typeof saved.mtime === 'number',
        bytes.toString('utf8')
    );
    const read = await call('read', 'Untitled.md');
    check(
        'read gives the text with its mark and CRLF',
        read.text === text &&
            read.bom === true &&
            read.eol === '\r\n' &&
            read.torn === false &&
            read.mtime === saved.mtime,
        read
    );
    const changed = await kindOf(call('write', 'Untitled.md', 'other', saved.mtime - 5000));
    check('a write with an old base is refused CHANGED', changed === 'CHANGED', changed);

    const backup = at(`.Untitled.md.${fs.statSync(at('Untitled.md')).ino}.deckit-backup`);
    fs.writeFileSync(backup, 'the last whole version');
    const torn = await call('read', 'Untitled.md');
    check('a backup beside a note reads torn', torn.torn === true, torn);
    const restored = await call('restore', 'Untitled.md');
    const after = await call('read', 'Untitled.md');
    check(
        'restore puts the backup back and removes it',
        after.text === 'the last whole version' && !fs.existsSync(backup) && typeof restored.mtime === 'number',
        after
    );
    const none = await kindOf(call('restore', 'Untitled.md'));
    check('restore with no backup is refused GONE', none === 'GONE', none);

    fs.writeFileSync(at('Ideas', 'Zoo.md'), '# Zoo\n\nThe zebra sleeps.');
    fs.writeFileSync(at('.hidden.md'), 'not seen');
    const tree = await call('tree');
    check(
        'tree',
        json(tree.folders.map((child) => [child.path, child.notes.map((note) => note.path), child.count])) ===
            json([['Ideas', ['Ideas/Zoo.md'], 1]]) &&
            json(tree.notes.map((note) => note.name)) === json(['Untitled']) &&
            tree.count === 1,
        tree
    );
    const listed = await call('list', 'Ideas');
    check(
        'list',
        json(listed.map((note) => [note.name, note.path, note.preview])) ===
            json([['Zoo', 'Ideas/Zoo.md', 'The zebra sleeps.']]),
        listed
    );

    const renamed = await call('rename', 'Untitled.md', 'Plan');
    check('rename', json(renamed) === json({ path: 'Plan.md' }) && fs.existsSync(at('Plan.md')), renamed);
    const moved = await call('move', 'Plan.md', 'Ideas');
    check('move', json(moved) === json({ path: 'Ideas/Plan.md' }) && fs.existsSync(at('Ideas', 'Plan.md')), moved);

    const outside = await kindOf(call('read', '../outside.md'));
    check('a path out of the root is refused OUTSIDE', outside === 'OUTSIDE', outside);
    const hidden = await kindOf(call('mkdir', '', '.secret'));
    check('a hidden name is refused NAME', hidden === 'NAME', hidden);
    fs.writeFileSync(at('bad.md'), Buffer.from([0x61, 0xff, 0xfe, 0x62]));
    const notText = await kindOf(call('read', 'bad.md'));
    check('a note that is not UTF-8 is refused NOT_TEXT', notText === 'NOT_TEXT', notText);

    const found = await call('search', 'ZEBRA sleeps', 'one');
    check(
        'search finds a word',
        json(found.hits.map((hit) => [hit.path, hit.inName])) === json([['Ideas/Zoo.md', false]]) && !found.partial,
        found
    );
    fs.mkdirSync(at('many'));
    for (let index = 0; index < 500; index++) fs.writeFileSync(at('many', `note ${index}.md`), `text ${index}`);
    const stopping = call('search', 'nowhere', 'two');
    const stopped = await call('stopSearch', 'two');
    const ended = await Promise.race([stopping, wait(5000).then(() => 'still running')]);
    check('stopSearch ends one', stopped === null && Array.isArray(ended.hits), ended);

    const empty = await call('create', '');
    const discarded = await call('discard', empty.path);
    check('discard removes an empty note', discarded === true && !fs.existsSync(at(empty.path)), discarded);
    const kept = await call('discard', 'Ideas/Zoo.md');
    check('discard leaves a note with words', kept === false && fs.existsSync(at('Ideas', 'Zoo.md')), kept);
    // Nothing is put in the person's trash: what is trashed is a path that names nothing, which is refused.
    const trashed = await kindOf(call('trash', 'nothing here.md'));
    check('a trash of what is not there is refused GONE', trashed === 'GONE', trashed);

    const watching = await call('watch', true);
    check('watch answers on', watching === true, watching);
    await wait(500);
    events.length = 0;
    fs.writeFileSync(at('Outside.md'), 'from outside');
    await wait(1200);
    check('a write from outside is heard once', json(events) === json([['changed', ['Outside.md']]]), events);
    events.length = 0;
    await call('write', 'Ideas/Zoo.md', 'The zebra wakes.', null);
    await wait(1200);
    check("the module's own write is not heard", json(events) === json([]), events);
    const off = await call('watch', false);
    check('watch answers off', off === false, off);

    await module.dispose();
    module.close();
    await module.exited;
    check('the page is asked nothing', json(asked) === json([]), asked);
    fs.rmSync(folder, { recursive: true, force: true });

    for (const line of failed) console.error(line);
    console.log(`note-notes-folder: ${count - failed.length}/${count} passed`);
    process.exit(failed.length ? 1 : 0);
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
