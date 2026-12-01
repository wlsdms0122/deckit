// The kit's parts as a page's reader answers them in the app under test: the window probe draws one of each in its
// window, and what the reader tells of that page is held, line by line, to what each part is to whoever reads it.
// Then glass as it comes and goes: the probe shows a popover and puts it away, and the material laid under it is
// watched in the views of the app's windows, a few times a frame.
const path = require('path');
const { pathToFileURL } = require('url');
const { sleep } = require('./devtools.js');
const { asked } = require('./read.js');

const MODEL = pathToFileURL(
    path.join(__dirname, '..', '..', 'deckit', 'deckit-shell', 'shell', 'desktop', 'model', 'reading.js')
).href;
const PROBE = 'window-probe';

// The material views of every window of the app's, each line of WebKit's module's tree, in the main process.
const MATERIALS = `webkit.windows().flatMap((id) => webkit.tree(id).split('\\n')).filter((line) => /^ *MaterialView /.test(line)).map((line) => line.trim())`;

// The parts in the order the probe draws them, under what the probe's window always shows, without their refs.
const PARTS = `button "Install"
list "Plain" (2 items, 2 in view)
  listitem "one"
  listitem "two"
listbox "Chosen" (2 items, 2 in view)
  option "one"
  option "two" [selected]
tablist "Tabs" (2 items, 2 in view)
  tab "one" [selected]
  tab "two"
tree "Tree" (2 items, 2 in view)
  treeitem "src" [expanded]
  treeitem "a.js"
textbox "Name" [value ""]
textbox "Find" [value ""]
button "Less"
spinbutton "Size" [value "12"]
button "More"
button "Add"
button "Close"
button "Match Case" [not pressed]
button "Save"
radiogroup "Mode"
  radio "Files" [checked]
  radio "Find" [unchecked]
switch "Wrap" [checked]
combobox "Font" [not expanded, haspopup=listbox, value "Default"]
group "Group"
  button "Group" [expanded]
navigation "Path"
  button "Home"
  button "Here" [current=page]
toolbar "Bar"`;

async function run({ check, main, open, page, show }) {
    const shown = await open(PROBE);
    await show(PROBE);
    const probe = await page(`deckit://${PROBE}.mod`);
    const { elementLine } = await import(MODEL);
    const read = await asked(main);
    const draw = (on) => probe.evaluate(`document.dispatchEvent(new CustomEvent('test-kit', { detail: ${on} }))`);
    await draw(true);
    await sleep(500);
    const outline = await read('outline', shown.id);
    await draw(false);
    const text = (outline.lines ?? [])
        .map((line) => '  '.repeat(line.depth) + elementLine(line).replace(/ \d+\.\d+$/, ''))
        .join('\n');
    check('kit: each part reads as its role, its name and its states', text === PARTS, text || JSON.stringify(outline));
    await glassChecks({ check, main, probe });
}

// The popover's material: laid from the first frame it is drawn, at less than all of it, told again as it moves until
// it stands at all of it, then fading out with it and gone once it is.
async function glassChecks({ check, main, probe }) {
    const glass = (on) => probe.evaluate(`document.dispatchEvent(new CustomEvent('test-glass', { detail: ${on} }))`);
    const before = new Set(await main(`return ${MATERIALS}`));
    const watched = main(`
        const seen = [];
        const end = Date.now() + 2500;
        while (Date.now() < end) {
            seen.push(${MATERIALS});
            await new Promise((resolve) => setTimeout(resolve, 4));
        }
        return seen;`);
    await sleep(300);
    await glass(true);
    await sleep(1000);
    await glass(false);
    const seen = await watched;
    // Each look: the popover's material, `{ line, alpha }`, or null.
    const looks = (Array.isArray(seen) ? seen : []).map((lines) => {
        const line = lines.find((each) => !before.has(each));
        return line ? { line, alpha: Number(/ alpha ([\d.]+)/.exec(line)?.[1] ?? 1) } : null;
    });
    const first = looks.findIndex(Boolean);
    const still = looks.findIndex((look, at) => at > first && look?.alpha === 1);
    const coming = new Set(looks.slice(first, still).map((look) => look?.line));
    check(
        'kit: glass has its material from the first frame it is drawn, at less than all of it, told again as it moves, ' +
            'and at all of it once still',
        first > 0 && still > first && looks[first].alpha < 1 && coming.size > 1 && !coming.has(undefined),
        { first, still, coming: [...coming], seen: Array.isArray(seen) ? seen.length : seen }
    );
    const last = looks.findLastIndex(Boolean);
    const going = looks.slice(still, last + 1).filter((look) => look?.alpha < 1);
    check(
        'kit: glass has its material as it goes, fading out with it, and none once it is gone',
        still > 0 && going.length > 0 && last < looks.length - 1 && looks.slice(last + 1).every((look) => !look),
        { still, last, going: going.map(({ line }) => line), looks: looks.length }
    );
}

module.exports = { run };
