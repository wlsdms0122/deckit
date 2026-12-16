// Deckit.app of the native app, signed ad hoc: a DeckitApp executable, the archive the last build made put together
// in its resources (app.js: assemble) with the reader every page loads beside it, and the app's icon. `make()` makes
// the one a check runs, in .build/native/, from a debug build; `release(executable)` the one `deckit build native`
// makes, in .build/native-release/, from the release executable given, the one made before staying until the new one
// verifies. Run alone with an executable, it makes the release app and prints what it made; without, the check's,
// and prints its path.
const fs = require('fs');
const path = require('path');
const { execFileSync, spawnSync } = require('child_process');
const { builtArchive, assemble, icon } = require('./app.js');

const ROOT = path.join(__dirname, '..', '..');
const PACKAGE = path.join(ROOT, 'source', 'deckit');
const READER = path.join(PACKAGE, 'deckit-electron', 'read', 'reader.js');

// Makes the check's app afresh and answers its path.
function make() {
    execFileSync('swift', ['build', '--package-path', PACKAGE, '--product', 'DeckitApp'], { stdio: 'inherit' });
    const bin = execFileSync('swift', ['build', '--package-path', PACKAGE, '--show-bin-path'], { encoding: 'utf8' });
    const app = path.join(ROOT, '.build', 'native', 'Deckit.app');
    fs.rmSync(app, { recursive: true, force: true });
    put(path.join(bin.trim(), 'DeckitApp'), app);
    const signed = spawnSync('codesign', ['--force', '--deep', '--sign', '-', app], { encoding: 'utf8' });
    if (signed.status !== 0) throw new Error(`${signed.stderr.trim()}\nDeckit.app could not be signed`);
    return app;
}

// Makes the release app from `executable` and answers what it made.
function release(executable) {
    const app = path.join(ROOT, '.build', 'native-release', 'Deckit.app');
    const made = app + '.new';
    const refuse = (message) => {
        fs.rmSync(made, { recursive: true, force: true });
        throw new Error(message);
    };
    fs.rmSync(made, { recursive: true, force: true });
    const version = put(executable, made);
    const signed = spawnSync('codesign', ['--force', '--deep', '--sign', '-', made], { encoding: 'utf8' });
    if (signed.status !== 0) refuse(`${signed.stderr.trim()}\nDeckit.app could not be signed: the last one stays`);
    if (spawnSync('codesign', ['--verify', '--deep', '--strict', made], { stdio: 'inherit' }).status !== 0)
        refuse('Deckit.app does not verify: the last one stays');
    fs.rmSync(app, { recursive: true, force: true });
    fs.renameSync(made, app);
    return `made .build/native-release/Deckit.app (deckit ${version}, dev.deckit.app, signed ad hoc)`;
}

// The app put together at `app` around `executable`, unsigned: answers deckit's version in it.
function put(executable, app) {
    const contents = path.join(app, 'Contents');
    const resources = assemble(builtArchive(), path.join(contents, 'Resources'));
    fs.writeFileSync(path.join(resources, 'reader.js'), require(READER).READER);
    icon(resources);
    fs.mkdirSync(path.join(contents, 'MacOS'));
    fs.copyFileSync(executable, path.join(contents, 'MacOS', 'Deckit'));
    const { version } = JSON.parse(fs.readFileSync(path.join(resources, 'deckit', 'deckit.json'), 'utf8'));
    const keys = {
        CFBundleExecutable: 'Deckit',
        CFBundleIdentifier: 'dev.deckit.app',
        CFBundleName: 'Deckit',
        CFBundleDisplayName: 'Deckit',
        CFBundleIconFile: 'Deckit',
        CFBundleIconName: 'Deckit',
        CFBundlePackageType: 'APPL',
        CFBundleShortVersionString: version,
        CFBundleVersion: version,
        LSMinimumSystemVersion: '14.0',
        NSPrincipalClass: 'NSApplication',
    };
    const plist = path.join(contents, 'Info.plist');
    fs.writeFileSync(plist, JSON.stringify(keys));
    execFileSync('plutil', ['-convert', 'xml1', plist]);
    return version;
}

module.exports = { make, release };

if (require.main === module) {
    try {
        const executable = process.argv[2];
        console.log(executable ? release(executable) : make());
    } catch (e) {
        console.error(e.message);
        process.exit(1);
    }
}
