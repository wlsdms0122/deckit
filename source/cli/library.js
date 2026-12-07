// The packages as the build reads them: deckit-electron, the environment deckit runs on in Electron, deckit-shell, deck
// and deckit with the shell on them, and deckit-sdk, the library a mod links and the frameworks a page is handed, each
// a package of ES modules under source/deckit, and the bundles deckit is carried in. A file is named by its path under
// source/deckit.
const fs = require('fs');
const path = require('path');

const DECKIT = path.join(__dirname, '..', 'deckit');
// Which may depend on which is the check's (source/cli/command/check).
const PACKAGES = ['deckit-electron', 'deckit-sdk', 'deckit-shell'];
// The SDK's folders a mod links into its own bundle, by their paths under source/deckit: the SDK's plain entries are in
// them, and its owners' folders are entries only to a package that resolves with the condition "os".
const LINKED = ['deckit-sdk/match', 'deckit-sdk/path'];
const MODS = path.join(DECKIT, 'mods');
const APP = path.join(DECKIT, 'deckit-app');
const ESBUILD = 'esbuild@0.28.2';
// Each bundle: the file it starts from, how it loads, and for a renderer's, the global the preload starts it by. Main's
// bundles are CommonJS modules a host app requires; a renderer's run as they are in the preload.
const BUNDLES = {
    main: { entry: 'deckit-electron/main.js', format: 'cjs', platform: 'node', target: 'node22' },
    'shell-main': { entry: 'deckit-shell/main.js', format: 'cjs', platform: 'node', target: 'node22' },
    renderer: {
        entry: 'deckit-electron/renderer.js',
        format: 'iife',
        platform: 'browser',
        target: 'safari17',
        global: 'DeckitRenderer',
    },
    'shell-renderer': {
        entry: 'deckit-shell/renderer.js',
        format: 'iife',
        platform: 'browser',
        target: 'safari17',
        global: 'DeckitShellRenderer',
    },
};

// A "/" starts a regular expression where a value is expected: after one of these, or at the start.
const VALUE_BEFORE = '(,=:[!&|?{};+-*%<>~^';

// Code without its comments, so a name in a comment is not taken for a use. A scanner, not a pattern: a string,
// a template or a regular expression may hold what looks like a comment's start.
function code(text) {
    let out = '';
    let at = 0;
    const last = () => out.trimEnd().slice(-1);
    while (at < text.length) {
        const character = text[at];
        const next = text[at + 1];
        if (character === '/' && next === '*') {
            const end = text.indexOf('*/', at + 2);
            at = end < 0 ? text.length : end + 2;
            out += ' ';
        } else if (character === '/' && next === '/') {
            const end = text.indexOf('\n', at);
            at = end < 0 ? text.length : end;
        } else if (character === '"' || character === "'" || character === '`') {
            const start = at++;
            while (at < text.length && text[at] !== character) at += text[at] === '\\' ? 2 : 1;
            out += text.slice(start, ++at);
        } else if (character === '/' && (last() === '' || VALUE_BEFORE.includes(last()))) {
            const start = at++;
            let inClass = false;
            while (at < text.length && (inClass || text[at] !== '/') && text[at] !== '\n') {
                if (text[at] === '\\') at++;
                else if (text[at] === '[') inClass = true;
                else if (text[at] === ']') inClass = false;
                at++;
            }
            out += text.slice(start, ++at);
        } else {
            out += character;
            at++;
        }
    }
    return out;
}

// Code without its comments, its strings or its regular expressions, each left empty, so a word in one is not taken
// for a use. What a template puts in with `${...}` is code, and stays.
function bare(text) {
    let out = '';
    let at = 0;
    const plain = code(text);
    const last = () => out.trimEnd().slice(-1);
    while (at < plain.length) {
        const character = plain[at];
        if (character === '"' || character === "'") {
            at++;
            while (at < plain.length && plain[at] !== character) at += plain[at] === '\\' ? 2 : 1;
            at++;
            out += "''";
        } else if (character === '`') {
            at++;
            out += '`';
            while (at < plain.length && plain[at] !== '`') {
                if (plain[at] === '\\') at += 2;
                else if (plain[at] === '$' && plain[at + 1] === '{') {
                    let depth = 1;
                    const start = (at += 2);
                    while (at < plain.length && depth) {
                        if (plain[at] === '{') depth++;
                        else if (plain[at] === '}') depth--;
                        at++;
                    }
                    out += '${' + bare(plain.slice(start, at - 1)) + '}';
                } else at++;
            }
            at++;
            out += '`';
        } else if (character === '/' && (last() === '' || VALUE_BEFORE.includes(last()))) {
            at++;
            let inClass = false;
            while (at < plain.length && (inClass || plain[at] !== '/') && plain[at] !== '\n') {
                if (plain[at] === '\\') at++;
                else if (plain[at] === '[') inClass = true;
                else if (plain[at] === ']') inClass = false;
                at++;
            }
            at++;
            out += '/(?:)/';
        } else {
            out += character;
            at++;
        }
    }
    return out;
}

// What a package says of itself in its package.json, by paths under source/deckit: its entries, what a package that
// depends on it imports of it, those of them a package resolving with no condition reaches (plain), and the packages
// it depends on. An export is a file, or {"os": file} for a package resolving with the condition "os"; a file with a
// "*" names every script it matches, the "*" standing for any part of a path.
function surfaceOf(name) {
    const described = JSON.parse(fs.readFileSync(path.join(DECKIT, name, 'package.json'), 'utf8'));
    const scripts = filesOf(name);
    const named = (entry) => {
        const file = path.posix.join(name, entry);
        if (!file.includes('*')) return [file];
        const [before, after] = file.split('*');
        return scripts.filter((each) => each.startsWith(before) && each.endsWith(after));
    };
    const exports = Object.values(described.exports || {});
    return {
        entries: new Set(exports.flatMap((entry) => named(typeof entry === 'string' ? entry : entry.os))),
        plain: new Set(exports.filter((entry) => typeof entry === 'string').flatMap(named)),
        depends: new Set(Object.keys(described.dependencies || {})),
    };
}

// deckit's own mods, by their folders' names: the folders under mods/ with a manifest.
function mods() {
    return fs
        .readdirSync(MODS, { withFileTypes: true })
        .filter((entry) => entry.isDirectory() && fs.existsSync(path.join(MODS, entry.name, 'manifest.toml')))
        .map(({ name }) => name)
        .sort();
}

// Every script of the packages, by its path under source/deckit.
function files() {
    return PACKAGES.flatMap(filesOf).sort();
}

// Every script under a folder, by its path under source/deckit.
function filesOf(folder) {
    return fs.readdirSync(path.join(DECKIT, folder), { withFileTypes: true }).flatMap((entry) => {
        const relative = path.posix.join(folder, entry.name);
        if (entry.isDirectory()) return filesOf(relative);
        return entry.name.endsWith('.js') ? [relative] : [];
    });
}

// What a file imports: each `import ... from`, `export ... from` and bare `import '...'`, with the file a relative
// path names, or null for a package.
function importsOf(file) {
    const plain = code(fs.readFileSync(path.join(DECKIT, file), 'utf8'));
    const statements = /^\s*(?:(?:import|export)\b[^;'"]*?\bfrom\s*|import\s*)(['"])([^'"]+)\1/gm;
    return [...plain.matchAll(statements)].map(([, , spec]) => ({
        spec,
        file: spec.startsWith('.') ? path.posix.normalize(path.posix.join(path.posix.dirname(file), spec)) : null,
    }));
}

// The files a bundle carries: the one it starts from and every file that one imports, through and through.
function reach(entry) {
    const seen = new Set();
    const visit = (file) => {
        const full = path.join(DECKIT, file);
        if (seen.has(file) || !fs.existsSync(full) || !fs.statSync(full).isFile()) return;
        seen.add(file);
        for (const imported of importsOf(file)) if (imported.file) visit(imported.file);
    };
    visit(entry);
    return seen;
}

// What every page deckit makes runs in deckit's world as each of its documents starts, from the built library folder
// `folder`: the renderer bundles deckit-app/bundle.js names, in its order, then what the environment gives the page,
// handed to the shell's start with the main process modules' layer, in a function of its own, so what the bundles
// declare stays in it.
function pageScript(folder) {
    const built = JSON.parse(fs.readFileSync(path.join(folder, 'deckit.json'), 'utf8'));
    const read = (bundle) => fs.readFileSync(path.join(folder, built.bundles[bundle].file), 'utf8');
    const renderer = built.bundles.renderer.global;
    return (
        [
            '(() => {',
            // The page's globals before the bundles run, so boot can take away every one they added.
            'const before = new Set(Object.keys(globalThis));',
            ...require(path.join(APP, 'bundle.js')).preload.map(read),
            `const environment = ${renderer}.boot({ before });`,
            `if (environment) ${built.bundles['shell-renderer'].global}.start(environment, { layers: ${renderer}.LAYERS });`,
            '})();',
        ].join('\n;\n') + '\n'
    );
}

module.exports = {
    DECKIT,
    PACKAGES,
    LINKED,
    MODS,
    APP,
    ESBUILD,
    BUNDLES,
    code,
    bare,
    surfaceOf,
    mods,
    files,
    importsOf,
    reach,
    pageScript,
};
