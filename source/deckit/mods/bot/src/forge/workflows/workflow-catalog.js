// The workflows of an instance: the YAML files under the daemon's working directory, each `{ path }`.
const workflowsOf = async (forge, instance) => {
    const { resources } = await forge.call('resource.list', {}, { instance });
    return resources.filter(({ path }) => /\.ya?ml$/.test(path)).map(({ path }) => ({ path }));
};

module.exports = { workflowsOf };
