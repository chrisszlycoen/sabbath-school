import { createReadStream } from 'node:fs';
import { Readable } from 'node:stream';
import { audioRange, hymnAudio } from '@/lib/hymn-audio';

export const dynamic = 'force-dynamic';
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Methods': 'GET, HEAD, OPTIONS', 'Access-Control-Allow-Headers': 'Range', 'Access-Control-Expose-Headers': 'Content-Length, Content-Range, Accept-Ranges' };
export function OPTIONS() { return new Response(null, { status: 204, headers: cors }); }
async function serve(request: Request, head = false) {
  const params = new URL(request.url).searchParams;
  const value = params.get('number') || '';
  const collection = params.get('collection') ?? 'sda-hymnal-en';
  if (!['sda-hymnal-en', 'sda-hymnal-rw'].includes(collection) || !/^\d{1,3}$/.test(value) || Number(value) < 1 || Number(value) > (collection === 'sda-hymnal-rw' ? 500 : 695)) return Response.json({ error: 'INVALID_REQUEST' }, { status: 400, headers: cors });
  const audio = await hymnAudio(Number(value), collection);
  if (!audio) return Response.json({ error: 'CONTENT_UNAVAILABLE' }, { status: 404, headers: { ...cors, 'Cache-Control': 'no-store' } });
  const range = audioRange(request.headers.get('range'), audio.size);
  if (!range) return new Response(null, { status: 416, headers: { ...cors, 'Content-Range': `bytes */${audio.size}` } });
  const { start, end, partial } = range;
  const headers = { ...cors, 'Content-Type': 'audio/mpeg', 'Content-Length': String(end - start + 1), 'Accept-Ranges': 'bytes', 'Cache-Control': 'public, max-age=86400', 'X-Content-Type-Options': 'nosniff', ETag: `"${audio.sha}"`, ...(partial ? { 'Content-Range': `bytes ${start}-${end}/${audio.size}` } : {}) };
  return new Response(head ? null : Readable.toWeb(createReadStream(audio.filename, { start, end })) as ReadableStream, { status: partial ? 206 : 200, headers });
}
export function GET(request: Request) { return serve(request); }
export function HEAD(request: Request) { return serve(request, true); }
