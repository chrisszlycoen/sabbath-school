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
end-to-end API latency. Deployment and live measurements must be recorded separately from local tests.

## Release 1.5.3 verification

The update is based on released 1.5.2 source and retains the Help page, responsive
readings, notebook redesign and existing recordings. The header wordmark is 18
logical pixels. All 217 Flutter tests pass. The hymn reader yields before notifying
its parent when a cached response completes during page construction.

`node scripts/benchmark-public-api.mjs <base-url> 6` measures complete response
bodies with a reused HTTP connection. It reports the first observed request
(which may already be cached), repeat p50/p95, statuses and server timing. Any
HTTP failure or repeat p95 above 500 ms makes the benchmark fail. `Server-Timing`
on cached public API routes identifies HIT, MISS and COALESCED work and its duration.
Publications JSON uses the same response cache; publication images retain their
binary response path.

On 3 December 2026, before deployment of this update, all benchmark reads returned
200. Observed repeat p95 from this workstation was: catalogue 1169 ms, daily verse
768 ms, Bible books 945 ms, chapter 656 ms, hymn 694 ms, publications 679 ms,
sunset 424 ms, Kinyarwanda current lesson 743 ms and English current lesson
1225 ms. These measurements do not meet the 500 ms target overall. Remeasure
after deploying the API update; app rebuilds alone do not replace server code.

## Deployment result, 3 December 2026

API image `rcasda-app:1.5.3`, source commit `b874a13`, is active and healthy.
The production build, TypeScript, lint and all 28 Node tests passed on the VPS.
An isolated local-port instance passed the complete live mobile content suite,
then the active instance passed it again after the service switch. The previous
image remains available; the database container, environment and volumes were
preserved. The temporary validation instance was removed after verification.

The staged API's repeat origin p95 was 7–30 ms. A separate public HTTPS check
from the VPS returned 200 for every request, with repeat p95 of 31–189 ms across
all measured endpoints (three samples each). The workstation check used ten
samples per endpoint: all returned 200 and cached API work took about 0.1 ms,
but public repeat p95 ranged from 756 to 6979 ms. The API meets 500 ms in the
server-side and public-from-VPS checks; it does not meet a universal end-to-end
500 ms guarantee across the workstation's network path.

Signed Android 1.5.3 installers use build number 2011, the existing signing
certificate and increased per-ABI version codes. The app must be updated on the
phone to receive the mobile changes. No connected phone or emulator was
available for installation. Draft review: GitHub PR #8.
