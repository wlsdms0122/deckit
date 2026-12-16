// A background mod that marks the revision of its own code beside the version its main process module answers, the one
// written beside the module's executable. The test places the module in its folder and makes its next revision.
const REVISION = '1';

class NativeVersion {
    async start(deckit, { mainProcess }) {
        const module = await mainProcess.start('native/Window');
        document.documentElement.dataset.version = `${REVISION} ${await module.version()}`;
    }
}

module.exports = NativeVersion;
