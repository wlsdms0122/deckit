module.exports = class {
    attach(shell, deckit) {
        this.say = (what) => deckit.openExternal('https://said.test/' + what).catch(() => {});
        this.say('attach/mod-a');
    }
    reopen() {
        this.say('reopen/mod-a');
    }
};
