module.exports = class {
    start(deckit) {
        deckit.exports.register({
            connect: () => ({
                runCommand: async (id, args, { released }) => {
                    await released();
                    return "let go";
                },
            }),
        });
    }
};
