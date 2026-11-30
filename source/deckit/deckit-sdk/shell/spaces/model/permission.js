// MARK: - Property
// What a mod holds to see the spaces and act on them, as a person reads it before installing. Only a system mod is
// granted it.
const SPACES = 'deckit.spaces';
const PERMISSIONS = Object.freeze([
    Object.freeze({
        id: SPACES,
        name: 'Spaces',
        description:
            'It can see the spaces, every window in each and who is where, and make, remove, name and order them, ' +
            'and move you and a window between them.',
        privileged: true,
    }),
]);

// MARK: - Initializer
// MARK: - Public
// MARK: - Private

export { SPACES, PERMISSIONS };
