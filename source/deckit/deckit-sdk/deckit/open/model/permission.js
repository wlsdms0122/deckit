// MARK: - Property
// The permissions this concept checks, as a person reads them before installing.
const FILE_HANDLERS = 'system.file-handlers';

const PERMISSIONS = Object.freeze([
    Object.freeze({
        id: FILE_HANDLERS,
        name: 'File Handlers',
        description: 'It can open files in the app for them, which can start programs.',
    }),
]);
// The picker (channel/: pageToMain) an address opened (open/protocol.js: open) is guarded by: system.file-handlers
// for a URL whose scheme is `file`, and none for anything else.
const PICKER = Object.freeze({
    field: 'url',
    part: 'scheme',
    by: Object.freeze({ file: FILE_HANDLERS }),
    otherwise: null,
});

// MARK: - Initializer
// MARK: - Public
// MARK: - Private

export { FILE_HANDLERS, PERMISSIONS, PICKER };
