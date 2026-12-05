/* eslint-disable @typescript-eslint/no-require-imports */
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const ts = require('typescript');
require.extensions['.ts'] = (module, filename) => {
  const { outputText } = ts.transpileModule(require('node:fs').readFileSync(filename, 'utf8'), { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022, esModuleInterop: true } });
  module._compile(outputText, filename);
};
const { PublicationLibrary } = require('../lib/publication-library.ts');

test('legacy Kinyarwanda text, both cover formats and language catalogues survive migration', async () => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'sabbathlight-library-'));
  const rights = {status:'authorized',appRedistribution:true,coverRedistribution:true,evidenceUrl:'https://publisher.example/permission'};
  const editions = [
    {id:'legacy-rw',sourceSha256:'rw-hash',pageCount:2,languageCode:'rw',rights},
    {id:'new-fr',sourceSha256:'fr-hash',pageCount:2,languageCode:'fr',rights},
    {id:'missing-en',sourceSha256:'en-hash',pageCount:2,languageCode:'en',rights},
  ];
  const library = new PublicationLibrary(root, editions);
  try {
    for (const edition of editions.slice(0,2)) {
      const folder = path.join(root,edition.id); await fs.mkdir(folder);
      await fs.writeFile(path.join(folder,'book.json'),JSON.stringify({...edition,format:'text',...(edition.languageCode==='fr'?{textValidated:false}:{}),pages:[{number:1,paragraphs:[]},{number:2,paragraphs:['The complete source text remains intact.']}]}));
      await fs.writeFile(path.join(folder,edition.languageCode==='rw'?'1.webp':'cover.webp'),'cover-fixture');
    }
    const rw=(await library.catalog('rw'))[0];
    assert.equal(rw.availability,'readable'); assert.equal(rw.coverAvailable,true); assert.equal(rw.firstTextPage,2);
    const fr=(await library.catalog('fr'))[0];
    assert.equal(fr.availability,'preparing'); assert.equal(fr.coverAvailable,true,'A cover must not depend on completed OCR/text review.');
    assert.equal((await library.catalog('en'))[0].availability,'preparing','Missing files must never be advertised as readable.');
    assert.equal((await library.catalog('sw')).length,0);
    assert.equal((await library.prepared('legacy-rw')).book.pages[1].paragraphs[0],'The complete source text remains intact.');
    assert.ok((await library.coverPath('legacy-rw')).endsWith('1.webp'));
    await assert.rejects(library.prepared('../escape'));
  } finally { await fs.rm(root,{recursive:true,force:true}); }
});

test('wrong source hashes, missing pages and unvalidated new text are rejected',()=> {
  const { validatePreparedBook } = require('../lib/publication-library.ts');
  const edition={id:'edition',sourceSha256:'exact-source',pageCount:1,languageCode:'rw'};
  const book={...edition,format:'text',pages:[{number:1,paragraphs:['Original text.']}]};
  assert.equal(validatePreparedBook(edition,book),true);
  assert.equal(validatePreparedBook(edition,{...book,textValidated:false}),false);
  assert.equal(validatePreparedBook(edition,{...book,format:'scan',pages:[{number:1,paragraphs:[]}]}),false);
  assert.throws(()=>validatePreparedBook(edition,{...book,sourceSha256:'different'}));
  assert.throws(()=>validatePreparedBook(edition,{...book,pages:[]}));
});

test('original scans need complete image files and never become validated text', async () => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'sabbathlight-scans-'));
  const edition = {id:'scan',sourceSha256:'scan-hash',pageCount:2,languageCode:'rw',
    rights:{status:'authorized',appRedistribution:true,evidenceUrl:'https://publisher.example/permission'}};
  const folder=path.join(root,'scan'); await fs.mkdir(folder);
  const book={...edition,format:'scan',textValidated:false,imagesValidated:true,
    pages:[1,2].map(number=>({number,paragraphs:[],image:true}))};
  try {
    await fs.writeFile(path.join(folder,'book.json'),JSON.stringify(book));
    await fs.writeFile(path.join(folder,'1.webp'),'first-original-page');
    let library=new PublicationLibrary(root,[edition]);
    assert.equal((await library.metadata('scan')).availability,'preparing');
    await assert.rejects(library.imagePath('scan',2));
    await fs.writeFile(path.join(folder,'2.webp'),'second-original-page');
    library=new PublicationLibrary(root,[edition]);
    assert.equal((await library.metadata('scan')).availability,'readable');
    assert.equal((await library.prepared('scan')).textReady,false);
    assert.ok((await library.imagePath('scan',2)).endsWith('2.webp'));
    await assert.rejects(library.imagePath('scan',3));
    const unauthorized=new PublicationLibrary(root,[{...edition,rights:{status:'pending'}}]);
    await assert.rejects(unauthorized.imagePath('scan',1));
  } finally { await fs.rm(root,{recursive:true,force:true}); }
});
