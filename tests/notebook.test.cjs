/* eslint-disable @typescript-eslint/no-require-imports */
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const ts = require('typescript');
require.extensions['.ts'] = (module, filename) => {
  const { outputText } = ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022, esModuleInterop: true },
  });
  module._compile(outputText, filename);
};
const { parseVerseGroup } = require('../lib/verse-lookup.ts');
const { writeNotebook, readNotebooks, deleteNotebook, NOTEBOOK_KEY } = require('../lib/notebook.ts');
const books = [{ id: 'John', name: 'Yohana', chapterCount: 21 }, { id: 'Ps', name: 'Zaburi', chapterCount: 150 }];
test('batch references support all app languages and disjoint ranges without dropping invalid text', () => {
  for (const input of ['John 3:16–18,20; Psalms 23:1-6', 'Jean 3:16–18,20; Psaumes 23:1-6', 'Yohana 3:16–18,20; Zaburi 23:1-6']) {
    assert.deepEqual(parseVerseGroup(input, books).map(r => [r.book.id, r.chapter, r.first, r.last]), [['John',3,16,18], ['John',3,20,20], ['Ps',23,1,6]]);
  }
  for (const input of ['John 3:18-16', 'John 0:1', 'John 22:1', 'John 3:16; unknown', 'John 3:16 garbage', 'John 3:0', '']) assert.throws(() => parseVerseGroup(input, books));
});
test('notebook remains device local, preserves dates and exposes failed writes', () => {
  const data = new Map();
  global.localStorage = { getItem: k => data.get(k) ?? null, setItem: (k, v) => data.set(k, v) };
  global.window = { dispatchEvent: () => {} };
  const note = { id: 'n1', title: '', createdAt: '2026-12-02T10:00:00Z', updatedAt: '2026-12-02T10:00:00Z', blocks: [{ heading: 'John 3:16', body: 'Hope', quote: 'Published fixture', color: 1, bold: true }] };
  writeNotebook(note); assert.deepEqual(readNotebooks(), [note]);
  writeNotebook({ ...note, title: 'Sermon' }); assert.equal(readNotebooks().length, 1); assert.equal(readNotebooks()[0].createdAt, note.createdAt);
  localStorage.setItem = () => { throw new Error('Quota exceeded'); };
  assert.throws(() => writeNotebook({ ...note, title: 'Unsaved' }), /Quota/);
  assert.equal(readNotebooks()[0].title, 'Sermon');
  localStorage.setItem = (k, v) => data.set(k, v);
  deleteNotebook('n1'); assert.deepEqual(readNotebooks(), []);
  data.set(NOTEBOOK_KEY, '{damaged'); assert.throws(readNotebooks);
});
