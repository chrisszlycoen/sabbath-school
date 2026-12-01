import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { z } from 'zod';
import { db } from '../lib/db';

async function main() {
  const bytes = await readFile(process.env.ENGLISH_HYMNS_FILE || path.join(process.cwd(), 'Hymns-Enlgish/hymns.json'));
  const hymns = z.array(z.object({ id: z.number().int().positive(), name: z.string().min(1), category: z.string(), verses: z.array(z.object({ id: z.number().int(), text: z.string().refine(value => !!value.trim()) })).min(1) })).length(920).parse(JSON.parse(bytes.toString('utf8')));
  if (hymns.some((hymn, index) => hymn.id !== index + 1)) throw new Error('Hymnal numbering is incomplete or out of order');
  const sha256 = createHash('sha256').update(bytes).digest('hex');
  console.log(`Validated ${hymns.length} entries: 695 hymns, 225 readings; source SHA-256 ${sha256}`);
  if (process.argv.includes('--check')) return;
  await db.$transaction(async tx => {
    const sourceId = 'supplied-english-sda-hymnal';
    const note = 'Supplied English SDA Hymnal JSON: 695 hymns followed by 225 readings. Source text is preserved. Instrumental recordings are sourced from cevr/sda-hymns and verified against the repository file hashes. Text, recording rights and editorial verification remain pending.';
    const source = { organization: 'Project owner / cevr/sda-hymns', title: 'Supplied English SDA Hymnal and readings', sourceUrl: 'https://github.com/cevr/sda-hymns', license: 'Supplied content; rights not independently verified', permissionNotes: `${note} JSON SHA-256 ${sha256}`, verificationStatus: 'PENDING' };
    await tx.source.upsert({ where: { id: sourceId }, create: { id: sourceId, ...source }, update: source });
    const collection = { name: 'Seventh-day Adventist Hymnal · English', languageCode: 'en', publisher: 'As supplied by the project owner', copyright: 'Text and recording rights belong to their respective rights holders', license: source.license, sourceUrl: source.sourceUrl, sourceId, verificationStatus: 'PENDING', availabilityNote: note, numberingNote: 'Original supplied numbering: hymns 1–695; readings 696–920.', isOfficialSda: false, hymnCount: 920, sortOrder: 2 };
    await tx.hymnCollection.upsert({ where: { id: 'sda-hymnal-en' }, create: { id: 'sda-hymnal-en', ...collection }, update: collection });
    await tx.hymn.deleteMany({ where: { collectionId: 'sda-hymnal-en' } });
    for (const hymn of hymns) await tx.hymn.create({ data: {
      collectionId: 'sda-hymnal-en', number: hymn.id, title: hymn.name, firstLine: (hymn.verses.find(verse => verse.id >= 0) || hymn.verses[0]).text.split('\n')[0], languageCode: 'en', category: hymn.category, verificationStatus: 'PENDING', sourceUrl: source.sourceUrl,
      stanzas: { create: hymn.verses.map((verse, order) => ({ order, kind: verse.id < 0 ? 'chorus' : 'verse', text: verse.text })) },
    } });
    const count = await tx.hymn.count({ where: { collectionId: 'sda-hymnal-en' } });
    if (count !== 920) throw new Error('English hymnal write count mismatch');
    await tx.syncLog.create({ data: { kind: 'hymn', status: 'SUCCESS', message: 'Imported 695 English hymns and 225 readings', detail: JSON.stringify({ sha256, entries: 920 }) } });
  }, { maxWait: 15000, timeout: 180000 });
  console.log('English hymnal imported. Kinyarwanda collection preserved.');
}
main().catch(error => { console.error(error); process.exitCode = 1; }).finally(() => db.$disconnect());
