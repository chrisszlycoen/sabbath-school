import { publicResponseCache } from "@/lib/public-response-cache";
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { NextResponse } from 'next/server';
import { z } from 'zod';
import register from '@/content/publications/editions.json';
import { canDistributePublication, canDistributeCover } from '@/lib/publication-rights';

export const dynamic = 'force-dynamic';
const ROOT = process.env.PUBLICATIONS_DIR || path.join(process.cwd(), 'content/cache/publications');
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Methods': 'GET, OPTIONS' };
const querySchema = z.object({ resource: z.enum(['catalog', 'book', 'page', 'image', 'cover', 'search']).default('catalog'),
  id: z.string().regex(/^[a-z0-9-]{1,80}$/).optional(), page: z.coerce.number().int().min(1).max(5000).default(1),
  language: z.enum(['rw','en','fr','sw']).optional(),
  q: z.string().min(2).max(120).optional() });
type Book = { sourceSha256: string; textValidated?: boolean; id: string; pageCount: number; pages: { number: number; paragraphs: string[]; image: boolean }[] };
const cache = new Map<string, { expires: number; book: Book }>();
async function book(id: string) {
  const old = cache.get(id);
  if (old && old.expires > Date.now()) return old.book;
  const value = JSON.parse(await readFile(path.join(ROOT, id, 'book.json'), 'utf8')) as Book;
  cache.set(id, { expires: Date.now() + 60000, book: value });
  return value;
}
const json = (data: unknown) => NextResponse.json(data, { headers: { ...cors, 'Cache-Control': 'public, max-age=60' } });
export function OPTIONS() { return new Response(null, { status: 204, headers: cors }); }
const cachedResponse = publicResponseCache();
export async function GET(request: Request) {
  // Images remain binary streams with their existing long-lived HTTP cache.
  if (new URL(request.url).searchParams.get('resource') === 'image') return readResponse(request);
  return cachedResponse(request, () => readResponse(request));
}

async function readResponse(request: Request) {
  const parsed = querySchema.safeParse(Object.fromEntries(new URL(request.url).searchParams));
  if (!parsed.success) return NextResponse.json({ error: 'INVALID_REQUEST' }, { status: 400, headers: { ...cors, 'Cache-Control': 'no-store' } });
  const p = parsed.data;
  try {
    if (p.resource === 'catalog') return json({ version: 2, books: register.editions.filter(e => !p.language || e.languageCode === p.language).map(e => ({
      id: e.id, masterId: e.masterId, title: e.title, author: e.author, languageCode: e.languageCode,
      collection: e.collection, pageCount: e.pageCount, sourceSha256: e.sourceSha256, sourceUrl: 'sourceUrl' in e ? e.sourceUrl : '',
      rights: e.rights, availability: canDistributePublication(e) ? 'readable' : e.availability,
      coverAvailable: canDistributeCover(e),
    })) });
    if (!p.id) return NextResponse.json({ error: 'INVALID_REQUEST' }, { status: 400, headers: cors });
    const edition = register.editions.find(e => e.id === p.id);
    if (!edition || !canDistributePublication(edition)) throw new Error('Edition permission unresolved');
    const publication = await book(p.id);
    if (publication.sourceSha256 !== edition.sourceSha256 || publication.textValidated !== true) throw new Error('Edition text not validated');
    if (p.page > publication.pageCount) throw new Error('Page outside publication');
    const { pages, ...originalMetadata } = publication;
    const metadata = {...originalMetadata, ...edition};
    if (p.resource === 'book') return json({ book: metadata });
    if (p.resource === 'page') {
      const page = pages[p.page - 1];
      return json({ book: metadata, page: { ...page, image: false } });
    }
    if (p.resource === 'search') {
      if (!p.q) return json({ results: [] });
      const needle = p.q.toLocaleLowerCase();
      return json({ results: pages.flatMap(page => {
        const text = page.paragraphs.join('\n\n');
        const index = text.toLocaleLowerCase().indexOf(needle);
        return index < 0 ? [] : [{ page: page.number, snippet: text.slice(Math.max(0, index - 60), index + needle.length + 140) }];
      }).slice(0, 60) });
    }
    if (!canDistributeCover(edition) || (p.resource === 'image' && p.page !== 1)) throw new Error('Only authorized covers are served');
    const image = await readFile(path.join(ROOT, p.id, p.resource === 'cover' ? 'cover.webp' : '1.webp'));
    return new Response(new Uint8Array(image), { headers: { ...cors, 'Content-Type': 'image/webp', 'Cache-Control': 'public, max-age=86400', 'X-Content-Type-Options': 'nosniff' } });
  } catch {
    return NextResponse.json({ error: 'CONTENT_UNAVAILABLE' }, { status: 404, headers: { ...cors, 'Cache-Control': 'no-store' } });
  }
}
