module.exports = class {
    attach(shell, deckit) {
        const windows = new Map();
        const open = (options) => windows.set(options.name, shell.windows.open({ ...options, content: document.createElement('div') }));
        for (const options of [{"name": "main"}, {"name": "x"}]) open(options);
        deckit.events.on('mod-a:go', (command) => {
            if (command.open) open(command.open);
            else if (command.do) windows.get(command.name)[command.do]();
        });
    }
};
