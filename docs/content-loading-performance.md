# Stable content loading

The mobile home screen keeps its small set of cards mounted while scrolling,
including the verse, sunset countdown and Happy Sabbath photo/animation.

`ApiClient` shares in-flight requests and keeps up to 128 successful public JSON
responses per server instance. Cache hits return synchronously, avoiding the
loading frame when a reader is reopened. Keys include every query parameter,
including language, translation, chapter, town and lesson. Publications are public
at `/api/library/v1`; account data at `/api/library` is excluded.

Daily verses expire at Rwanda midnight. Sunset responses expire at the earlier
of Rwanda midnight or Sabbath end. Other public content expires after five
minutes. Failed requests remain retryable, and catalogue refresh explicitly
invalidates its response. The home verse also refreshes at midnight or on resume.

The public mobile, sunset and lesson API routes share concurrent work and cache
successful responses for up to five minutes per worker, capped at midnight and
Sabbath end. Browser/CDN cache lifetimes are capped to the same boundary. Cache
storage is bounded, and errors, private responses and cookies are not retained.
The web sunset card keeps the valid weekly times through focus and timer events.

## Validation and latency target

Regression tests cover repeated scrolling, preserved Sabbath photo state,
remounting without a loading frame, request deduplication, language isolation,
expiry boundaries, retry, explicit invalidation and bounded server storage.

300–500 ms is a production response target, not a guaranteed deadline. Warm
client reads avoid the network entirely. Warm worker reads avoid database and
publisher requests. Cold workers, upstream calls and the user's connection can
still exceed the target. Measure first requests and warm p50/p95 separately
against a deployed production build; local cache unit timings do not measure
end-to-end API latency. No production deployment is part of this change.
