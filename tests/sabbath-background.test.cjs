/* eslint-disable @typescript-eslint/no-require-imports */
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const ts = require('typescript');
require.extensions['.ts'] = (module, filename) => {
  const { outputText } = ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 },
  });
  module._compile(outputText, filename);
};
const { sabbathBackgrounds, sabbathBackgroundImage } = require('../lib/sabbath-background.ts');
test('Pixabay remains server-side, caches downloads and falls back before configuration', async () => {
  const oldKey = process.env.PIXABAY_API_KEY, oldFetch = global.fetch;
  try {
    delete process.env.PIXABAY_API_KEY;
    global.fetch = () => { throw new Error('Must not contact Pixabay without a key'); };
    assert.deepEqual(await sabbathBackgrounds(), []);
    process.env.PIXABAY_API_KEY = 'private-test-key';
    const calls = [];
    const valid = { id: 12, user: 'Photographer', webformatURL: 'https://cdn.pixabay.com/photo/example_640.jpg', pageURL: 'https://pixabay.com/photos/example-12/' };
    global.fetch = async (url, options) => {
      calls.push({ url: String(url), options });
      if (String(url).startsWith('https://pixabay.com/api/')) return Response.json({ hits: [valid, {...valid, id:13, webformatURL:'https://attacker.test/photo.jpg'}, {...valid,id:14,pageURL:'javascript:alert(1)'}, null] });
      return new Response(new Uint8Array([1,2,3]), { headers: { 'content-type':'image/jpeg' } });
    };
    const photos = await sabbathBackgrounds();
    assert.deepEqual(photos, [{id:12,url:'/api/sabbath-background/12',pageURL:valid.pageURL,credit:'Photographer'}]);
    assert.ok(!JSON.stringify(photos).includes('private-test-key'));
    assert.ok(!JSON.stringify(photos).includes('cdn.pixabay.com'));
    const image = await sabbathBackgroundImage(12);
    assert.deepEqual([...new Uint8Array(image.bytes)], [1,2,3]);
    assert.equal(await sabbathBackgroundImage(99), null);
    for (const call of calls) { assert.equal(call.options.next.revalidate,86400); assert.equal(call.options.cache,'force-cache'); assert.equal(call.options.redirect,'error'); }
    global.fetch = async url => String(url).includes('/api/') ? Response.json({hits:[valid]}) : new Response('<html>bad</html>',{headers:{'content-type':'text/html'}});
    await assert.rejects(sabbathBackgroundImage(12), /unavailable/);
    global.fetch = async url => String(url).includes('/api/') ? Response.json({hits:[valid]}) : new Response('big',{headers:{'content-type':'image/jpeg','content-length':'2000000'}});
    await assert.rejects(sabbathBackgroundImage(12), /unavailable/);
  } finally {
    global.fetch = oldFetch;
    if(oldKey === undefined) delete process.env.PIXABAY_API_KEY; else process.env.PIXABAY_API_KEY = oldKey;
  }
});
