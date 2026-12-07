// Deckit.app of the native app in .build/native/, for a check: the DeckitApp executable `swift build` makes, the
// archive the last build made put together in its resources (app.js: assemble) with the reader every page loads beside
// it, signed ad hoc. Run alone, it makes the app and prints its path.
const fs = require('fs');
const path = require('path');
const { execFileSync, spawnSync } = require('child_process');
const { builtArchive, assemble } = require('./app.js');

const ROOT = path.join(__dirname, '..', '..');
const PACKAGE = path.join(ROOT, 'source', 'deckit');
const READER = path.join(PACKAGE, 'deckit-electron', 'read', 'reader.js');

// Makes the app afresh and answers its path.
function make() {
    const archive = builtArchive();
    execFileSync('swift', ['build', '--package-path', PACKAGE, '--product', 'DeckitApp'], { stdio: 'inherit' });
    const bin = execFileSync('swift', ['build', '--package-path', PACKAGE, '--show-bin-path'], { encoding: 'utf8' });
    const app = path.join(ROOT, '.build', 'native', 'Deckit.app');
    fs.rmSync(app, { recursive: true, force: true });
    const contents = path.join(app, 'Contents');
    const resources = assemble(archive, path.join(contents, 'Resources'));
    fs.writeFileSync(path.join(resources, 'reader.js'), require(READER).READER);
    fs.mkdirSync(path.join(contents, 'MacOS'));
    fs.copyFileSync(path.join(bin.trim(), 'DeckitApp'), path.join(contents, 'MacOS', 'Deckit'));
    const { version } = JSON.parse(fs.readFileSync(path.join(resources, 'deckit', 'deckit.json'), 'utf8'));
    const keys = {
        CFBundleExecutable: 'Deckit',
        CFBundleIdentifier: 'dev.deckit.app',
        CFBundleName: 'Deckit',
        CFBundleDisplayName: 'Deckit',
        CFBundlePackageType: 'APPL',
        CFBundleShortVersionString: version,
        CFBundleVersion: version,
        LSMinimumSystemVersion: '14.0',
        NSPrincipalClass: 'NSApplication',
    };
    const plist = path.join(contents, 'Info.plist');
    fs.writeFileSync(plist, JSON.stringify(keys));
    execFileSync('plutil', ['-convert', 'xml1', plist]);
    const signed = spawnSync('codesign', ['--force', '--deep', '--sign', '-', app], { encoding: 'utf8' });
    if (signed.status !== 0) throw new Error(`${signed.stderr.trim()}\nDeckit.app could not be signed`);
    return app;
}

module.exports = { make };

if (require.main === module) console.log(make());
