import { publicResponseCache } from "@/lib/public-response-cache";
import { isLocale } from "@/lib/i18n/messages";

import { NextResponse } from "next/server";

import { getDayContent, SabbathApiError, SabbathContentUnavailableError } from "@/lib/adventech";

export const dynamic = "force-dynamic";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type",
};

export function OPTIONS() {
  return new Response(null, { status: 204, headers: CORS });
}

const cachedResponse = publicResponseCache();
export async function GET(request: Request) {
  return cachedResponse(request, () => readResponse(request));
}

async function readResponse(request: Request) {
  const params = new URL(request.url).searchParams;
  const language = params.get("language") ?? "en";
  if (!isLocale(language)) return NextResponse.json({ error: "Unsupported language" }, { status: 400, headers: CORS });
  const day = params.get("day") ?? "";
  const quarterId = params.get("quarter") ?? undefined;
  const lessonId = params.get("lesson") ?? undefined;

  if (!/^0[1-7]$/.test(day)) {
    return NextResponse.json(
      { error: "Choose a lesson day from Sabbath to Friday." },
      { status: 400, headers: CORS },
    );
  }

  if (quarterId || lessonId) {
    if (
      !quarterId ||
      !lessonId ||
      !/^\d{4}-0[1-4]$/.test(quarterId) ||
      !/^\d{2}$/.test(lessonId)
    ) {
      return NextResponse.json(
        { error: "Choose a valid quarter and lesson." },
        { status: 400, headers: CORS },
      );
    }
  }

  try {
    const content = await getDayContent(day, { quarterId, lessonId, language });
    return NextResponse.json(content, {
      headers: {
        ...CORS,
        "Cache-Control": "public, s-maxage=900, stale-while-revalidate=86400",
      },
    });
  } catch (error) {
    if (error instanceof SabbathContentUnavailableError) return NextResponse.json({ error: "CONTENT_UNPUBLISHED" }, { status: 404, headers: { ...CORS, "Cache-Control": "no-store" } });
    console.error("[sabbath-widget] day content", error);
    const status = error instanceof SabbathApiError ? 400 : 502;
    return NextResponse.json(
      { error: "That day’s reading could not be loaded. Please try again." },
      { status, headers: { ...CORS, "Cache-Control": "no-store" } },
    );
  }
}
