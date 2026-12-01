module.exports = class {
    start(deckit) {
        deckit.exports.register({
            connect: () => ({
                runCommand: (id, args, { released }) => {
                    released()
                        .then(() => deckit.openExternal('https://said.test/let-go/' + id))
                        .catch(() => {});
                    return 1;
                },
            }),
        });
    }
};
