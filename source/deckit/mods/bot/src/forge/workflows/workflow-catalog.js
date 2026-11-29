// The workflows of a session: the YAML files under the daemon's working directory, each `{ path }`.
const workflowsOf = async (forge, session) => {
    const { resources } = await forge.call('resource.list', {}, { session });
    return resources.filter(({ path }) => /\.ya?ml$/.test(path)).map(({ path }) => ({ path }));
};

module.exports = { workflowsOf };
