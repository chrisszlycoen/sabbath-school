import { publicResponseCache } from "@/lib/public-response-cache";
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { NextResponse } from 'next/server';
import { z } from 'zod';
import register from '@/content/publications/editions.json';
import { PublicationLibrary } from '@/lib/publication-library';

export const dynamic = 'force-dynamic';
const ROOT = process.env.PUBLICATIONS_DIR || path.join(process.cwd(), 'content/cache/publications');
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Methods': 'GET, OPTIONS' };
const querySchema = z.object({ resource: z.enum(['catalog', 'book', 'page', 'image', 'cover', 'search']).default('catalog'),
  id: z.string().regex(/^[a-z0-9-]{1,80}$/).optional(), page: z.coerce.number().int().min(1).max(5000).default(1),
  language: z.enum(['rw','en','fr','sw']).optional(),
  q: z.string().min(2).max(120).optional() });
const library = new PublicationLibrary(ROOT, register.editions);
const json = (data: unknown) => NextResponse.json(data, { headers: { ...cors, 'Cache-Control': 'public, max-age=60' } });
export function OPTIONS() { return new Response(null, { status: 204, headers: cors }); }
const cachedResponse = publicResponseCache();
export async function GET(request: Request) {
  // Images remain binary streams with their existing long-lived HTTP cache.
  if (['image', 'cover'].includes(new URL(request.url).searchParams.get('resource') || '')) return readResponse(request);
  return cachedResponse(request, () => readResponse(request));
}

async function readResponse(request: Request) {
  const parsed = querySchema.safeParse(Object.fromEntries(new URL(request.url).searchParams));
  if (!parsed.success) return NextResponse.json({ error: 'INVALID_REQUEST' }, { status: 400, headers: { ...cors, 'Cache-Control': 'no-store' } });
  const p = parsed.data;
  try {
    if (p.resource === 'catalog') return json({ version: 2, books: await library.catalog(p.language) });
    if (!p.id) return NextResponse.json({ error: 'INVALID_REQUEST' }, { status: 400, headers: cors });
    if (p.resource === 'cover' || p.resource === 'image') {
      const image = await readFile(p.resource === 'cover'
        ? await library.coverPath(p.id) : await library.imagePath(p.id, p.page));
      return new Response(new Uint8Array(image), { headers: { ...cors, 'Content-Type': 'image/webp', 'Cache-Control': 'public, max-age=86400', 'X-Content-Type-Options': 'nosniff' } });
    }
    const { book: publication, textReady, imageReady } = await library.prepared(p.id);
    if (!textReady && !imageReady) throw new Error('Edition not prepared');
    if (p.page > publication.pageCount) throw new Error('Page outside publication');
    const { pages } = publication;
    const metadata = await library.metadata(p.id);
    if (p.resource === 'book') return json({ book: metadata });
    if (p.resource === 'page') {
      const page = pages[p.page - 1];
      return json({ book: metadata, page: { ...page, paragraphs: imageReady ? [] : page.paragraphs, image: imageReady } });
    }
    if (p.resource === 'search') {
      if (!p.q || imageReady) return json({ results: [] });
      const needle = p.q.toLocaleLowerCase();
      return json({ results: pages.flatMap(page => {
        const text = page.paragraphs.join('\n\n');
        const index = text.toLocaleLowerCase().indexOf(needle);
        return index < 0 ? [] : [{ page: page.number, snippet: text.slice(Math.max(0, index - 60), index + needle.length + 140) }];
      }).slice(0, 60) });
    }
    throw new Error('Unsupported resource');
  } catch {
    return NextResponse.json({ error: 'CONTENT_UNAVAILABLE' }, { status: 404, headers: { ...cors, 'Cache-Control': 'no-store' } });
  }
}
