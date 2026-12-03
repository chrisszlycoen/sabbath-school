/* eslint-disable @typescript-eslint/no-require-imports -- Load source with the project's compiler. */
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const Module = require('node:module');
const ts = require('typescript');

require.extensions['.ts'] = (module, filename) => {
  const { outputText } = ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 },
  });
  module._compile(outputText, filename);
};
const rows = [
  ...Array.from({ length: 920 }, (_, i) => ({ collectionId: 'sda-hymnal-en', number: i + 1, title: i === 694 || i === 695 ? 'Shared title' : `Entry ${i + 1}`, firstLine: 'Published text', author: null })),
  { collectionId: 'sda-hymnal-rw', number: 1, title: 'Published Kinyarwanda', firstLine: 'Published text', author: null },
];
// Minimal database predicate evaluator; tests exercise the complete query and
// pagination contract without accessing a production database.
function matches(row, where) {
  return Object.entries(where).every(([key, value]) => {
    if (key === 'AND') return value.every(condition => matches(row, condition));
    if (key === 'OR') return value.some(condition => matches(row, condition));
    if (typeof value !== 'object') return row[key] === value;
    if ('contains' in value) return (row[key] ?? '').toLowerCase().includes(value.contains.toLowerCase());
    return (value.gte === undefined || row[key] >= value.gte) && (value.lte === undefined || row[key] <= value.lte);
  });
}
const db = { hymn: {
  count: async ({ where }) => rows.filter(row => matches(row, where)).length,
  findMany: async ({ where, skip, take }) => rows.filter(row => matches(row, where)).sort((a, b) => a.number - b.number).slice(skip, skip + take),
} };
const originalLoad = Module._load;
Module._load = function(request, parent, ...rest) {
  if (request === './db' && parent.filename.endsWith('/lib/hymns.ts')) return { db };
  return originalLoad.call(this, request, parent, ...rest);
};
const { listHymns } = require('../lib/hymns.ts');
Module._load = originalLoad;

test('English hymn and responsive reading sections have independent totals and pagination', async () => {
  const hymns = await listHymns('sda-hymnal-en', { section: 'hymns', page: 18 });
  assert.equal(hymns.total, 695);
  assert.equal(hymns.pages, 18);
  assert.deepEqual(hymns.hymns.map(row => row.number), Array.from({ length: 15 }, (_, i) => i + 681));
  const readings = await listHymns('sda-hymnal-en', { section: 'readings' });
  assert.equal(readings.total, 225);
  assert.equal(readings.pages, 6);
  assert.equal(readings.hymns[0].number, 696);
  const last = await listHymns('sda-hymnal-en', { section: 'readings', page: 6 });
  assert.equal(last.hymns.at(-1).number, 920);
  assert.equal(last.hymns.length, 25);
});

test('numeric and text searches cannot escape the selected section', async () => {
  for (const [section, query] of [['hymns', '696'], ['readings', '695']]) {
    const result = await listHymns('sda-hymnal-en', { section, query });
    assert.equal(result.total, 0);
    assert.deepEqual(result.hymns, []);
  }
  for (const [section, expected] of [['hymns', 695], ['readings', 696]]) {
    const result = await listHymns('sda-hymnal-en', { section, query: ' Shared title ' });
    assert.equal(result.total, 1);
    assert.equal(result.hymns[0].number, expected);
  }
});

test('legacy lists and other hymn collections retain their existing behaviour', async () => {
  assert.equal((await listHymns('sda-hymnal-en')).total, 920);
  assert.equal((await listHymns('sda-hymnal-rw', { section: 'readings' })).total, 1);
});
