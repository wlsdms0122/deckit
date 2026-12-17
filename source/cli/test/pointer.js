// The pointer leaving a page for another laid over or under it in one window (deckit-web WebPageView), which the
// engine tells a document only in a key window: pointer.swift is built with the page's view and run, its window off
// every screen. Exits 1 with a line for each check that failed.
const fs = require('fs');
const path = require('path');
const { execFileSync, spawnSync } = require('child_process');

const root = path.join(__dirname, '..', '..', '..');
const web = path.join(root, 'source', 'deckit', 'deckit-web', 'Sources', 'DeckitWeb');
const out = path.join(root, '.build', 'test-pointer');
const LIMIT = 60000;

fs.mkdirSync(out, { recursive: true });
// The file with the top-level code is the one named main.swift.
fs.copyFileSync(path.join(__dirname, 'pointer.swift'), path.join(out, 'main.swift'));
execFileSync(
    'swiftc',
    [
        path.join(web, 'WebPageView.swift'),
        path.join(web, 'PointerRelay.swift'),
        path.join(web, 'TrackingGate.swift'),
        path.join(web, 'Model', 'PageMove.swift'),
        path.join(out, 'main.swift'),
        '-o',
        path.join(out, 'pointer'),
    ],
    { stdio: ['ignore', 'inherit', 'inherit'] }
);
const ran = spawnSync(path.join(out, 'pointer'), { encoding: 'utf8', timeout: LIMIT });
process.stdout.write(ran.stdout || '');
if (ran.status === null) console.log(`FAIL the pointer checks did not end in ${LIMIT} ms`);
process.exit(ran.status === 0 ? 0 : 1);
