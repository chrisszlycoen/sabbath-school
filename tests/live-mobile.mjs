import assert from 'node:assert/strict';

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
for (const [id, count] of [['helloao-BSB', 66], ['helloao-fra_lsg', 66], ['helloao-swh_ulb', 66], ['helloao-kin_ruf', 27]]) {
  assert.ok(catalogue.translations.some(edition => edition.id === id && edition.bookCount === count));
  const books = await read('/api/mobile/v1', { resource: 'books', translation: id });
  assert.equal(books.books.length, count);
  assert.ok(books.books.some(book => book.id === 'JHN' && book.testament === 'NT'));
  const chapter = await read('/api/mobile/v1', { resource: 'chapter', translation: id, book: 'JHN', chapter: '3' });
  assert.ok(chapter.verses.some(verse => verse.number === 16 && verse.text.length > 20));
}
assert.equal(catalogue.translations.find(e => e.id === 'helloao-kin_ruf').isComplete, false);
for (const language of ['rw', 'fr', 'sw']) {
  const daily = await read('/api/mobile/v1', { resource: 'verse', language });
  assert.ok(daily.verse?.text.length > 10);
}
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
assert.equal(library.books.length, 13);
assert.equal(library.books.reduce((total, publication) => total + publication.pageCount, 0), 5296);
for (const publication of library.books) {
  const book = await read('/api/library/v1', { resource: 'book', id: publication.id });
  assert.equal(book.book.pageCount, publication.pageCount);
  for (const pageNumber of new Set(['1', String(Math.max(1, Math.floor(publication.pageCount / 2))), String(publication.pageCount)])) {
    const page = await read('/api/library/v1', { resource: 'page', id: publication.id, page: pageNumber });
    if (page.page.image) {
      const response = await fetch(`${base}/api/library/v1?${new URLSearchParams({ resource: 'image', id: publication.id, page: pageNumber })}`, { signal: AbortSignal.timeout(45000) });
      assert.equal(response.status, 200);
      assert.equal(response.headers.get('content-type'), 'image/webp');
      const bytes = new Uint8Array(await response.arrayBuffer());
      assert.equal(new TextDecoder().decode(bytes.slice(0, 4)), 'RIFF');
    } else {
      assert.ok(page.page.paragraphs.join(' ').length > 0);
    }
  }
}
const plan = await read('/api/mobile/v1', { resource: 'plan', plan: 'psalms-in-30-days' });
assert.equal(plan.plan.items.length, 30);
assert.equal(plan.plan.items[0].passages.length, 5);
assert.ok(plan.plan.items[0].passages.every(passage => passage.bookId === 'Ps'));
const sunset = await read('/api/sunset', { town: 'kigali' });
assert.ok(Date.parse(sunset.begins) < Date.parse(sunset.ends));
console.log('Complete supplied Bibiliya Yera, four provider Bible editions, daily verses, 500 hymns, all 13 publications / 5,296 pages, reading plans and Rwanda sunset: passed.');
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
