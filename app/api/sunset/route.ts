import { publicResponseCache } from "@/lib/public-response-cache";
import { NextResponse } from "next/server";
import { getSabbathSunset } from "@/lib/sunset";
import { sunsetPlace } from "@/lib/city-locations";
const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Methods": "GET, OPTIONS" };
export function OPTIONS() { return new Response(null, { status: 204, headers: CORS }); }

const cachedResponse = publicResponseCache();
export async function GET(request: Request) {
  return cachedResponse(request, () => readResponse(request));
}

async function readResponse(request: Request) {
  const town = new URL(request.url).searchParams.get("town") ?? "kigali";
  const location = sunsetPlace(town);
  if (!location) return NextResponse.json({ error: "Unknown town" }, { status: 400, headers: CORS });
  const week = Number(new URL(request.url).searchParams.get("week") ?? 0);
  if (!Number.isInteger(week) || week < 0 || week > 7) return NextResponse.json({ error: "Invalid week" }, { status: 400, headers: CORS });
  try {
    return NextResponse.json(await getSabbathSunset(location, new Date(), week), { headers: { ...CORS, "Cache-Control": "public, s-maxage=300" } });
  } catch {
    return NextResponse.json({ error: "Sunset times are unavailable. Please try again." }, { status: 502, headers: { ...CORS, "Cache-Control": "no-store" } });
  }
}
