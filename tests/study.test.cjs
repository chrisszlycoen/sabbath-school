/* eslint-disable @typescript-eslint/no-require-imports -- Compile the actual modules without adding a test framework. */
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const ts = require('typescript');
require.extensions['.ts'] = (module, filename) => {
  const { outputText } = ts.transpileModule(fs.readFileSync(filename, 'utf8'), { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 } });
  module._compile(outputText, filename);
};
const { generateStudyAid, studyAidHtml, studySourceParagraphs } = require('../lib/groq-study.ts');
const reviewResponse = (valid=true) => Response.json({choices:[{finish_reason:'stop',message:{content:JSON.stringify({faithful:valid,languageCorrect:valid,complete:valid})}}]});
const { canDistributePublication, canDistributeCover } = require('../lib/publication-rights.ts');

test('downloads, unknown editions and incomplete permission records fail closed', () => {
  for (const rights of [undefined, {status:'pending'}, {status:'authorized'}, {status:'public-domain',appRedistribution:true}, {status:'authorized',appRedistribution:true,evidenceUrl:'javascript:bad'}]) {
    assert.equal(canDistributePublication({rights}),false);
  }
  const approved={rights:{status:'authorized',appRedistribution:true,evidenceUrl:'https://publisher.example/permission'}};
  assert.equal(canDistributePublication(approved),true);
  assert.equal(canDistributeCover(approved),false);
  assert.equal(canDistributeCover({rights:{...approved.rights,coverRedistribution:true}}),true);
  const register=require('../content/publications/editions.json');
  assert.equal(register.editions.length,39);
  assert.equal(register.editions.filter(e=>canDistributePublication(e) && canDistributeCover(e)).length,36);
  assert.equal(register.editions.filter(e=>e.rights.authorization?.type === 'owner-confirmation').length,36);
  assert.equal(new Set(register.editions.map(e=>e.id)).size,39);
});

test('translation preserves all source paragraphs and numeric facts or fails', async()=> {
  const original=global.fetch, oldKey=process.env.GROQ_API_KEY;
  const input={operation:'translation',language:'fr',title:'Story completeness',contentHtml:'<h2>School in 1957</h2><p>A published story about 80 students, with a complete attribution and original facts.</p>'};
  assert.deepEqual(studySourceParagraphs('<p>In &#49;957, &#x38;0 students.</p>'),['In 1957, 80 students.']);
  const result=paragraphs=>Response.json({choices:[{finish_reason:'stop',message:{content:JSON.stringify({title:'Histoire',paragraphs})}}]});
  try {
    process.env.GROQ_API_KEY='unit-test-only';
    global.fetch=async(_url, options)=>JSON.parse(options.body).messages[0].content.startsWith('Independently compare') ? reviewResponse() : result(['Une histoire complète sur une école en 1957 et ses 80 élèves, avec tous les faits de la source.']);
    await assert.rejects(generateStudyAid(input),e=>e.code==='AI_UNAVAILABLE');
    global.fetch=async(_url, options)=>JSON.parse(options.body).messages[0].content.startsWith('Independently compare') ? reviewResponse() : result(['École en 1957','Une histoire publiée avec tous les faits et son attribution, mais sans le nombre des élèves.']);
    await assert.rejects(generateStudyAid(input),e=>e.code==='AI_UNAVAILABLE');
    global.fetch=async(_url, options)=>JSON.parse(options.body).messages[0].content.startsWith('Independently compare') ? reviewResponse() : result(['École en 1957','Une histoire publiée sur 80 élèves, avec une attribution complète et tous les faits originaux.']);
    assert.equal((await generateStudyAid(input)).paragraphs.length,2);
  } finally { global.fetch=original; if(oldKey===undefined)delete process.env.GROQ_API_KEY; else process.env.GROQ_API_KEY=oldKey; }
});

test('AI output cannot inject markup',()=> {
  assert.equal(studyAidHtml({paragraphs:['<img onerror="bad()"> & text']}),'<p>&lt;img onerror=&quot;bad()&quot;&gt; &amp; text</p>');
});

test('study generation requires private configuration, coalesces, caches and rejects incomplete responses', async()=> {
  const original=global.fetch, oldKey=process.env.GROQ_API_KEY;
  const input={operation:'summary',language:'en',title:'Source lesson',contentHtml:'<p>Complete published lesson with enough source text for this test.</p>'};
  let calls=0;
  try {
    delete process.env.GROQ_API_KEY;
    await assert.rejects(generateStudyAid(input),e=>e.code==='AI_NOT_CONFIGURED');
    process.env.GROQ_API_KEY='unit-test-only';
    global.fetch=async(url,options)=> {
      calls++;
      assert.equal(url,'https://api.groq.com/openai/v1/chat/completions');
      const body=JSON.parse(options.body);
      assert.equal(body.model,'openai/gpt-oss-120b');
      assert.equal(body.messages.length,2);
      if (body.messages[0].content.startsWith('Independently compare')) return reviewResponse();
      assert.equal(body.messages[1].content,JSON.stringify({title:input.title,publishedContentHtml:input.contentHtml}));
      return Response.json({choices:[{finish_reason:'stop',message:{content:JSON.stringify({title:'Summary',paragraphs:['A faithful study aid.']})}}]});
    };
    const [a,b]=await Promise.all([generateStudyAid(input),generateStudyAid(input)]);
    assert.deepEqual(a,b); assert.equal(calls,2);
    assert.deepEqual(await generateStudyAid(input),a); assert.equal(calls,2);
    assert.ok(!JSON.stringify(a).includes('unit-test-only'));
    global.fetch=async()=>Response.json({choices:[{finish_reason:'length',message:{content:'{"title":"Cut short","paragraphs":["Incomplete."]}'}}]});
    await assert.rejects(generateStudyAid({...input,title:'Different lesson'}),e=>e.code==='AI_UNAVAILABLE');
    global.fetch=async()=>Response.json({choices:[{finish_reason:'stop',message:{content:'invalid json'}}]});
    await assert.rejects(generateStudyAid({...input,title:'Malformed response'}),e=>e.code==='AI_UNAVAILABLE');
    global.fetch=async()=>Response.json({error:'provider details withheld'},{status:401});
    await assert.rejects(generateStudyAid({...input,title:'Invalid credentials'}),e=>e.code==='AI_UNAVAILABLE' && e.message==='AI_UNAVAILABLE');
  } finally { global.fetch=original; if(oldKey===undefined)delete process.env.GROQ_API_KEY; else process.env.GROQ_API_KEY=oldKey; }
});


test('plain study paragraphs remove markdown while preserving the text',()=> {
  assert.equal(studyAidHtml({paragraphs:['## **Faith** and *hope*','- A [source](https://example.org) with `plain` text.']}),'<p>Faith and hope</p>\n<p>A source with plain text.</p>');
});

test('source comparison rejects a fluent but unsupported summary',async()=> {
  const original=global.fetch, oldKey=process.env.GROQ_API_KEY;
  try {
    process.env.GROQ_API_KEY='unit-test-only';
    global.fetch=async(_url,options)=>JSON.parse(options.body).messages[0].content.startsWith('Independently compare')
      ? reviewResponse(false)
      : Response.json({choices:[{finish_reason:'stop',message:{content:JSON.stringify({title:'Unfaithful summary',paragraphs:['An unsupported factual claim.']})}}]});
    await assert.rejects(generateStudyAid({operation:'summary',language:'en',title:'Review rejection',contentHtml:'<p>A published lesson about faith, prayer and trusting the original Bible teaching.</p>'}),e=>e.code==='AI_UNAVAILABLE');
  } finally { global.fetch=original; if(oldKey===undefined)delete process.env.GROQ_API_KEY; else process.env.GROQ_API_KEY=oldKey; }
});

test('a rejected summary gets one complete revision and a fresh source review',async()=> {
  const original=global.fetch, oldKey=process.env.GROQ_API_KEY;
  let generations=0,reviews=0;
  try {
    process.env.GROQ_API_KEY='unit-test-only';
    global.fetch=async(_url,options)=> {
      const body=JSON.parse(options.body);
      assert.equal(body.response_format.type,'json_schema');
      assert.equal(body.response_format.json_schema.strict,true);
      if(body.messages[0].content.startsWith('Independently compare')) {
        reviews++;
        return Response.json({choices:[{finish_reason:'stop',message:{content:JSON.stringify({faithful:reviews>1,languageCorrect:true,complete:reviews>1,issues:reviews===1?['Restore the source qualification.']:[]})}}]});
      }
      generations++;
      if(generations===2) {
        assert.ok(body.messages[2].content.includes('Restore the source qualification.'));
        assert.ok(body.messages[2].content.includes('previousProposal'));
      }
      return Response.json({choices:[{finish_reason:'stop',message:{content:JSON.stringify({title:'Checked summary',paragraphs:[generations===1?'Incomplete qualification.':'The source qualification is retained.']})}}]});
    };
    const output=await generateStudyAid({operation:'summary',language:'en',title:'Checked revision fixture',contentHtml:'<p>A complete published source with a qualification that the first proposal needs to preserve.</p>'});
    assert.equal(generations,2);assert.equal(reviews,2);
    assert.equal(output.paragraphs[0],'The source qualification is retained.');
  } finally {global.fetch=original;if(oldKey===undefined)delete process.env.GROQ_API_KEY;else process.env.GROQ_API_KEY=oldKey;}
});

test('a provider rate limit retains private correction feedback for the next retry',async()=> {
  const original=global.fetch,oldKey=process.env.GROQ_API_KEY;
  const input={operation:'summary',language:'en',title:'Rate-limited checked revision',contentHtml:'<p>A published source with a qualification and enough text for a checked study aid.</p>'};
  let calls=0;
  try {
    process.env.GROQ_API_KEY='unit-test-only';
    global.fetch=async(_url,options)=>{
      calls++;
      const body=JSON.parse(options.body);
      if(calls===2)return Response.json({choices:[{finish_reason:'stop',message:{content:JSON.stringify({faithful:false,languageCorrect:true,complete:false,issues:['Preserve the qualification.']})}}]});
      if(calls===3)return Response.json({error:'not exposed'},{status:429,headers:{'retry-after':'30'}});
      if(body.messages[0].content.startsWith('Independently compare'))return reviewResponse();
      if(calls===4)assert.ok(body.messages[2].content.includes('Preserve the qualification.'));
      return Response.json({choices:[{finish_reason:'stop',message:{content:JSON.stringify({title:'Study aid',paragraphs:['A source-grounded paragraph.']})}}]});
    };
    await assert.rejects(generateStudyAid(input),e=>e.code==='AI_BUSY'&&e.status===429);
    const output=await generateStudyAid(input);
    assert.equal(calls,5);assert.equal(output.paragraphs[0],'A source-grounded paragraph.');
  } finally {global.fetch=original;if(oldKey===undefined)delete process.env.GROQ_API_KEY;else process.env.GROQ_API_KEY=oldKey;}
});

test('approved source-keyed output survives a process/module restart without exposing the key',async()=> {
  const temp=require('node:fs/promises'),path=require('node:path');
  const folder=await temp.mkdtemp(path.join(require('node:os').tmpdir(),'sabbathlight-study-cache-'));
  const original=global.fetch,oldKey=process.env.GROQ_API_KEY,oldDir=process.env.STUDY_CACHE_DIR;
  const input={operation:'summary',language:'en',title:'Persistent approved result',contentHtml:'<p>A complete published lesson about faithful study and preserving its source teaching.</p>'};
  try {
    process.env.GROQ_API_KEY='unit-test-only';process.env.STUDY_CACHE_DIR=folder;
    global.fetch=async(_url,options)=>JSON.parse(options.body).messages[0].content.startsWith('Independently compare')?reviewResponse():Response.json({choices:[{finish_reason:'stop',message:{content:JSON.stringify({title:'Saved study aid',paragraphs:['A source-grounded approved paragraph.']})}}]});
    const output=await generateStudyAid(input);
    const files=await temp.readdir(folder);assert.equal(files.length,1);
    const file=path.join(folder,files[0]);const stored=await temp.readFile(file,'utf8');
    assert.ok(!stored.includes('unit-test-only'));assert.equal((await temp.stat(file)).mode&0o777,0o600);
    global.fetch=async()=>{throw new Error('The approved result must not be regenerated.');};
    delete require.cache[require.resolve('../lib/groq-study.ts')];
    const restarted=require('../lib/groq-study.ts').generateStudyAid;
    assert.deepEqual(await restarted(input),output);
    await assert.rejects(restarted({...input,contentHtml:input.contentHtml+'<p>A different source.</p>'}),e=>e.code==='AI_UNAVAILABLE');
    const expired=JSON.parse(stored);expired.expires=0;await temp.writeFile(file,JSON.stringify(expired));
    delete require.cache[require.resolve('../lib/groq-study.ts')];
    await assert.rejects(require('../lib/groq-study.ts').generateStudyAid(input),e=>e.code==='AI_UNAVAILABLE');
  } finally {
    global.fetch=original;
    if(oldKey===undefined)delete process.env.GROQ_API_KEY;else process.env.GROQ_API_KEY=oldKey;
    if(oldDir===undefined)delete process.env.STUDY_CACHE_DIR;else process.env.STUDY_CACHE_DIR=oldDir;
    await temp.rm(folder,{recursive:true,force:true});
  }
});
