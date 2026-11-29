import { z } from 'zod';
import { DAILY_REFERENCES } from './daily-references';

const BASE = 'https://bible.helloao.org/api';
// Deliberately selected published editions, checked against the provider's
// catalogue. Rufumbira is an NT edition; it is never labelled a full Rwanda Bible.
const editions = [
  { key: 'BSB', name: 'Berean Standard Bible', abbreviation: 'BSB', language: 'English', languageCode: 'en', books: 66, chapters: 1189, verses: 31086, license: 'Public domain', licenseUrl: 'https://berean.bible/' },
  { key: 'fra_lsg', name: 'Louis Segond 1910', abbreviation: 'LSG', language: 'Français', languageCode: 'fr', books: 66, chapters: 1189, verses: 31170, license: 'Public domain', licenseUrl: 'https://ebible.org/Scriptures/details.php?id=fraLSG' },
  { key: 'swh_ulb', name: 'Biblia Takatifu · Unlocked Literal Bible', abbreviation: 'ULB', language: 'Kiswahili', languageCode: 'sw', books: 66, chapters: 1189, verses: 31101, license: 'Creative Commons Attribution-ShareAlike 4.0. © 2019 Door43 World Missions Community. Unchanged published text.', licenseUrl: 'https://ebible.org/Scriptures/details.php?id=swhulb' },
  { key: 'kin_ruf', name: 'Rufumbira New Testament', abbreviation: 'RNT', language: 'Kinyarwanda / Rufumbira', languageCode: 'rw', books: 27, chapters: 260, verses: 7959, license: 'Creative Commons Attribution 4.0. © Bible Society of Uganda. Unchanged published text.', licenseUrl: 'https://creativecommons.org/licenses/by/4.0/' },
] as const;

export function helloaoTranslations() {
  return editions.map(e => ({ id: `helloao-${e.key}`, name: e.name, abbreviation: e.abbreviation,
    language: e.language, languageCode: e.languageCode, bookCount: e.books,
    chapterCount: e.chapters, verseCount: e.verses, isComplete: e.books === 66,
    verificationStatus: 'VERIFIED', license: e.license, copyright: e.license,
    sourceUrl: `${BASE}/${e.key}/books.json`, licenseUrl: e.licenseUrl,
    availabilityNote: e.key === 'kin_ruf' ? 'Rufumbira New Testament, published by Bible Society of Uganda: 27 New Testament books only. This is not the complete Rwanda Kinyarwanda Bible.' : '',
    provider: 'Free Use Bible API · HelloAO', sortOrder: 0 }));
}

export function helloaoTranslation(id: string) {
  return helloaoTranslations().find(e => e.id === id);
}

const bookSchema = z.object({ id: z.string().regex(/^[A-Z0-9]{3}$/), name: z.string(),
  commonName: z.string().optional(), order: z.number().int(), numberOfChapters: z.number().int() });
type PublishedBook = z.infer<typeof bookSchema>;

async function read(path: string) {
  const response = await fetch(`${BASE}/${path}`, { headers: { Accept: 'application/json' },
    signal: AbortSignal.timeout(20000), next: { revalidate: 86400 } });
  if (!response.ok) throw new Error(`Published Bible feed: ${response.status}`);
  return response.json();
}
function key(id: string) {
  const edition = editions.find(e => `helloao-${e.key}` === id);
  if (!edition) throw new Error('Unknown published Bible edition');
  return edition.key;
}
function bookInfo(b: PublishedBook) {
  const nt = ['MAT','MRK','LUK','JHN','ACT','ROM','1CO','2CO','GAL','EPH','PHP','COL','1TH','2TH','1TI','2TI','TIT','PHM','HEB','JAS','1PE','2PE','1JN','2JN','3JN','JUD','REV'];
  return { id: b.id, name: b.commonName || b.name, order: b.order,
    chapterCount: b.numberOfChapters, testament: nt.includes(b.id) ? 'NT' : 'OT' };
}
export async function helloaoBooks(id: string) {
  const data = z.object({ books: z.array(bookSchema) }).parse(await read(`${key(id)}/books.json`));
  return data.books.map(bookInfo);
}

export async function helloaoChapter(id: string, book: string, chapter: number) {
  if (!/^[A-Z0-9]{3}$/.test(book) || chapter < 1 || chapter > 200) return null;
  const fragment = z.union([z.string(), z.object({ text: z.string().optional() }).passthrough()]);
  const data = z.object({ book: bookSchema, chapter: z.object({ number: z.number().int(),
    content: z.array(z.object({ type: z.string(), number: z.number().int().optional(), content: z.array(fragment) })) })
  }).parse(await read(`${key(id)}/${book}/${chapter}.json`));
  if (data.book.id !== book || data.chapter.number !== chapter) throw new Error('Unexpected published chapter');
  return { translation: helloaoTranslation(id), book: bookInfo(data.book),
    bookName: data.book.commonName || data.book.name, chapter, chapterCount: data.book.numberOfChapters,
    verses: data.chapter.content.filter(row => row.type === 'verse' && row.number != null)
      .map(row => ({ number: row.number!, text: row.content.map(part => typeof part === 'string' ? part : part.text || '').filter(Boolean).join(' ').replace(/\s+/g, ' ').trim() })) };
}

export async function helloaoDailyVerse(language: string) {
  const id = ({ rw: 'helloao-kin_ruf', fr: 'helloao-fra_lsg', sw: 'helloao-swh_ulb' } as Record<string, string>)[language];
  if (!id) return null;
  const ids: Record<string, string> = { Ps:'PSA', John:'JHN', Isa:'ISA', Phil:'PHP', Prov:'PRO', Matt:'MAT', Rom:'ROM', Josh:'JOS', Jer:'JER', '2Tim':'2TI', Heb:'HEB', '1Pet':'1PE', Gal:'GAL', Col:'COL', Eph:'EPH', '1John':'1JN', '2Cor':'2CO', Jas:'JAS', '1Cor':'1CO', Zeph:'ZEP', Mic:'MIC', Rev:'REV' };
  const nt = ['JHN','PHP','MAT','ROM','2TI','HEB','1PE','GAL','COL','EPH','1JN','2CO','JAS','1CO','REV'];
  const references = language === 'rw' ? DAILY_REFERENCES.filter(ref => nt.includes(ids[ref.bookId])) : DAILY_REFERENCES;
  const target = references[Math.floor((Date.now() + 7200000) / 86400000) % references.length];
  const bookId = ids[target.bookId];
  const chapter = await helloaoChapter(id, bookId, target.chapter);
  const verse = chapter?.verses.find(v => v.number === target.verse);
  return verse && chapter ? { translationId: id, translationName: helloaoTranslation(id)!.name,
    bookId, bookName: chapter.bookName, chapter: target.chapter, verse: target.verse, text: verse.text } : null;
}
