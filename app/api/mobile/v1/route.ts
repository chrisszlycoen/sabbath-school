import { publicResponseCache } from "@/lib/public-response-cache";
import { NextResponse } from "next/server";
import { z } from "zod";

import { getBook, getBooks, getChapter, getDailyVerse } from "@/lib/bible";
import { defaultTranslationId, getTranslation, listTranslations } from "@/lib/content";
import { getHymn, getHymnCollection, getHymnCollections, listHymns } from "@/lib/hymns";
import { getPlan, listPlans, parsePassages } from "@/lib/plans";
import { safeDb } from "@/lib/safe-db";
import { planPassages } from "@/lib/plan-passages";
import { helloaoBooks, helloaoChapter, helloaoDailyVerse, helloaoTranslation, helloaoTranslations } from "@/lib/helloao";
import { hostedFirst } from "@/lib/supplied-bibles";

export const dynamic = "force-dynamic";
const schema = z.object({
  resource: z.enum(["catalog", "verse", "books", "chapter", "hymns", "hymn", "plan"]),
  language: z.enum(["rw", "en", "fr", "sw"]).default("rw"),
  translation: z.string().regex(/^[a-zA-Z0-9_-]{1,80}$/).optional(),
  book: z.string().regex(/^[a-zA-Z0-9]{1,12}$/).optional(),
  chapter: z.coerce.number().int().min(1).max(200).optional(),
  collection: z.string().regex(/^[a-zA-Z0-9_-]{1,80}$/).optional(),
  section: z.enum(['hymns', 'readings']).optional(),
  number: z.coerce.number().int().min(1).max(100000).optional(),
  q: z.string().max(120).default(""),
  page: z.coerce.number().int().min(1).max(10000).default(1),
  plan: z.string().regex(/^[a-zA-Z0-9_-]{1,100}$/).optional(),
});
const unavailable = Symbol("database unavailable");
const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Methods": "GET, OPTIONS", "Access-Control-Allow-Headers": "Content-Type" };
export function OPTIONS() { return new Response(null, { status: 204, headers: CORS }); }
const notFound = () => NextResponse.json({ error: "CONTENT_UNAVAILABLE" }, { status: 404, headers: { ...CORS, "Cache-Control": "no-store" } });
const badRequest = () => NextResponse.json({ error: "INVALID_REQUEST" }, { status: 400, headers: { ...CORS, "Cache-Control": "no-store" } });
const ok = (data: unknown) => NextResponse.json(data, { headers: { ...CORS, "Cache-Control": "public, max-age=60, s-maxage=300" } });

/** Public reading API. It never returns account records or invented text. */
const cachedResponse = publicResponseCache();
export async function GET(request: Request) {
  return cachedResponse(request, () => readResponse(request));
}

async function readResponse(request: Request) {
  const parsed = schema.safeParse(Object.fromEntries(new URL(request.url).searchParams));
  if (!parsed.success) return badRequest();
  const p = parsed.data;
  if ((p.resource === 'books' || p.resource === 'chapter') && p.translation && helloaoTranslation(p.translation)) {
    try {
      if (p.resource === 'books') return ok({ translation: helloaoTranslation(p.translation), books: await helloaoBooks(p.translation) });
      if (!p.book || !p.chapter) return badRequest();
      const data = await helloaoChapter(p.translation, p.book, p.chapter);
      return data ? ok(data) : notFound();
    } catch {
      return NextResponse.json({ error: 'SERVICE_UNAVAILABLE' }, { status: 503, headers: { ...CORS, 'Cache-Control': 'no-store' } });
    }
  }
  const result = await safeDb(async () => {
    if (p.resource === "catalog") {
      const [translations, collections, plans] = await Promise.all([listTranslations(), getHymnCollections(), listPlans()]);
      return ok({ version: 1, translations: hostedFirst(translations, helloaoTranslations()), collections, plans });
    }
    if (p.resource === "verse") return ok({ verse: await getDailyVerse(p.language) ?? await helloaoDailyVerse(p.language) });
    if (p.resource === "books" || p.resource === "chapter") {
      if (!p.translation) return badRequest();
      const translation = await getTranslation(p.translation);
      if (!translation || translation.verificationStatus === "UNAVAILABLE" || !translation.verseCount) return notFound();
      if (p.resource === "books") return ok({ translation, books: await getBooks(translation.languageCode, translation.id) });
      if (!p.book || !p.chapter) return badRequest();
      const [chapter, book] = await Promise.all([getChapter(translation.id, p.book, p.chapter, translation.languageCode), getBook(p.book, translation.languageCode, translation.id)]);
      if (!chapter || !chapter.verses.length || !book) return notFound();
      return ok({ translation, book, ...chapter });
    }
    if (p.resource === "hymns" || p.resource === "hymn") {
      if (!p.collection) return badRequest();
      const collection = await getHymnCollection(p.collection);
      if (!collection || collection.verificationStatus === "UNAVAILABLE" || !collection.hymnCount) return notFound();
      if (p.resource === "hymns") return ok({ collection, ...await listHymns(collection.id, { query: p.q, page: p.page, perPage: 40, section: p.section }) });
      if (!p.number) return badRequest();
      const hymn = await getHymn(collection.id, p.number);
      return hymn ? ok({ hymn }) : notFound();
    }
    if (!p.plan) return badRequest();
    const translationId = p.translation ?? await defaultTranslationId();
    if (!translationId) return notFound();
    const [plan, translation] = await Promise.all([getPlan(p.plan), getTranslation(translationId)]);
    if (!plan || !translation || translation.verificationStatus === "UNAVAILABLE" || !translation.verseCount) return notFound();
    const books = await getBooks("en", translation.id);
    return ok({ translation, plan: { ...plan, items: plan.items.map((day) => ({ ...day, passages: parsePassages(day.passages).flatMap((label) => planPassages(label, books)) })) } });
  }, unavailable);
  return result === unavailable ? NextResponse.json({ error: "SERVICE_UNAVAILABLE" }, { status: 503, headers: { ...CORS, "Cache-Control": "no-store" } }) : result;
}
