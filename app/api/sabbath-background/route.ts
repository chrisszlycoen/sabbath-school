import { sabbathBackgrounds } from "@/lib/sabbath-background";

export async function GET() {
  try {
    return Response.json({ images: await sabbathBackgrounds() }, { headers: { "Cache-Control": "public, max-age=3600, s-maxage=86400" } });
  } catch {
    return Response.json({ images: [] }, { headers: { "Cache-Control": "no-store" } });
  }
}
