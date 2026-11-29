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
assert.ok(catalogue.collections.some(collection => collection.id === 'hymnary-pd-en' && collection.hymnCount > 1000));
const chapter = await read('/api/mobile/v1', { resource: 'chapter', translation: 'kjv', book: 'John', chapter: '3' });
assert.equal(chapter.verses.length, 36);
assert.ok(chapter.verses.find(verse => verse.number === 16).text.includes('For God so loved the world'));
const hymns = await read('/api/mobile/v1', { resource: 'hymns', collection: 'hymnary-pd-en', q: 'Amazing grace' });
assert.ok(hymns.hymns.length > 0);
const hymn = await read('/api/mobile/v1', { resource: 'hymn', collection: 'hymnary-pd-en', number: String(hymns.hymns[0].number) });
assert.ok(hymn.hymn.stanzas.length > 0);
const plan = await read('/api/mobile/v1', { resource: 'plan', plan: 'psalms-in-30-days' });
assert.equal(plan.plan.items.length, 30);
assert.equal(plan.plan.items[0].passages.length, 5);
assert.ok(plan.plan.items[0].passages.every(passage => passage.bookId === 'Ps'));
const sunset = await read('/api/sunset', { town: 'kigali' });
assert.ok(Date.parse(sunset.begins) < Date.parse(sunset.ends));
console.log('Live Bible, hymn search, hymn reader, complete reading-plan ranges and Rwanda sunset: passed.');
await Promise.all(['rw', 'en', 'fr', 'sw'].map(async language => {
  const week = await read('/api/sabbath-school/current', { language });
  assert.ok(week.days.length === 7);
  const query = new URLSearchParams({ language, quarter: week.quarter.id, lesson: week.lesson.id, day: week.todayDayId });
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
