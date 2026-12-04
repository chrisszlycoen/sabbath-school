type Snapshot = { body: string; headers: [string, string][]; status: number; expires: number };

/** Bounded, per-worker cache. Use only for explicitly public, read-only routes. */
export function publicResponseCache(limit = 128, now = Date.now) {
  const entries = new Map<string, Snapshot>();
  const pending = new Map<string, Promise<Snapshot>>();
  return async (request: Request, load: () => Promise<Response>): Promise<Response> => {
    const started = performance.now();
    const requestTime = now();
    const url = new URL(request.url);
    url.searchParams.sort();
    const key = url.pathname + url.search;
    const cached = entries.get(key);
    const respond = (value: Snapshot, source: 'HIT' | 'MISS' | 'COALESCED') => {
      const headers = new Headers(value.headers);
      if (/\bpublic\b/.test(headers.get('cache-control') ?? '')) {
        const seconds = Math.max(0, Math.floor((value.expires - now()) / 1000));
        headers.set('Cache-Control', `public, max-age=${Math.min(60, seconds)}, s-maxage=${seconds}`);
      }
      const duration = (performance.now() - started).toFixed(1);
      headers.append('Server-Timing', `public_api;dur=${duration};desc="${source}"`);
      return new Response(value.body, { status: value.status, headers });
    };
    if (cached && cached.expires > now()) return respond(cached, 'HIT');
    const running = pending.get(key);
    if (running) return respond(await running, 'COALESCED');
    const task = (async () => {
      const response = await load();
      const body = await response.text();
      const time = now();
      // Never serve yesterday's daily verse/current lesson after Rwanda midnight.
      const midnight = (Math.floor((requestTime + 7_200_000) / 86_400_000) + 1) * 86_400_000 - 7_200_000;
      let expires = Math.min(time + 300_000, midnight);
      if (url.pathname === '/api/sunset' && response.ok) {
        const end = Date.parse(JSON.parse(body).ends);
        if (Number.isFinite(end)) expires = Math.min(expires, end);
      }
      const cacheable = response.ok && /\bpublic\b/.test(response.headers.get('cache-control') ?? '') && !response.headers.has('set-cookie');
      const headers = new Headers(response.headers);
      if (cacheable) {
        const seconds = Math.max(0, Math.floor((expires - time) / 1000));
        headers.set('Cache-Control', `public, max-age=${Math.min(60, seconds)}, s-maxage=${seconds}`);
      }
      const value: Snapshot = { body, status: response.status, headers: [...headers], expires };
      // A temporary upstream failure must remain retryable.
      if (cacheable) {
        for (const [id, entry] of entries) if (entry.expires <= time) entries.delete(id);
        if (entries.size >= limit) entries.delete(entries.keys().next().value!);
        entries.set(key, value);
      }
      return value;
    })();
    pending.set(key, task);
    try { return respond(await task, 'MISS'); }
    finally { if (pending.get(key) === task) pending.delete(key); }
  };
}
