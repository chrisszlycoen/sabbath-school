import { publicResponseCache } from "@/lib/public-response-cache";
import { NextResponse } from "next/server";
import { getSabbathSunset, RWANDA_TOWNS, type RwandaTown } from "@/lib/sunset";
const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Methods": "GET, OPTIONS" };
export function OPTIONS() { return new Response(null, { status: 204, headers: CORS }); }

const cachedResponse = publicResponseCache();
export async function GET(request: Request) {
  return cachedResponse(request, () => readResponse(request));
}

async function readResponse(request: Request) {
  const town = new URL(request.url).searchParams.get("town") ?? "kigali";
  if (!Object.hasOwn(RWANDA_TOWNS, town)) return NextResponse.json({ error: "Unknown town" }, { status: 400, headers: CORS });
  const week = Number(new URL(request.url).searchParams.get("week") ?? 0);
  if (!Number.isInteger(week) || week < 0 || week > 7) return NextResponse.json({ error: "Invalid week" }, { status: 400, headers: CORS });
  const now = new Date(Date.now() + week * 7 * 86400000);
  try {
    return NextResponse.json(await getSabbathSunset(town as RwandaTown, now), { headers: { ...CORS, "Cache-Control": "public, s-maxage=300" } });
  } catch {
    return NextResponse.json({ error: "Sunset times are unavailable. Please try again." }, { status: 502, headers: { ...CORS, "Cache-Control": "no-store" } });
  }
}
