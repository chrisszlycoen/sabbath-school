import assert from 'node:assert/strict';

const nativeFetch = globalThis.fetch;
globalThis.fetch = (url, options = {}) => nativeFetch(url, {...options, headers: {'User-Agent': 'SabbathLight/1.6.2 (release verification)', ...options.headers}});

const base = (process.env.RCA_API_BASE ?? 'https://api.diamondhardware.co/rcasda').replace(/\/$/, '');
async function read(path, query = {}) {
  const response = await fetch(`${base}${path}?${new URLSearchParams(query)}`, { signal: AbortSignal.timeout(45000) });
  assert.equal(response.status, 200, `${path}: ${response.status}`);
  return response.json();
}

assert.equal((await read('/api/health')).service, 'rca-sda');
const catalogue = await read('/api/mobile/v1', { resource: 'catalog', language: 'rw' });
assert.ok(catalogue.translations.some(edition => edition.id === 'kjv' && edition.verseCount === 31102));
assert.ok(catalogue.translations.some(edition => edition.id === 'kin' && edition.bookCount === 66 && edition.chapterCount === 1189 && edition.verseCount === 31141 && edition.isComplete));
const kinyarwandaBooks = await read('/api/mobile/v1', { resource: 'books', translation: 'kin' });
assert.equal(kinyarwandaBooks.books.length, 66);
for (const [book, chapter, verse] of [['Gen', '1', 1], ['Ps', '119', 176], ['John', '3', 16], ['Rev', '22', 21]]) {
  const passage = await read('/api/mobile/v1', { resource: 'chapter', translation: 'kin', book, chapter });
  assert.ok(passage.verses.some(item => item.number === verse && item.text.length > 10), `Bibiliya Yera ${book} ${chapter}:${verse}`);
}
assert.ok(!catalogue.collections.some(collection => collection.id === 'hymnary-pd-en'));
assert.ok(catalogue.collections.some(collection => collection.id === 'sda-hymnal-rw' && collection.hymnCount === 500));
for (const [id, count] of [['bysb', 66], ['supplied-en', 66], ['supplied-fr', 66], ['supplied-sw', 66]]) {
  assert.ok(catalogue.translations.some(edition => edition.id === id && edition.bookCount === count));
  const books = await read('/api/mobile/v1', { resource: 'books', translation: id });
  assert.equal(books.books.length, count);
  assert.ok(books.books.some(book => book.id === 'John' && book.testament === 'NT'));
  const chapter = await read('/api/mobile/v1', { resource: 'chapter', translation: id, book: 'John', chapter: '3' });
  assert.ok(chapter.verses.some(verse => verse.number === 16 && verse.text.length > 20));
  if (id === 'bysb') assert.equal(chapter.verses.length, 36);
}
assert.ok(!catalogue.translations.some(e => ['helloao-kin_ruf', 'supplied-rw-nt'].includes(e.id)));
assert.ok(!catalogue.translations.some(edition => edition.id.startsWith('helloao-')));
for (const language of ['rw', 'fr', 'sw']) {
  const daily = await read('/api/mobile/v1', { resource: 'verse', language });
  assert.ok(daily.verse?.text.length > 10);
  assert.equal(daily.verse.translationId, { rw: 'bysb', fr: 'supplied-fr', sw: 'supplied-sw' }[language]);
}
assert.ok(catalogue.translations.some(e => e.id === 'bysb' && e.verseCount === 31167 && e.isComplete));
assert.ok(catalogue.collections.some(c => c.id === 'sda-hymnal-en' && c.hymnCount === 920));
for (const number of [1, 341, 695, 920]) {
  const { hymn } = await read('/api/mobile/v1', { resource: 'hymn', collection: 'sda-hymnal-en', number: String(number) });
  assert.ok(hymn.stanzas.length > 0);
  if (number === 920) { assert.equal(hymn.audioUrl, null); continue; }
  assert.equal(hymn.audioUrl, `/api/hymn-audio/v1?number=${number}`);
  const head = await fetch(`${base}${hymn.audioUrl}`, { method: 'HEAD' });
  assert.equal(head.status, 200);
  assert.equal(head.headers.get('content-type'), 'audio/mpeg');
  assert.equal(head.headers.get('accept-ranges'), 'bytes');
  assert.ok(head.headers.get('etag'));
  const audio = await fetch(`${base}${hymn.audioUrl}`, { headers: { Range: 'bytes=0-1023' } });
  assert.equal(audio.status, 206);
  assert.ok(audio.headers.get('content-range').startsWith('bytes 0-1023/'));
  assert.ok(Number(audio.headers.get('content-range').split('/')[1]) > 1024);
  assert.equal((await audio.arrayBuffer()).byteLength, 1024);
}
assert.equal((await fetch(`${base}/api/hymn-audio/v1?number=1`, { headers: { Range: 'bytes=999999999-' } })).status, 416);
assert.equal((await fetch(`${base}/api/hymn-audio/v1?number=696`)).status, 400);
const chapter = await read('/api/mobile/v1', { resource: 'chapter', translation: 'kjv', book: 'John', chapter: '3' });
assert.equal(chapter.verses.length, 36);
assert.ok(chapter.verses.find(verse => verse.number === 16).text.includes('For God so loved the world'));
const hymns = await read('/api/mobile/v1', { resource: 'hymns', collection: 'sda-hymnal-rw', q: '1' });
assert.ok(hymns.hymns.length > 0);
const hymn = await read('/api/mobile/v1', { resource: 'hymn', collection: 'sda-hymnal-rw', number: String(hymns.hymns[0].number) });
assert.ok(hymn.hymn.stanzas.length > 0);
const lastHymn = await read('/api/mobile/v1', { resource: 'hymn', collection: 'sda-hymnal-rw', number: '500' });
assert.ok(lastHymn.hymn.stanzas.length > 0);
const library = await read('/api/library/v1', { resource: 'catalog' });
assert.equal(library.books.length, 39);
const authorizedBooks = library.books.filter(publication => publication.rights.status === 'authorized');
assert.equal(authorizedBooks.length, 36);
assert.equal(authorizedBooks.reduce((total, publication) => total + publication.pageCount, 0), 15382);
assert.ok(library.books.filter(publication => publication.rights.status !== 'authorized').every(publication => publication.availability === 'preparing'));
for (const publication of authorizedBooks) {
  assert.equal(publication.availability, 'readable');
  const book = await read('/api/library/v1', { resource: 'book', id: publication.id });
  assert.equal(book.book.pageCount, publication.pageCount);
  for (const pageNumber of new Set([String(book.book.firstTextPage), String(Math.max(1, Math.floor(publication.pageCount / 2))), String(publication.pageCount)])) {
    const page = await read('/api/library/v1', { resource: 'page', id: publication.id, page: pageNumber });
    assert.equal(page.page.image, publication.format === 'scan');
    assert.ok(Array.isArray(page.page.paragraphs));
    if (publication.format === 'scan') assert.deepEqual(page.page.paragraphs, []);
    else if (pageNumber === String(book.book.firstTextPage)) assert.ok(page.page.paragraphs.join(' ').length > 0);
  }
  const response = await fetch(`${base}/api/library/v1?${new URLSearchParams({ resource: 'cover', id: publication.id })}`, { signal: AbortSignal.timeout(45000) });
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('content-type'), 'image/webp');
  const bytes = new Uint8Array(await response.arrayBuffer());
  assert.equal(new TextDecoder().decode(bytes.slice(0, 4)), 'RIFF');
  assert.equal(new TextDecoder().decode(bytes.slice(8, 12)), 'WEBP');
}
const plan = await read('/api/mobile/v1', { resource: 'plan', plan: 'psalms-in-30-days' });
assert.equal(plan.plan.items.length, 30);
assert.equal(plan.plan.items[0].passages.length, 5);
assert.ok(plan.plan.items[0].passages.every(passage => passage.bookId === 'Ps'));
const sunset = await read('/api/sunset', { town: 'kigali' });
assert.ok(Date.parse(sunset.begins) < Date.parse(sunset.ends));
console.log('Full Kinyarwanda XML Bible, three supplied JSON editions, daily verses, 500 Kinyarwanda hymns, 920 English hymnal entries, audio streaming, all 36 authorized publications / 15,382 pages, reading plans and Rwanda sunset: passed.');
await Promise.all(['rw', 'en', 'fr', 'sw'].map(async language => {
  const week = await read('/api/sabbath-school/current', { language });
  assert.ok(week.days.length === 7);
  const query = new URLSearchParams({ language, quarter: week.quarter.id, lesson: week.lesson.id, day: week.selectedDayId ?? week.todayDayId });
  const response = await fetch(`${base}/api/sabbath-school/day?${query}`, { signal: AbortSignal.timeout(45000) });
  const day = await response.json();
  if (response.status === 404 && day.error === 'CONTENT_UNPUBLISHED') {
    console.log(`${language}: current lesson metadata passed; publisher has not released today's reading. Unavailable state passed.`);
    return;
  }
  assert.equal(response.status, 200);
  assert.ok(day.contentHtml.length > 100);
  console.log(`${language}: published lesson ${week.quarter.id}/${week.lesson.id}, current=${week.isCurrent}, daily reading passed.`);
}));
const invalid = await fetch(`${base}/api/mobile/v1?resource=chapter&chapter=-1`);
assert.equal(invalid.status, 400);
const missing = await fetch(`${base}/api/mobile/v1?resource=hymn&collection=does-not-exist&number=1`);
assert.equal(missing.status, 404);
const privateRoute = await fetch(`${base}/api/admin`);
assert.equal(privateRoute.status, 404);
console.log('Invalid requests, missing content and private-route isolation: passed.');
