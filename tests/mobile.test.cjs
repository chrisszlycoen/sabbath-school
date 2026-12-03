/* eslint-disable @typescript-eslint/no-require-imports -- CommonJS loader compiles the source under test. */
const { test } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const ts = require("typescript");

// Use the project's TypeScript compiler so these contract tests need no extra runner.
require.extensions[".ts"] = (module, filename) => {
  const { outputText } = ts.transpileModule(fs.readFileSync(filename, "utf8"), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 },
  });
  module._compile(outputText, filename);
};
const { messages, LOCALES, translate, isLocale } = require("../lib/i18n/messages.ts");
const { getWeek, getDayContent, sanitizeLessonHtml } = require("../lib/adventech.ts");
const { sabbathDates, getSabbathSunset } = require("../lib/sunset.ts");
const { helloaoTranslations, helloaoBooks, helloaoChapter, helloaoDailyVerse } = require("../lib/helloao.ts");
const { parseSuppliedBible, hostedFirst } = require('../lib/supplied-bibles.ts');
const { audioRange } = require('../lib/hymn-audio.ts');

test('audio ranges support seeking and reject invalid requests', () => {
  assert.deepEqual(audioRange(null, 100), { start: 0, end: 99, partial: false });
  assert.deepEqual(audioRange('bytes=20-29', 100), { start: 20, end: 29, partial: true });
  assert.deepEqual(audioRange('bytes=90-', 100), { start: 90, end: 99, partial: true });
  assert.deepEqual(audioRange('bytes=-10', 100), { start: 90, end: 99, partial: true });
  for (const range of ['bytes=-0', 'bytes=100-', 'bytes=20-10', 'bytes=0-2,5-7', 'bytes=-', 'other']) assert.equal(audioRange(range, 100), null);
});

test('hosted editions take priority without removing fallback for missing or partial languages', () => {
  const local = [
    { id: 'kjv', languageCode: 'en', isComplete: true, verseCount: 31102, verificationStatus: 'PENDING' },
    { id: 'missing-fr', languageCode: 'fr', isComplete: true, verseCount: 0, verificationStatus: 'UNAVAILABLE' },
    { id: 'partial-sw', languageCode: 'sw', isComplete: false, verseCount: 100, verificationStatus: 'PENDING' },
  ];
  const result = hostedFirst(local, helloaoTranslations());
  assert.equal(result[0].id, 'kjv');
  assert.ok(!result.some(e => e.id === 'helloao-BSB'));
  assert.ok(result.some(e => e.id === 'helloao-fra_lsg'));
  assert.ok(result.some(e => e.id === 'helloao-swh_ulb'));
});

test('supplied JSON keeps original text and maps a 27-book NT to the correct books', () => {
  const nt = [['mt',28],['mc',16],['lc',24],['jo',21],['atos',28],['rm',16],['1co',16],['2co',13],['gl',6],['ef',6],['fp',4],['cl',4],['1ts',5],['2ts',3],['1tm',6],['2tm',4],['tt',3],['fm',1],['hb',13],['tg',5],['1pe',5],['2pe',3],['1jo',5],['2jo',1],['3jo',1],['jd',1],['ap',22]];
  const original = "Published wording — unchanged.\nSecond printed line.";
  const raw = nt.map(([abbrev, count]) => ({ abbrev, name: `Published ${abbrev}`, chapters: Array.from({length: count}, () => [original]) }));
  const options = { books: 27, verses: 260, languageCode: 'rw' };
  const result = parseSuppliedBible('\uFEFF' + JSON.stringify(raw), options);
  assert.equal(result.books[0].id, 'Matt');
  assert.equal(result.books[3].id, 'John');
  assert.equal(result.books.at(-1).id, 'Rev');
  assert.equal(result.books[3].chapters[2].verses[0].text, original);
  assert.equal(result.chapterCount, 260);
  const corrupt = structuredClone(raw);
  corrupt[3].chapters[2][0] = '   ';
  assert.throws(() => parseSuppliedBible(JSON.stringify(corrupt), options), /Empty or corrupt/);
  assert.throws(() => parseSuppliedBible(JSON.stringify(raw.slice(1)), options), /book count/);
  const reordered = structuredClone(raw);
  [reordered[12], reordered[13]] = [reordered[13], reordered[12]];
  assert.throws(() => parseSuppliedBible(JSON.stringify(reordered), options), /identity\/order/);
  assert.throws(() => parseSuppliedBible(JSON.stringify(raw), {...options, verses: 261}), /Expected 261 verses/);
});

test("Rufumbira is removed from published Bible choices", () => {
  const editions = helloaoTranslations();
  assert.deepEqual(editions.map(e => e.languageCode), ["en", "fr", "sw"]);
  assert.ok(!editions.some(e => /rufumbira/i.test(e.name)));
});

test("provider chapters preserve published words and classify NT books independently of edition order", async () => {
  const original = global.fetch;
  const book = { id: 'MAT', name: 'Published name', order: 1, numberOfChapters: 28 };
  global.fetch = async url => Response.json(String(url).endsWith('books.json') ? { books: [book] } : {
    book, chapter: { number: 3, content: [
      { type: 'heading', content: ['Heading'] },
      { type: 'verse', number: 16, content: ['Original', {text: 'published'}, 'wording.'] },
    ] },
  });
  try {
    assert.equal((await helloaoBooks('helloao-BSB'))[0].testament, 'NT');
    const result = await helloaoChapter('helloao-BSB', 'MAT', 3);
    assert.deepEqual(result.verses, [{ number: 16, text: 'Original published wording.' }]);
    await assert.rejects(helloaoChapter('helloao-BSB', 'JHN', 3), /Unexpected published chapter/);
    assert.equal(await helloaoChapter('helloao-BSB', '../', 1), null);
  } finally { global.fetch = original; }
});

test("Kinyarwanda daily verse never requests the removed Rufumbira service", async () => {
  const original = global.fetch;
  global.fetch = async () => { throw new Error("Unexpected external request"); };
  try { assert.equal(await helloaoDailyVerse("rw"), null); } finally { global.fetch = original; }
});

test("all four interface languages have complete, nonempty entries and matching placeholders", () => {
  assert.deepEqual(LOCALES, ["rw", "en", "fr", "sw"]);
  const tokens = (value) => [...value.matchAll(/\{(\w+)\}/g)].map((match) => match[1]).sort();
  for (const [key, row] of Object.entries(messages)) {
    assert.equal(row.length, 3, key);
    for (const text of row) {
      assert.ok(text.trim(), key);
      assert.deepEqual(tokens(text), tokens(key), key);
    }
  }
  assert.equal(isLocale("kin"), false);
  assert.equal(isLocale("../../en"), false);
  assert.equal(translate("rw", "Chapter {number}", { number: 3 }), "Igice cya 3");
  assert.equal(translate("fr", "Published source text outside UI catalogue"), "Published source text outside UI catalogue");
});

test("Sabbath calendar uses Rwanda dates at the UTC day boundary and handles Saturdays", () => {
  assert.deepEqual(sabbathDates(new Date("2026-11-26T23:30:00Z")), { friday: "2026-11-27", saturday: "2026-11-28" });
  assert.deepEqual(sabbathDates(new Date("2026-11-28T10:00:00Z")), { friday: "2026-11-27", saturday: "2026-11-28" });
  assert.deepEqual(sabbathDates(new Date("2026-11-29T10:00:00Z")), { friday: "2026-12-04", saturday: "2026-12-05" });
});

test("official lesson requests use the correct language code and preserve publisher text", async () => {
  const original = global.fetch;
  try {
    for (const [language, apiCode] of [["rw", "kin"], ["en", "en"], ["fr", "fr"], ["sw", "sw"]]) {
      const requests = [];
      global.fetch = async (url) => {
        requests.push(String(url));
        assert.ok(String(url).includes(`/api/v2/${apiCode}/`));
        const quarter = { id: "2026-04", title: "Publisher quarter", human_date: "2026", start_date: "26/09/2026", end_date: "25/12/2026" };
        const lesson = { id: "10", title: "Publisher lesson", start_date: "28/11/2026", end_date: "04/12/2026" };
        const result = String(url).includes("/read/") ? { id: "01", content: "<p>Publisher wording: unchanged.</p>" }
          : String(url).includes("/lessons/") ? { lesson, days: [{ id: "01", date: "28/11/2026", title: "Publisher day" }] }
          : { quarterly: quarter, lessons: [lesson] };
        return Response.json(result);
      };
      const selection = { quarterId: "2026-04", lessonId: "10", language };
      const week = await getWeek(selection);
      const day = await getDayContent("01", selection);
      assert.equal(week.lesson.title, "Publisher lesson");
      assert.equal(day.contentHtml, "<p>Publisher wording: unchanged.</p>");
      assert.equal(week.days[0].label, translate(language, "Sabbath"));
      assert.ok(requests.every((url) => url.includes(`/${apiCode}/`)));
    }
  } finally { global.fetch = original; }
});

test("an unavailable published translation raises an error without English fallback", async () => {
  const original = global.fetch;
  const requested = [];
  global.fetch = async (url) => { requested.push(String(url)); return new Response("Unavailable", { status: 404 }); };
  try {
    await assert.rejects(getWeek({ quarterId: "2026-04", lessonId: "10", language: "rw" }));
    assert.equal(requested.length, 1);
    assert.ok(requested[0].includes("/kin/"));
  } finally { global.fetch = original; }
});

test("remote lesson markup cannot add scripts, event handlers or javascript links", () => {
  const html = sanitizeLessonHtml('<script>alert(1)</script><p onclick="alert(1)">Text <strong>kept</strong><a href="javascript:alert(1)">link</a></p>');
  assert.equal(html, "<p>Text <strong>kept</strong><a>link</a></p>");
});

test("the publisher's Kinyarwanda preparation notice is not presented as a published reading", async () => {
  const original = global.fetch;
  global.fetch = async (url) => {
    const quarter = { id: "2026-04", title: "Quarter", start_date: "26/09/2026", end_date: "25/12/2026" };
    const lesson = { id: "10", title: "Lesson", start_date: "28/11/2026", end_date: "04/12/2026" };
    const value = String(url).includes('/read/') ? { content: '<h3>Turacyari gukora aya migisho</h3><p>Muze kugaruka nyuma, Murakoze kwihangana.</p>' }
      : String(url).includes('/lessons/') ? { lesson, days: [{ id: "01", date: "28/11/2026", title: "Day" }] }
      : { quarterly: quarter, lessons: [lesson] };
    return Response.json(value);
  };
  try {
    await assert.rejects(getDayContent('01', { quarterId: '2026-04', lessonId: '10', language: 'rw' }), /publisher has not released/);
  } finally { global.fetch = original; }
});

test("sunset requests include Rwanda timezone and advance after Saturday sunset", async () => {
  const original = global.fetch;
  const requested = [];
  global.fetch = async (url) => {
    const parsed = new URL(url); requested.push(parsed);
    const date = parsed.searchParams.get("date");
    assert.equal(parsed.searchParams.get("tz"), "Africa/Kigali");
    return Response.json({ sunset: `${date}T17:55:00+02:00` });
  };
  try {
    const result = await getSabbathSunset("kigali", new Date("2026-11-28T17:00:00Z"));
    assert.equal(result.friday, "2026-12-04");
    assert.equal(result.saturday, "2026-12-05");
    assert.equal(requested.length, 4);
  } finally { global.fetch = original; }
});

test("offline worker only precaches the public offline screen and icons", () => {
  const source = fs.readFileSync("public/sw.js", "utf8");
  const assets = source.match(/const ASSETS = (\[[^;]+\]);/)[1];
  const paths = JSON.parse(assets);
  assert.ok(paths.every((path) => path === "/offline.html" || path.startsWith("/icons/")));
  assert.ok(!source.includes("cache.put(request"));
});


test("Kinyarwanda dates remain translated even on browsers without rw locale data", () => {
  const { formatCalendarDate } = require("../lib/i18n/dates.ts");
  assert.equal(formatCalendarDate("2026-12-04T17:56:00+02:00", "rw"), "4 Ukuboza");
  assert.equal(formatCalendarDate("2026-11-30T23:00:00Z", "rw", true), "1 Ukuboza 2026");
});

const { publicResponseCache } = require('../lib/public-response-cache.ts');

test('public response cache coalesces concurrent reads and serves independent warm bodies', async () => {
  const cached = publicResponseCache();
  let calls = 0;
  const request = new Request('https://example.org/api/mobile/v1?resource=verse&language=en');
  const load = async () => { calls++; return Response.json({ verse: 'Published' }, { headers: { 'Cache-Control': 'public, max-age=60' } }); };
  const responses = await Promise.all([cached(request, load), cached(request, load)]);
  assert.equal(calls, 1);
  for (const response of responses) assert.deepEqual(await response.json(), { verse: 'Published' });
  const start = performance.now();
  assert.deepEqual(await (await cached(request, load)).json(), { verse: 'Published' });
  assert.ok(performance.now() - start < 300);
  assert.equal(calls, 1);
});

test('public response cache expires at Rwanda midnight, retries errors, and isolates queries', async () => {
  let now = Date.parse('2026-12-04T21:59:59Z');
  const cached = publicResponseCache(2, () => now);
  let calls = 0;
  const load = async () => { calls++; return Response.json({}, { headers: { 'Cache-Control': 'public' } }); };
  const en = new Request('https://example.org/api/mobile/v1?resource=verse&language=en');
  await cached(en, load); await cached(en, load);
  assert.equal(calls, 1);
  now += 1000;
  await cached(en, load);
  await cached(new Request('https://example.org/api/mobile/v1?resource=verse&language=rw'), load);
  assert.equal(calls, 3);
  const failure = new Request('https://example.org/api/mobile/v1?resource=books');
  const fail = async () => { calls++; return Response.json({}, { status: 503 }); };
  await cached(failure, fail); await cached(failure, fail);
  assert.equal(calls, 5);
});

test('sunset response cache expires precisely at Saturday sunset', async () => {
  let now = Date.parse('2026-12-05T15:56:59Z');
  const cached = publicResponseCache(2, () => now);
  let calls = 0;
  const load = async () => { calls++; return Response.json({ ends: '2026-12-05T15:57:00Z' }, { headers: { 'Cache-Control': 'public' } }); };
  const request = new Request('https://example.org/api/sunset?town=kigali');
  await cached(request, load); await cached(request, load);
  assert.equal(calls, 1);
  now += 1000;
  await cached(request, load);
  assert.equal(calls, 2);
});

test('public response cache bounds storage and never retains private or failed reads', async () => {
  const cached = publicResponseCache(1);
  let calls = 0;
  const read = (name) => cached(new Request(`https://example.org/api/mobile/v1?resource=${name}`), async () => {
    calls++;
    return Response.json({}, { headers: { 'Cache-Control': name === 'private' ? 'private, no-store' : 'public' } });
  });
  await read('catalog'); await read('verse'); await read('catalog');
  assert.equal(calls, 3);
  await read('private'); await read('private');
  assert.equal(calls, 5);
  const request = new Request('https://example.org/api/sunset');
  await assert.rejects(cached(request, async () => { throw new Error('offline'); }), /offline/);
  assert.equal((await cached(request, async () => Response.json({ ends: '2030-01-01T00:00:00Z' }))).status, 200);
});

test('HTTP caches cannot outlive midnight or Saturday sunset', async () => {
  let now = Date.parse('2026-12-05T15:56:50Z');
  const cached = publicResponseCache(2, () => now);
  const request = new Request('https://example.org/api/sunset?town=kigali');
  const load = async () => Response.json({ ends: '2026-12-05T15:57:00Z' }, { headers: { 'Cache-Control': 'public, s-maxage=300' } });
  assert.equal((await cached(request, load)).headers.get('cache-control'), 'public, max-age=10, s-maxage=10');
  now += 5000;
  assert.equal((await cached(request, load)).headers.get('cache-control'), 'public, max-age=5, s-maxage=5');
});

test('API timing distinguishes cache hits and requests crossing midnight are not retained', async () => {
  let now = Date.parse('2026-12-04T21:59:59Z');
  const cached = publicResponseCache(2, () => now);
  const request = new Request('https://example.org/api/mobile/v1?resource=verse');
  let calls = 0;
  const load = async () => {
    calls++;
    if (calls === 1) now += 2000;
    return Response.json({}, { headers: { 'Cache-Control': 'public' } });
  };
  const first = await cached(request, load);
  assert.match(first.headers.get('server-timing'), /desc="MISS"/);
  assert.equal(first.headers.get('cache-control'), 'public, max-age=0, s-maxage=0');
  await cached(request, load);
  const warm = await cached(request, load);
  assert.match(warm.headers.get('server-timing'), /desc="HIT"/);
  assert.equal(calls, 2);
});
