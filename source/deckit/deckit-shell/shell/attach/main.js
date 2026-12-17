import { answered } from '../../deckit/connect/main.js';
import { checked } from '../../deckit/environment/index.js';
import * as STYLE_PERMISSION from '../../../deckit-sdk/shell/style/model/permission.js';
import * as FONTS_PERMISSION from '../../../deckit-sdk/shell/fonts/model/permission.js';
import * as WINDOW_PERMISSION from '../../../deckit-sdk/shell/window/model/permission.js';
import * as KEY_PERMISSION from '../../../deckit-sdk/shell/key/model/permission.js';
import * as SEATS_PERMISSION from '../../../deckit-sdk/shell/seats/model/permission.js';
import * as SPACES_PERMISSION from '../../../deckit-sdk/shell/spaces/model/permission.js';
import * as ENVIRONMENT from '../environment/index.js';
import { createDrop } from '../drop/main.js';
import { createSurface } from '../surface/main.js';
import { createPage } from '../page/main.js';
import * as SHELL_LAYER from '../../../deckit-sdk/shell/mod/model/layer.js';
import { createRegion } from '../region/main.js';
import { createDesktop } from '../desktop/main.js';
import { createApps } from '../apps/main.js';
import { createSeats } from '../seats/main.js';
import { createSpaces } from '../spaces/main.js';
import { createStyle } from '../style/main.js';
import { createTheme } from '../theme/main.js';
import { createFonts } from '../fonts/main.js';
import { createWindows } from '../window/main.js';
import { createOverlay } from '../overlay/main.js';
import { createKey } from '../key/main.js';
import { createFiles } from '../files/main.js';
import { createIcons } from '../mods/icon.js';
import * as FIELD from '../../../deckit-sdk/shell/mods/field.js';

// MARK: - Property
// What the host app answers the UI: where it is shown.
const ATTACH_ANSWERS = ['start', 'show', 'desktopTitled', 'showWindow', 'closeWindow'];
// The permissions the UI defines, in the order a person reads them: the windows', the keys', the look's, the seats',
// then the spaces'.
const SHELL_PERMISSIONS = [
    WINDOW_PERMISSION,
    KEY_PERMISSION,
    STYLE_PERMISSION,
    FONTS_PERMISSION,
    SEATS_PERMISSION,
    SPACES_PERMISSION,
];
// The UI is attached once, to what connect answered.
let attached = false;

// MARK: - Public
// How a host app puts deckit's UI on deckit, once, before it is ready: `deckit` is what connect answered,
// `environment` what the environment gives the UI (environment: SHELL), `host` answers where the UI is shown, `web`
// is what the web engine's attach answered, the UI laying the web pages mods show and taking the keys pressed in each
// as the web engine adopts it. The UI starts with deckit, before any mod launches, and hands the host's `start` what
// the host drives of it: `setTheme`, `desktop`, `openWindow`, `untaken()`, how many changes of the seats and the
// spaces it told a mod's page of its own accord and the page has not yet taken, and `keyOverlay()`, the control of
// the overlay window the shell gives the keyboard, or null.
function attach(deckit, environment, { host, web } = {}) {
    if (attached) throw new Error('[deckit] attach is called once');
    if (!answered()) throw new Error('[deckit] attach comes after connect');
    if (deckit !== answered()) throw new Error('[deckit] attach takes what connect answered');
    const ENV = checked(environment, ENVIRONMENT.SHELL, 'the environment');
    const missing = ATTACH_ANSWERS.filter((name) => typeof host?.[name] !== 'function');
    if (missing.length) throw new Error(`[deckit] the host does not answer ${missing.join(', ')}`);
    attached = true;
    for (const key of FIELD.KEYS) deckit.fields.define(key);
    for (const model of SHELL_PERMISSIONS)
        for (const permission of model.PERMISSIONS) deckit.permissions.define(permission);
    // What the shell keeps of the person's, in a folder of its own.
    const STATE = deckit.stateIn('shell');
    const KEY = createKey({ deckit, state: STATE, keys: ENV.keys });
    web.onPage((page) => KEY.listen(page));
    const PAGES = createPage({ deckit, web, pages: ENV.pages });
    const OVERLAY = createOverlay({ deckit, web, PAGES, KEY });
    // A stage, held to what a stage is as the environment makes it.
    const makeStage = () => checked(ENV.stage(), ENVIRONMENT.STAGE, 'a stage');
    const ICONS = createIcons({ deckit });
    const REGION = createRegion({ deckit, ICONS });
    const DROP = createDrop({ deckit, PAGES });
    const SURFACE = createSurface({ deckit });
    const DESKTOP = createDesktop({
        REGION,
        PAGES,
        OVERLAY,
        KEY,
        makeStage,
        actionOnDoubleClick: ENV.actionOnDoubleClick,
        input: ENV.input,
        read: ENV.read,
        deckit,
        state: STATE,
        web,
        host,
    });
    const WINDOWS = createWindows({
        deckit,
        web,
        PAGES,
        OVERLAY,
        REGION,
        DESKTOP,
        KEY,
        makeStage,
        showWindow: (control, options) => host.showWindow(control, options),
        closeWindow: (control) => host.closeWindow(control),
    });
    const APPS = createApps({ deckit, DESKTOP, WINDOWS, ICONS, host });
    // What the shell keeps of a mod: the frames its windows were left at.
    deckit.stack(SHELL_LAYER.LAYER, {
        keeps: Object.freeze({
            kept: (id) => DESKTOP.keepsFramesOf(id),
            erase: (id) => DESKTOP.forgetFramesOf(id),
        }),
    });
    const STYLE = createStyle({ deckit });
    const THEME = createTheme({ deckit });
    const FONTS = createFonts({ deckit, state: STATE, installed: ENV.fonts });
    const FILES = createFiles({ deckit, dialogs: ENV.dialogs, reveal: ENV.reveal });
    const SEATS = createSeats({ deckit, DESKTOP });
    const SPACES = createSpaces({ deckit, DESKTOP, SEATS });
    deckit.onStart(() => {
        THEME.start({ draws: (sender) => !!deckit.mods.modOf(sender) || !!deckit.pages.nameOf(sender) });
        FONTS.start({ onChange: THEME.setFonts });
        STYLE.start();
        ICONS.start();
        OVERLAY.start({ keyboardOf: WINDOWS.keyboardOf });
        REGION.start();
        DROP.start();
        SURFACE.start();
        DESKTOP.start({ WINDOWS });
        SEATS.start();
        SPACES.start();
        WINDOWS.start();
        APPS.start();
        FILES.start();
        host.start({
            setTheme: THEME.set,
            desktop: DESKTOP.control,
            openWindow: WINDOWS.openWeb,
            untaken: () => SEATS.untaken() + SPACES.untaken(),
            keyOverlay: () => WINDOWS.keyOverlay()?.host.control ?? null,
        });
    });
}

export { attach };
