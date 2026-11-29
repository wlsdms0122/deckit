// The inputs of a workflow as forge describes them, `{ name: { type, hint } }`, as the fields of a form: `type` is the
// type as forge spells it, and one that ends in `?` may be left out.
const fieldsOf = (spec) =>
    Object.entries(spec.inputs || {}).map(([name, { type, hint }]) => ({
        name,
        type: type.replace(/\?$/, ''),
        optional: type.endsWith('?'),
        hint,
    }));

// What the fields hold, as forge takes them: a String as it was typed, and a value of any other type from its JSON.
const inputsOf = (fields, draft) => {
    const inputs = {};
    for (const field of fields) {
        const raw = draft[field.name] ?? '';
        if (raw === '' && field.optional) continue;
        if (field.type === 'String') {
            inputs[field.name] = raw;
            continue;
        }
        try {
            inputs[field.name] = JSON.parse(raw);
        } catch {
            throw new Error(`${field.name}: enter ${field.type} as JSON`);
        }
    }
    return inputs;
};

module.exports = { fieldsOf, inputsOf };
