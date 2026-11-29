# Rwanda mobile release and language review

This release reuses the existing Next.js application as a progressive web app.
It preserves the existing Bible, hymnal, personal library and optional accounts.
It does not create an Android/iOS store package or change the database schema.

## Translation accuracy

The interface catalogue is `lib/i18n/messages.ts`. English source strings map to
Kinyarwanda, French and Kiswahili. Translation completeness and interpolation are
automatically tested. These checks do not establish linguistic or theological
accuracy. All non-English interface copy is an editorial draft.

Before public release, a native speaker of each language and an Adventist reviewer
should review every catalogue entry in its screen context, particularly church
terminology, instructions, errors, plurals and accessibility labels. Record names,
review date and approved revision in the release review. Test with young people,
older adults and readers who prefer large text on an actual low-cost Android phone.
Do not label translations verified until this independent review is complete.

Scripture, hymn lyrics, source titles, copyright notices and lesson content are
outside the interface catalogue. Never generate or rewrite these to fill a gap.
UI language and Bible edition remain separate choices. Existing French/Swahili
Bible and hymn availability is determined by the existing imported library; this
release does not claim to supply four complete authorised text libraries.
Administration and detailed source/legal descriptions remain in English.

## Public services checked on 29 November 2026

### Implemented: Adventech Sabbath School

- Official project: https://adventech.io/sabbath-school/
- Source and language codes: https://github.com/Adventech/sabbath-school-lessons
- Feed: https://sabbath-school.adventech.io/api/v2/kin/quarterlies/index.json
- Language mapping: Ikinyarwanda `kin`, English `en`, French `fr`, Kiswahili `sw`.
- Existing server proxy now validates the language, includes it in each upstream
  URL and cache key, and uses published text without translation. A missing feed
  is an explicit error. Old quarters are not labelled the current week.
- Live Kinyarwanda feed returned the 2026 fourth quarter during verification.
- The publisher reserves rights to lesson text; existing publication/permission
  review still applies. This change does not grant new redistribution rights.

### Implemented: Sunrise-Sunset.org

- Documentation: https://sunrise-sunset.org/api
- Public v2 endpoint; no key. Visible attribution is included beside the result.
- Seven named Rwanda towns with approximate town-centre coordinates. No device
  location permission is requested. These are sunset estimates for the selected
  town, not the person's exact location.
- Requests contain an explicit date and `tz=Africa/Kigali`. The UI shows the
  upcoming/current Friday and Saturday dates and 24-hour times. After Saturday
  sunset it advances to the following Sabbath. Failures show a retry control.
- A live Kigali request returned a valid ISO timestamp with UTC+02:00.

### Researched for a later release: Bible Brain audio

- API: https://www.faithcomesbyhearing.com/bible-brain/api-reference
- Catalogue: https://www.faithcomesbyhearing.com/bible-brain-available-content
- User flows: https://www.faithcomesbyhearing.com/bible-brain/user-flows
- Useful for listeners of all ages and people with limited reading vision.
  Requires a developer key and selection of authorised language/edition filesets.
  Low-bandwidth audio is documented. Offline permission varies by content.
- No key was supplied; no audio availability claim or simulated player was added.

### Researched for a later release: API.Bible

- Catalogue: https://www.api.bible/bibles
- Documentation: https://docs.api.bible/guides/bibles/
- Licensing: https://care.api.bible/article/369-understanding-api-bible-licensing
- Could expand authorised published editions. Requires an account/key and
  checking the precise edition's licence. No provider credentials or copied
  texts were added in this release.

## Installation, offline scope and updates

Use the existing hosting configuration. Serve over HTTPS; localhost is valid for
development. `app/manifest.ts` supplies standalone launch and PNG/maskable icons.
`/sw.js` must be served as JavaScript from the site root and should be revalidated
with `Cache-Control: no-cache`. The worker is registered in production only.
Settings captures the browser install prompt even if it arrives on another screen.
iPhone users receive Safari Add to Home Screen instructions when no native
browser install event is available.

The worker precaches only `/offline.html` and icons. It never stores personalised
HTML, APIs, notes or authentication requests. Readings require a connection. The
existing local library still stores bookmarks/notes/history on the device; a
shared device is not a private vault. The worker's cache version must be bumped
when its public offline resources change. New workers activate on a normal reload
once old clients have closed, avoiding a forced interruption during reading.

## Verification

`npm run test:mobile` exercises the four-language catalogue and placeholders,
Rwanda calendar boundaries, published-language requests (`rw` → `kin`), unchanged
publisher text, missing-translation errors without English fallback, lesson HTML
sanitisation, Saturday sunset rollover and the public-only offline cache allowlist.
These are eight contract tests using mocked network responses, separate from live API
checks. They do not certify language accuracy or database text completeness.

Also run TypeScript, ESLint and the production build. Review the phone layout,
language persistence after reload, large text, all reading themes, keyboard focus,
installation and offline screen. Database-backed reading/account flows require the
existing configured and populated PostgreSQL database. Do not fabricate demo
Scripture or user data when it is absent.

### Local validation limits

This checkout has no `DATABASE_URL` configured. The browser checks therefore
covered the interface, saved language/settings and graceful content-unavailable
states; real Bible/hymn data, registration and account sync were not exercised.
Direct public-source requests succeeded. The local Node process initially timed
out with its default address selection; an IPv4-first runtime request subsequently
retrieved the published Kinyarwanda catalogue successfully. Live feed rendering
should also be checked on the configured deployment. No artificial Scripture or successful API response was substituted.

Phone layout was checked at 320px and 390px, including no horizontal overflow,
language switching across all four options, saved French after reload, 32px text,
dark/light selection, and opening/dismissing search with Escape. This is not a
substitute for real-device and native-speaker usability testing.

Kinyarwanda month names use the official Unicode CLDR catalogue explicitly so
browsers without built-in `rw` date data cannot silently show English months:
https://github.com/unicode-org/cldr-json/blob/main/cldr-json/cldr-dates-full/main/rw/ca-gregorian.json
The production app returned the current Kinyarwanda week (2026-04, lesson 10,
seven days) and displayed live Kigali Friday/Saturday sunset times. Individual
upstream requests occasionally timed out in this local network and correctly
showed the translated retry state.

The local system disk filled during dependency setup. Build dependencies were
placed in `/tmp/rcasda-deps` and the build cache in `/tmp/rcasda-next-cache`; neither
is committed. A normal fresh installation uses the existing lockfile. Free local
disk space before reinstalling after a reboot clears temporary storage.
