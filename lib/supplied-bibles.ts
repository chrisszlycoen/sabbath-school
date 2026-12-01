import { z } from 'zod';

const ids = 'Gen Exod Lev Num Deut Josh Judg Ruth 1Sam 2Sam 1Kgs 2Kgs 1Chr 2Chr Ezra Neh Esth Job Ps Prov Eccl Song Isa Jer Lam Ezek Dan Hos Joel Amos Obad Jonah Mic Nah Hab Zeph Hag Zech Mal Matt Mark Luke John Acts Rom 1Cor 2Cor Gal Eph Phil Col 1Thess 2Thess 1Tim 2Tim Titus Phlm Heb Jas 1Pet 2Pet 1John 2John 3John Jude Rev'.split(' ');
const codes = 'gn ex lv nm dt js jz/jud rt 1sm 2sm 1rs/1kgs 2rs/2kgs 1cr/1ch 2cr/2ch ed/ezr ne et jó/job sl/ps pv/prv ec ct/so is jr lm ez dn os/ho jl am ob jn mq/mi na hc/hk sf/zp ag/hg zc ml mt mc/mk lc/lk jo atos/act rm 1co 2co gl ef/eph fp/ph cl 1ts 2ts 1tm 2tm tt fm/phm hb tg/jm 1pe 2pe 1jo 2jo 3jo jd ap/re'.split(' ');
const chapters = [50,40,27,36,34,24,21,4,31,24,22,25,29,36,10,13,10,42,150,31,12,8,66,52,5,48,12,14,3,9,1,4,7,3,3,3,2,14,4,28,16,24,21,28,16,16,13,6,6,4,4,5,3,6,4,3,1,13,5,5,3,5,1,1,1,22];
const frenchNames = 'Genèse|Exode|Lévitique|Nombres|Deutéronome|Josué|Juges|Ruth|1 Samuel|2 Samuel|1 Rois|2 Rois|1 Chroniques|2 Chroniques|Esdras|Néhémie|Esther|Job|Psaumes|Proverbes|Ecclésiaste|Cantique des cantiques|Ésaïe|Jérémie|Lamentations|Ézéchiel|Daniel|Osée|Joël|Amos|Abdias|Jonas|Michée|Nahum|Habacuc|Sophonie|Aggée|Zacharie|Malachie|Matthieu|Marc|Luc|Jean|Actes|Romains|1 Corinthiens|2 Corinthiens|Galates|Éphésiens|Philippiens|Colossiens|1 Thessaloniciens|2 Thessaloniciens|1 Timothée|2 Timothée|Tite|Philémon|Hébreux|Jacques|1 Pierre|2 Pierre|1 Jean|2 Jean|3 Jean|Jude|Apocalypse'.split('|');

export const suppliedEditions = [
  { id: 'bysb', file: 'kinyarwanda-xml.json', name: 'Bibiliya Yera · XML', abbreviation: 'BY', languageCode: 'rw', language: 'Ikinyarwanda', books: 66, verses: 31167, sortOrder: 0 },
  { id: 'supplied-en', file: 'english.json', name: 'English Bible · supplied JSON', abbreviation: 'EN', languageCode: 'en', language: 'English', books: 66, verses: 31102, sortOrder: 4 },
  { id: 'supplied-fr', file: 'french.json', name: 'Bible française · fichier fourni', abbreviation: 'FR', languageCode: 'fr', language: 'Français', books: 66, verses: 30975, sortOrder: 5 },
  { id: 'supplied-sw', file: 'kiswahili.json', name: 'Biblia Takatifu · faili iliyotolewa', abbreviation: 'SW', languageCode: 'sw', language: 'Kiswahili', books: 66, verses: 31101, sortOrder: 6 },
] as const;

const schema = z.array(z.object({
  abbrev: z.string().min(1), name: z.string().min(1),
  chapters: z.array(z.array(z.string().min(1)).min(1)).min(1),
}));

/** Array positions are verse numbers in these supplied files. Never invent a missing verse. */
export function parseSuppliedBible(text: string, edition: { books: number; verses: number; languageCode: string }) {
  const raw = schema.parse(JSON.parse(text.replace(/^\uFEFF/, '')));
  if (raw.length !== edition.books || ![27, 66].includes(raw.length)) throw new Error('Unexpected Bible book count');
  const offset = raw.length === 27 ? 39 : 0;
  const books = raw.map((book, index) => {
    const canonical = offset + index;
    if (!codes[canonical].split('/').includes(book.abbrev) || book.chapters.length !== chapters[canonical]) {
      throw new Error(`Unexpected book identity/order or chapter count: ${book.name}`);
    }
    return {
      id: ids[canonical], name: edition.languageCode === 'fr' ? frenchNames[canonical] : book.name,
      chapters: book.chapters.map((chapter, c) => ({
        number: c + 1,
        verses: chapter.map((value, v) => {
          if (!value.trim() || /[\u0000-\u0008\u000B\u000C\u000E-\u001F\uFFFD]/.test(value)) {
            throw new Error(`Empty or corrupt verse: ${book.name} ${c + 1}:${v + 1}`);
          }
          return { number: v + 1, text: value };
        }),
      })),
    };
  });
  const verseCount = books.reduce((sum, book) => sum + book.chapters.reduce((s, chapter) => s + chapter.verses.length, 0), 0);
  if (verseCount !== edition.verses) throw new Error(`Expected ${edition.verses} verses, found ${verseCount}`);
  return { books, verseCount, chapterCount: books.reduce((sum, book) => sum + book.chapters.length, 0), sourceSha256: undefined as string | undefined };
}

export function parsePreparedXmlBible(text: string) {
  const bible = z.object({ sourceSha256: z.string().regex(/^[a-f0-9]{64}$/), books: z.array(z.object({
    id: z.string(), name: z.string().min(1), chapters: z.array(z.object({ number: z.number().int(), verses: z.array(z.object({ number: z.number().int().positive(), text: z.string().refine(value => !!value.trim() && !value.includes('\uFFFD')) })).min(1) })),
  })).length(66) }).parse(JSON.parse(text));
  const expected = [...chapters]; expected[28] = 4; expected[38] = 3;
  bible.books.forEach((book, index) => {
    if (book.id !== ids[index] || book.chapters.length !== expected[index]) throw new Error('XML book/chapter mismatch');
    book.chapters.forEach((chapter, c) => {
      if (chapter.number !== c + 1 || chapter.verses.some((verse, v) => v > 0 && verse.number <= chapter.verses[v - 1].number)) throw new Error('XML verse ordering mismatch');
    });
  });
  const verseCount = bible.books.reduce((sum, book) => sum + book.chapters.reduce((n, chapter) => n + chapter.verses.length, 0), 0);
  if (verseCount !== 31167) throw new Error('XML verse count mismatch');
  return { books: bible.books, verseCount, chapterCount: 1189, sourceSha256: bible.sourceSha256 };
}

type Edition = { languageCode: string; isComplete: boolean; verseCount: number; verificationStatus: string };
/** Keep providers as fallback choices only for languages without a full hosted edition. */
export function hostedFirst<T extends Edition, U extends Edition>(hosted: T[], providers: U[]): (T | U)[] {
  return [...hosted, ...providers.filter(provider => !hosted.some(edition =>
    edition.languageCode === provider.languageCode && edition.isComplete && edition.verseCount > 0 && edition.verificationStatus !== 'UNAVAILABLE'))];
}
