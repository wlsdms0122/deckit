module.exports = class {
    start(deckit) {
        this.deckit = deckit;
    }
    didOpen() {
        this.deckit.openExternal('https://said.test/did-open');
    }
};
