module.exports = class {
    start(deckit) {
        this.deckit = deckit;
    }
    open() {
        this.deckit.openExternal('https://said.test/open');
    }
};
