import { NextResponse } from "next/server";
import { getSabbathSunset, RWANDA_TOWNS, type RwandaTown } from "@/lib/sunset";

export async function GET(request: Request) {
  const town = new URL(request.url).searchParams.get("town") ?? "kigali";
  if (!Object.hasOwn(RWANDA_TOWNS, town)) return NextResponse.json({ error: "Unknown town" }, { status: 400 });
  try {
    return NextResponse.json(await getSabbathSunset(town as RwandaTown), { headers: { "Cache-Control": "public, s-maxage=300" } });
  } catch {
    return NextResponse.json({ error: "Sunset times are unavailable. Please try again." }, { status: 502 });
  }
}
