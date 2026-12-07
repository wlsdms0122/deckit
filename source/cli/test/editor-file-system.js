// The Editor's native module (mods/editor/native/FileSystem), built first, over a folder of its own: each method, the
// refusals, `changed` after a write in a watched folder, and a search that finds a word. The folder is made under
// DECKIT_TEST_FOLDER where that is set. Exits 1 with a line for each check that failed.
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');
const { pathToFileURL } = require('url');

const CORE = path.join(__dirname, '..', '..', 'deckit');
const SCRATCH = path.join(__dirname, '..', '..', '..', '.build', 'core-test');
const PRODUCT = 'editor-FileSystem';

// The binding is a file of a package, which requires Node's modules as Electron's main process runs it.
globalThis.require = require;

const json = (value) => JSON.stringify(value);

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

    const root = fs.mkdtempSync(path.join(process.env.DECKIT_TEST_FOLDER || os.tmpdir(), 'editor-file-system-'));
    const at = (...names) => path.join(root, ...names);
    fs.mkdirSync(at('src'));
    fs.mkdirSync(at('node_modules'));
    fs.writeFileSync(at('src', 'a.txt'), 'one apple\nApple pie\r\n');
    fs.writeFileSync(at('src', 'file10.txt'), 'pear');
    fs.writeFileSync(at('src', 'file9.txt'), 'pear');
    fs.writeFileSync(at('node_modules', 'skipped.txt'), 'apple');
    fs.writeFileSync(at('binary'), Buffer.from([0x61, 0, 0x62]));
    fs.writeFileSync(at('latin'), Buffer.from([0xe9]));

    const events = [];
    const dialogs = [];
    const module = spawnModule(path.join(bin, PRODUCT), {
        log: (line) => process.stderr.write(`${line}\n`),
        emit: (name, args) => events.push([name, ...args]),
        page: async (member, args) => {
            dialogs.push([member, ...args]);
            return member === 'showSaveDialog'
                ? { canceled: false, filePath: at('saved') }
                : { canceled: false, filePaths: [at('src')] };
        },
    });
    await module.start({ id: 'editor', data: root });
    const call = (method, ...args) => module.call([method], args);

    const read = await call('read', at('src', 'a.txt'));
    check('read answers the text', read.text === 'one apple\nApple pie\r\n' && read.mtime > 0, read);
    const missing = await rejection(call('read', at('none')));
    check('a file not there is GONE', missing?.kind === 'GONE', missing);
    const folder = await rejection(call('read', at('src')));
    check('a folder is NOT_TEXT', folder?.kind === 'NOT_TEXT', folder);
    const binary = await rejection(call('read', at('binary')));
    check('a file with a zero byte is NOT_TEXT', binary?.kind === 'NOT_TEXT', binary);
    const latin = await rejection(call('read', at('latin')));
    check('a file that is no UTF-8 is NOT_TEXT', latin?.kind === 'NOT_TEXT', latin);
    const relative = await rejection(call('read', 'src/a.txt'));
    check('a relative path is refused', /not an absolute path/.test(relative?.message), relative);

    const stat = await call('stat', at('src', 'a.txt'));
    check('stat of a file', stat.exists === true && stat.mtime === read.mtime, stat);
    const none = await call('stat', at('none'));
    check('stat of nothing', json(none) === '{"exists":false,"mtime":0}', none);

    const written = await call('write', at('src', 'a.txt'), 'two', read.mtime);
    check(
        'write answers the new time',
        fs.readFileSync(at('src', 'a.txt'), 'utf8') === 'two' && written.mtime > 0,
        written
    );
    const stale = await rejection(call('write', at('src', 'a.txt'), 'three', read.mtime - 10000));
    check('a write over a changed file is CHANGED', stale?.kind === 'CHANGED', stale);
    await call('write', at('src', 'a.txt'), 'three', null);
    check('a write with no time is made', fs.readFileSync(at('src', 'a.txt'), 'utf8') === 'three', null);

    const picked = await call('pick', 'folder');
    const saved = await call('pick', 'save', 'name.txt');
    check(
        'pick asks the page',
        json(picked) === json([at('src')]) && json(saved) === json([at('saved')]) && dialogs.length === 2,
        { picked, saved, dialogs }
    );

    const made = await call('create', root);
    const again = await call('create', root);
    check('create takes the first free name', made === at('untitled') && again === at('untitled 2'), [made, again]);
    const folderMade = await call('mkdir', root);
    check(
        'mkdir makes a folder',
        folderMade === at('untitled folder') && fs.statSync(folderMade).isDirectory(),
        folderMade
    );
    const renamed = await call('rename', again, 'b.txt');
    check('rename', renamed === at('b.txt') && fs.existsSync(renamed), renamed);
    const moved = await call('move', renamed, folderMade);
    check('move', moved === at('untitled folder', 'b.txt') && fs.existsSync(moved), moved);
    // Nothing is put in the person's trash: what is trashed is a path that names nothing, which is refused.
    const nowhere = at('nothing here');
    const trashed = await rejection(call('trash', nowhere));
    check('a trash of what is not there is refused', !!trashed, trashed);
    const gone = await rejection(call('move', nowhere, root));
    check('a move of what is gone is GONE', gone?.kind === 'GONE', gone);

    const listed = await call('list', at('src'));
    check(
        'list sorts numbers by value',
        json(listed.map((entry) => entry.name)) === json(['a.txt', 'file9.txt', 'file10.txt']),
        listed
    );
    const top = await call('list', root);
    check('list puts folders first', top[0].folder === true && top.at(-1).folder === false, top);
    const listedGone = await rejection(call('list', at('none')));
    check('a listing of nothing is GONE', listedGone?.kind === 'GONE', listedGone);

    const walked = await call('files', root, { fresh: true });
    check(
        'files walks past skipped folders',
        walked.truncated === false &&
            walked.files.includes('src/file9.txt') &&
            !walked.files.some((file) => file.startsWith('node_modules')),
        walked
    );

    const found = await call('search', root, 'apple', { word: true });
    check(
        'a search that finds nothing answers its pattern',
        found.total === 0 && found.files.length === 0 && found.pattern.flags === 'iu',
        found
    );
    fs.writeFileSync(at('src', 'a.txt'), 'one apple\nApple pie\r\npineapple');
    const word = await call('search', root, 'apple', { word: true });
    const matches = word.files[0]?.matches ?? [];
    check(
        'a search finds a word',
        word.total === 2 &&
            word.files.length === 1 &&
            json(matches.map((match) => [match.line, match.column, match.hit])) ===
                json([
                    [1, 4, 'apple'],
                    [2, 0, 'Apple'],
                ]) &&
            matches[1]?.text === 'Apple pie',
        word
    );
    const scoped = await call('search', root, 'pear', { folders: ['src', 'gone'], include: 'file9*' });
    check(
        'a search keeps to its folders and globs',
        scoped.total === 1 && /No longer there: gone/.test(scoped.warning),
        scoped
    );
    const noFolder = await rejection(call('search', root, 'pear', { folders: ['gone'] }));
    check('a search of folders all gone is GONE', noFolder?.kind === 'GONE', noFolder);
    const empty = await call('search', root, '', {});
    check('an empty query finds nothing', empty.total === 0 && empty.stoppedBy === '', empty);

    const watched = await call('watch', [at('src')]);
    check('watch answers the folders', json(watched) === json([at('src')]), watched);
    await new Promise((resolve) => setTimeout(resolve, 300));
    // What the disk tells late of the writes before the watch is not this write's.
    events.length = 0;
    fs.writeFileSync(at('src', 'file9.txt'), 'plum');
    await new Promise((resolve) => setTimeout(resolve, 1200));
    check('a write in a watched folder is heard', json(events) === json([['changed', at('src')]]), events);
    await call('watch', []);

    await module.dispose();
    module.close();
    await module.exited;
    fs.rmSync(root, { recursive: true, force: true });

    for (const line of failed) console.error(line);
    console.log(`editor-file-system: ${count - failed.length}/${count} passed`);
    process.exit(failed.length ? 1 : 0);
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
