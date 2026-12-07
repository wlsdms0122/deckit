// Between a mod's page and main, about the mod's records.
import * as CHANNEL from '../../../deckit-sdk/deckit/channel/index.js';

export const readRecord = CHANNEL.pageToMain(
    'deckit-shell:record-read',
    { key: 'string' },
    { reply: true, sync: true, guard: CHANNEL.GUARD.MOD }
);
export const writeRecord = CHANNEL.pageToMain(
    'deckit-shell:record-write',
    { key: 'string', value: 'any' },
    { reply: true, guard: CHANNEL.GUARD.MOD }
);
export const removeRecord = CHANNEL.pageToMain(
    'deckit-shell:record-remove',
    { key: 'string' },
    { reply: true, guard: CHANNEL.GUARD.MOD }
);
export const recordKeys = CHANNEL.pageToMain(
    'deckit-shell:record-keys',
    {},
    { reply: true, sync: true, guard: CHANNEL.GUARD.MOD }
);
// The values of a mod that runs no page, kept by main in the storage its pages keep them in: `member` is `get`,
// answered the value under `key` or null for none, `set`, keeping `value` under it, or `remove`.
export const values = CHANNEL.pageToMain(
    'deckit-shell:record-values',
    { member: 'string', key: 'string', value: 'any?' },
    { reply: true, sync: true, guard: CHANNEL.GUARD.MOD }
);
