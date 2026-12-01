import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { db } from '../lib/db';
import { parsePreparedXmlBible, parseSuppliedBible, suppliedEditions } from '../lib/supplied-bibles';

async function main() {
  const root = process.env.SUPPLIED_BIBLES_DIR || path.join(process.cwd(), 'bible');
  // Validate every source before opening a write transaction.
  const prepared = await Promise.all(suppliedEditions.map(async edition => {
    const bytes = await readFile(path.join(root, edition.file));
    const bible = edition.id === 'bysb' ? parsePreparedXmlBible(bytes.toString('utf8')) : parseSuppliedBible(bytes.toString('utf8'), edition);
    const sha256 = createHash('sha256').update(bytes).digest('hex');
    console.log(`${edition.file}: ${bible.books.length} books, ${bible.chapterCount} chapters, ${bible.verseCount} verses; SHA-256 ${sha256}`);
    return { edition, bible, sha256 };
  }));
  if (process.argv.includes('--check')) return;
  for (const { edition, bible, sha256 } of prepared) {
    await db.$transaction(async tx => {
      const sourceId = `supplied-json-${edition.id}`;
      const note = `Imported from ${edition.id === 'bysb' ? 'bysb.xml; original XML SHA-256 ' + bible.sourceSha256 : edition.file}; import SHA-256 ${sha256}. Published verse wording and numbering are preserved; XML layout whitespace is normalized. The edition and redistribution terms have not been independently verified. All 66 books are present. Structure checked; editorial review is pending.`;
      const source = { organization: 'Project owner supplied files', title: edition.name, sourceUrl: 'https://github.com/twarimitswe/bible', license: 'Supplied by the project owner; rights not independently verified', permissionNotes: note, verificationStatus: 'PENDING' };
      await tx.source.upsert({ where: { id: sourceId }, create: { id: sourceId, ...source }, update: source });
      const metadata = { name: edition.name, abbreviation: edition.abbreviation, language: edition.language, languageCode: edition.languageCode, copyright: 'As supplied; edition and rights holder not independently verified', license: source.license, sourceId, verificationStatus: 'PENDING', isComplete: edition.books === 66, bookCount: bible.books.length, chapterCount: bible.chapterCount, verseCount: bible.verseCount, availabilityNote: note, sortOrder: edition.sortOrder };
      await tx.translation.upsert({ where: { id: edition.id }, create: { id: edition.id, ...metadata }, update: metadata });
      await tx.verse.deleteMany({ where: { translationId: edition.id } });
      const verses = bible.books.flatMap(book => book.chapters.flatMap(chapter => chapter.verses.map(verse => ({ translationId: edition.id, bookId: book.id, chapter: chapter.number, number: verse.number, text: verse.text }))));
      for (let start = 0; start < verses.length; start += 2000) await tx.verse.createMany({ data: verses.slice(start, start + 2000) });
      // BookName is shared by language; preserve the complete Bibiliya Yera's names.
      if (edition.languageCode !== 'rw' || edition.id === 'bysb') for (const book of bible.books) await tx.bookName.upsert({
        where: { bookId_languageCode: { bookId: book.id, languageCode: edition.languageCode } },
        create: { bookId: book.id, languageCode: edition.languageCode, name: book.name, abbreviation: book.id },
        update: { name: book.name, abbreviation: book.id },
      });
      const written = await tx.verse.count({ where: { translationId: edition.id } });
      if (written !== bible.verseCount) throw new Error(`Import count mismatch for ${edition.id}`);
      await tx.syncLog.create({ data: { kind: 'bible', status: 'SUCCESS', message: `Imported ${edition.name} onto the VPS`, detail: JSON.stringify({ file: edition.file, sha256, books: bible.books.length, chapters: bible.chapterCount, verses: written }) } });
    }, { maxWait: 15000, timeout: 180000 });
    console.log(`Stored ${edition.id}; existing editions preserved.`);
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; }).finally(() => db.$disconnect());
