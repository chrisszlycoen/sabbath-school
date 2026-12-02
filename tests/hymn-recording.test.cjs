/* eslint-disable @typescript-eslint/no-require-imports */
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const ts=require('typescript');
require.extensions['.ts']=(module, filename)=>module._compile(ts.transpileModule(fs.readFileSync(filename,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2022}}).outputText,filename);

test('supplied recordings stay scoped to their collection and preserve English instrumentals',async()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'sabbathlight-recordings-'));
  const old=process.env.HYMN_AUDIO_DIR;
  process.env.HYMN_AUDIO_DIR=root;
  try {
    fs.writeFileSync(path.join(root,'119.mp3'),'legacy');
    fs.writeFileSync(path.join(root,'kinyarwanda-2.mp3'),'supplied');
    const recording={collection:'sda-hymnal-rw',number:2,filename:'kinyarwanda-2.mp3',sha256:'a'.repeat(64),size:8};
    fs.writeFileSync(path.join(root,'manifest.json'),JSON.stringify({
      files:[{path:'warm-1/119.mp3',sha:'b'.repeat(40),size:6}],
      recordings:[recording,{...recording,number:3,filename:'../outside.mp3'},{...recording,number:4,size:50}],
    }));
    const {hymnAudio}=require('../lib/hymn-audio.ts');
    assert.deepEqual(await hymnAudio(2,'sda-hymnal-rw'),{filename:path.join(root,'kinyarwanda-2.mp3'),size:8,sha:'a'.repeat(64)});
    assert.equal(await hymnAudio(2),null);
    assert.equal((await hymnAudio(119)).filename,path.join(root,'119.mp3'));
    for(const [number,collection] of [[119,'sda-hymnal-rw'],[3,'sda-hymnal-rw'],[4,'sda-hymnal-rw'],[501,'sda-hymnal-rw'],[0,'sda-hymnal-en'],[2,'unknown']]) assert.equal(await hymnAudio(number,collection),null);
  } finally {
    fs.rmSync(root,{recursive:true,force:true});
    if(old===undefined) delete process.env.HYMN_AUDIO_DIR; else process.env.HYMN_AUDIO_DIR=old;
  }
});
