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
  assert.equal(register.editions.length,36);
  assert.ok(register.editions.every(e=>canDistributePublication(e) && canDistributeCover(e)));
  assert.ok(register.editions.every(e=>e.rights.authorization?.type === 'owner-confirmation'));
  assert.equal(new Set(register.editions.map(e=>e.id)).size,36);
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
