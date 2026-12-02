import { sabbathBackgroundImage } from "@/lib/sabbath-background";

export async function GET(_request: Request, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!/^[1-9]\d{0,11}$/.test(id)) return new Response(null, { status: 404 });
  try {
    const image = await sabbathBackgroundImage(Number(id));
    if (!image) return new Response(null, { status: 404 });
    return new Response(image.bytes, { headers: { "Content-Type": image.type, "Cache-Control": "public, max-age=86400, s-maxage=86400", "X-Content-Type-Options": "nosniff" } });
  } catch {
    return new Response(null, { status: 503, headers: { "Cache-Control": "no-store" } });
  }
}
