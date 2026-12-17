// Deckit.app's Electron entry: deckit's main bundles, the app's own files, then the environment, connect, the main
// process modules' attach, the web engine's and the shell's, and the app's menu once Electron is ready.
const path = require('path');
const { app } = require('electron');

// Run unpackaged, Electron's default app loads this folder; Deckit.app has none. Not app.isPackaged: Electron reads
// that off the executable's name, which Deckit.app keeps as Electron's. Unpackaged, it keeps its data in the folder
// DECKIT_DATA names, and what WebKit keeps of its pages under an id that folder's own (config/config.js), so it never
// reads the person's; a restart is asked of whoever started it, by exiting with RESTART.
const UNPACKAGED = !!process.defaultApp;
const RESTART = 75;
if (UNPACKAGED) {
    if (!process.env.DECKIT_DATA)
        throw new Error('[deckit] run unpackaged, Deckit.app needs DECKIT_DATA: its data folder');
    app.setPath('userData', process.env.DECKIT_DATA);
}

if (!app.requestSingleInstanceLock()) {
    app.quit();
} else {
    const ELECTRON = require('./deckit/main.js');
    const DECKIT = require('./deckit/shell-main.js');
    const { config, folders } = require('./config/config.js');
    const { createWindow } = require('./window/window.js');
    const { createApp } = require('./app/app.js');
    const { createTheme } = require('./theme/theme.js');
    const { setMenu } = require('./menu/menu.js');
    // A restart is a quit, so every mod stops first. relaunch() only queues the new instance.
    const restart = () => {
        if (UNPACKAGED) app.once('quit', () => app.exit(RESTART));
        else app.relaunch();
        app.quit();
    };
    const THEME = createTheme();
    // The app's windows are the ones the environment opens, asked for once the app shows one.
    const WINDOW = createWindow({ CONFIG: config, THEME, windows: () => environment.windows });
    const host = createApp({ WINDOW, THEME }).make({ restart });
    const environment = ELECTRON.environment({
        preload: path.join(__dirname, 'preload.js'),
        core: path.join(__dirname, 'deckit', require('./deckit/deckit.json').core),
        host,
    });
    const deckit = DECKIT.connect(environment, { host, config, folders });
    ELECTRON.attachMainProcess(deckit, environment);
    const web = DECKIT.attachWeb(deckit, environment);
    DECKIT.attach(deckit, environment, { host, web });
    // What the shell holds in this process, read by a test: the id of the overlay window it gives the keyboard.
    globalThis.deckitShell = Object.freeze({ keyOverlay: host.keyOverlay });
    app.whenReady().then(setMenu);
    // Closing the host window leaves the app running; the Dock icon and a second launch bring it back.
    app.on('activate', () => host.show());
    app.on('second-instance', () => host.show());
    app.on('window-all-closed', () => {});
}
