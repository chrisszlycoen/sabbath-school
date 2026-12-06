/* eslint-disable @typescript-eslint/no-require-imports */
const {test}=require('node:test');
const assert=require('node:assert/strict');
const ts=require('typescript');
require.extensions['.ts']=(module,filename)=>module._compile(ts.transpileModule(require('node:fs').readFileSync(filename,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2022}}).outputText,filename);
const {layoutPublication}=require('../lib/publication-page-layout.ts');

test('printed running titles and Roman page numbers do not become body headings',()=>{
 const original={title:'Prophets and Kings',format:'text',contents:[{title:'Introduction—The Vineyard of the Lord',page:11}],pages:[
  {number:12,paragraphs:['viii                       Prophets and Kings','Through the depths. Psalm 105:26, 27; 106:9.']},
  {number:13,paragraphs:['Introduction—The Vineyard of the Lord             ix','The source words remain intact.']},
 ]};
 const result=layoutPublication(original);
 assert.deepEqual(result.pages[0].paragraphs,['Through the depths. Psalm 105:26, 27; 106:9.']);
 assert.equal(result.pages[0].pageLabel,'viii');
 assert.equal(result.pages[1].paragraphs[0],'The source words remain intact.');
 assert.equal(original.pages[0].paragraphs.length,2,'Do not rewrite the stored source');
});
test('chapter-openers retain an actual heading and standalone footers are separated',()=>{
 const result=layoutPublication({title:'Education',contents:[{title:'Chapter 1—First Principles',page:11}],pages:[
  {number:11,paragraphs:['Chapter 1—First Principles      [9]','A genuine paragraph.','7']},
 ]});
 assert.deepEqual(result.pages[0].blocks,[{kind:'heading',text:'Chapter 1—First Principles'},{kind:'paragraph',text:'A genuine paragraph.'}]);
 assert.equal(result.pages[0].pageLabel,'7');
});
test('French margin headers are removed and genuine hyphenated words survive',()=>{
 const result=layoutPublication({title:'Jésus-Christ',contents:[{title:'Dieu avec nous',page:10}],pages:[
  {number:15,paragraphs:['Dieu avec nous                         11','Le commen- cement. A well- known example.']},
  {number:16,paragraphs:['12                  Jésus-Christ','Le commencement est conservé.']},
 ]});
 assert.equal(result.pages[0].paragraphs[0],'Le commencement. A well-known example.');
});
test('body numbers, references, footnotes and original scanned pages are preserved',()=>{
 const image={number:1,image:true,paragraphs:[]};
 const scan={title:'Original',format:'scan',pages:[image]};
 assert.equal(layoutPublication(scan),scan);
 const text='Psalm 105:26, 27; 106:9. [17] The inheritance. Footnote 21';
 assert.equal(layoutPublication({title:'Book',pages:[{number:1,paragraphs:[text]}]}).pages[0].paragraphs[0],text);
});
test('header-only pages retain pagination and bracketed chapter openers remain headings',()=>{
 const result=layoutPublication({title:'Prophets and Kings',pageCount:884,contents:[{title:'Chapter 1—Solomon',page:18}],pages:[
  {number:16,paragraphs:['xii   Prophets and Kings'],textStatus:'extracted'},
  {number:18,paragraphs:['[25]                        Chapter 1—Solomon','Published body.','14']},
 ]});
 assert.equal(result.pages[0].number,16);
 assert.equal(result.pages[0].layoutStatus,'no-reading-text');
 assert.deepEqual(result.pages[0].paragraphs,[]);
 assert.deepEqual(result.pages[1].blocks[0],{kind:'heading',text:'Chapter 1—Solomon'});
});
