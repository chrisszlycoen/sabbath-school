// Server-side only: the API key and Pixabay's temporary image URLs never reach clients.
export type SabbathBackground = { id: number; url: string; pageURL: string; credit: string };
type Photo = SabbathBackground & { download: string };
const DAY = 86400;
const MAX_IMAGE_BYTES = 1_500_000;

function pixabayURL(value: unknown, image = false): string | null {
  if (typeof value !== "string") return null;
  try {
    const url = new URL(value);
    const hosts = image ? ["pixabay.com", "cdn.pixabay.com"] : ["pixabay.com"];
    return url.protocol === "https:" && hosts.includes(url.hostname) && !url.username && !url.password && !url.port ? url.href : null;
  } catch { return null; }
}

async function gallery(): Promise<Photo[]> {
  const key = process.env.PIXABAY_API_KEY?.trim();
  if (!key) return [];
  const url = new URL("https://pixabay.com/api/");
  url.search = new URLSearchParams({ key, q: "peaceful landscape", category: "nature", image_type: "photo", orientation: "horizontal", safesearch: "true", editors_choice: "true", per_page: "24", min_width: "640" }).toString();
  const response = await fetch(url, { cache: "force-cache", next: { revalidate: DAY }, signal: AbortSignal.timeout(8000), redirect: "error" });
  if (!response.ok) throw new Error("Background service unavailable");
  const data = await response.json();
  if (!Array.isArray(data.hits)) throw new Error("Invalid background response");
  return data.hits.flatMap((hit: Record<string, unknown>) => {
    if (!hit || !Number.isSafeInteger(hit.id) || Number(hit.id) < 1) return [];
    const download = pixabayURL(hit.webformatURL, true), pageURL = pixabayURL(hit.pageURL);
    if (!download || !pageURL) return [];
    const id = Number(hit.id);
    return [{ id, url: `/api/sabbath-background/${id}`, pageURL, credit: typeof hit.user === "string" ? hit.user.slice(0, 80) : "Pixabay", download }];
  });
}

export async function sabbathBackgrounds(): Promise<SabbathBackground[]> {
  return (await gallery()).map(({ id, url, pageURL, credit }) => ({ id, url, pageURL, credit }));
}

export async function sabbathBackgroundImage(id: number): Promise<{ bytes: ArrayBuffer; type: string } | null> {
  const photo = (await gallery()).find(photo => photo.id === id);
  if (!photo) return null;
  // Download into the server's persistent Next data cache before serving our own URL.
  // This avoids permanent hotlinking and caches API requests for Pixabay's required 24 hours.
  const response = await fetch(photo.download, { cache: "force-cache", next: { revalidate: DAY }, signal: AbortSignal.timeout(10000), redirect: "error" });
  const type = response.headers.get("content-type")?.split(";")[0];
  if (!response.ok || !type || !["image/jpeg", "image/png", "image/webp"].includes(type) || Number(response.headers.get("content-length")) > MAX_IMAGE_BYTES) throw new Error("Background download unavailable");
  const reader = response.body?.getReader();
  if (!reader) throw new Error("Empty background image");
  const chunks: Uint8Array[] = [];
  let size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > MAX_IMAGE_BYTES) { await reader.cancel(); throw new Error("Background image too large"); }
    chunks.push(value);
  }
  if (!size) throw new Error("Empty background image");
  const bytes = new Uint8Array(size);
  let offset = 0;
  for (const chunk of chunks) { bytes.set(chunk, offset); offset += chunk.byteLength; }
  return { bytes: bytes.buffer, type };
}
