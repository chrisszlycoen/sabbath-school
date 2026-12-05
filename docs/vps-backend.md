# RCA SDA VPS backend

The mobile reading API is hosted on the existing Diamond Hardware VPS as a separate Docker Compose project under `/opt/rcasda`.

- Public base URL: `https://api.diamondhardware.co/rcasda`
- Health: `/api/health` (process liveness)
- Reader: `/api/mobile/v1?resource=catalog&language=rw`
- Supplied books: `/api/library/v1?resource=catalog`, with `book`, `page`, `image` and text `search` resources
- English hymn recordings: `/api/hymn-audio/v1?number=341`, with GET, HEAD and byte ranges for seeking
- Published lessons: `/api/sabbath-school/current` and `/api/sabbath-school/day`
- Rwanda sunset: `/api/sunset?town=kigali`
- Sabbath background gallery: `/api/sabbath-background`; cached images: `/api/sabbath-background/<numeric id>`

The ingress only allows the listed public reading endpoints. RCA SDA accounts and admin routes are not exposed at this address. The RCA SDA app listens on host loopback port 3270 and has a separate PostgreSQL container and persistent volume. It does not use the Diamond Hardware database. Existing ingress configuration is backed up before the scoped RCA SDA route is added, validated, and reloaded.

## Deployment

Build from the repository root with `ops/vps/Dockerfile` and `ops/vps/compose.yaml`. Upload source without `.env`, `.git`, `.aws`, `.codex`, `.agents`, cached corpora, PDFs, mobile build output or private signing material. `.dockerignore` also excludes those files.

On the VPS, `python3 /opt/rcasda/ops/vps/bootstrap.py` creates a private `.env` with a random database password if one does not exist, builds the app and importer images, applies migrations, and starts the app. The environment file has mode 0600. Subsequent deployments must preserve it and the `rcasda_database` volume.

Compose operations use:

```sh
sudo docker compose --env-file /opt/rcasda/.env -f /opt/rcasda/ops/vps/compose.yaml ps
```

After the local health check passes, `sudo python3 /opt/rcasda/ops/vps/publish-api.py` adds the scoped public route. It must be run only against the documented existing Diamond ingress. If the expected configuration differs, it stops without changing it. It restores the original file if validation fails.

The importer service is available only through the `tools` profile and is not a public web service. Run it for migrations and imports using `docker compose run --rm content <command>`. The imported public source cache uses its own volume.

## Sabbath photographs

Set `PIXABAY_API_KEY` only in the private server environment file and recreate the
app service. Do not place the key in Flutter defines, public environment variables,
GitHub, or release assets. The gallery returns photographer credits and our image
URLs; Pixabay responses and downloaded images are cached for 24 hours in the
`rcasda_background-cache` volume. The image service rejects unapproved hosts,
redirects, non-image responses, and downloads larger than 1.5 MB. Missing service
configuration or provider errors leave the mobile app's bundled scenery available.

The 1.5.0 deployment updates only the app image and scoped reading routes. Existing
database and publication/audio mounts are preserved. The previous 1.2.0 image is
retained for rollback. Keep the background cache volume during subsequent updates.

## Content and verification

The VPS stores the complete supplied Kinyarwanda XML Bible (66 books, 1,189 chapters, 31,167 original numbered verses), the earlier Kinyarwanda PDF import, the supplied English, French and Kiswahili JSON editions, and the existing KJV and WEB editions. Daily verses prefer a complete stored edition in the requested language. Complete hosted editions replace external feed choices for that language. Rufumbira is removed from the catalogue and daily-verse fallback at the owner's request. The standalone Kinyarwanda JSON contains only a New Testament and is not imported.

Prepare the XML with `python3 scripts/prepare-kinyarwanda-xml.py --output bible/kinyarwanda-xml.json`; validate all four sources with `npm run ingest:supplied-bibles -- --check`. Import using the content service with the private source folder mounted read-only and `SUPPLIED_BIBLES_DIR` set to its container path. Exact file hashes are recorded with import metadata. XML verse numbers and published text are preserved; layout whitespace is normalized. Supplied edition metadata and editorial verification remain pending.

The supplied Kinyarwanda hymnal contains 500 numbered hymns and 2,142 stanzas. The English hymnal contains 695 hymns followed by 225 responsive readings, imported with `npm run ingest:english-hymns` and `ENGLISH_HYMNS_FILE`. Original stanza order, text and chorus markers are preserved. All 695 instrumental recordings are stored at `/opt/rcasda/hymn-audio`, verified against the cevr/sda-hymns repository blob hashes, and mounted read-only. Their total size is 2,421,432,915 bytes. The server exposes an audio URL only when the verified manifest entry and file size match; readings 696–920 have no recording. Supplied content remains pending editorial review. The previous public-domain Hymnary collection is hidden from the catalogue; its database rows remain intact.

The 13 supplied books are prepared using `scripts/prepare-publications.py`. Generated files live outside Git at `/opt/rcasda/library`, mounted read-only into the app. Search and adjustable text are available for text PDFs; three scanned books retain their printed page images and offer zoom. Original PDFs, generated pages, private imports and signing material must not be published in Git or copied into app images. The Docker build context includes only application source.

Official lessons are fetched from Adventech in the selected language. A Kinyarwanda publication-in-progress notice returns HTTP 404 with `CONTENT_UNPUBLISHED`; it is never substituted with English or generated text. The lesson selector exposes other lessons and selects a published day when the current day is unavailable.

Deployment status on 1 December 2026: the VPS is reachable and `rcasda-app:1.2.0` is healthy. All four newly supplied complete Bible editions, both hymn collections, all 695 recordings and all 13 books are present. Public HTTPS checks passed for daily verses in Kinyarwanda, French and Kiswahili; complete Bible catalogues and passages; hymn lyrics and audio byte ranges; each book’s first, middle and last pages; current published lessons in all four languages; reading plans, sunset and private-route isolation. The on-server verifier checked every one of the 5,296 pages and 1,276 required images. Previous app images, the private environment and database backups are preserved.

For later updates, preserve the environment and database volume, back up and test restoration, verify private content hashes, build versioned images, run typecheck/lint/mobile API checks in the content container, recreate only the app service, validate ingress and run public live checks.

The book source PDFs remain on the owner's computer. If temporary archives no longer exist, regenerate them from those PDFs using the preparation script; never upload an incomplete catalogue as the final library.

Owner-supplied recordings can be added under the existing hymn-audio mount using
an optional `recordings` array in `manifest.json`. Each entry specifies its hymn
collection, number, safe MP3 filename, byte size and SHA-256. The 1.5.1 reading
service exposes these through the same byte-range endpoint with a `collection`
parameter; existing English URLs retain their behavior. Kinyarwanda hymn 2 has
the owner's supplied “The Coming King Is at the Door” recording. Keep the MP3
outside Git and verify its checksum before updating the manifest. The mobile
player already prioritizes the hymn API's audio URL, so no app rebuild is needed.

Before publishing a complete library catalogue, verify every prepared page and original page image on the VPS:

```sh
python3 /opt/rcasda/scripts/verify-publications.py --root /opt/rcasda/library --expected-books 13 --expected-pages 5296
```

For an update, pass `--catalog /path/to/staged/catalog.json` to validate the final catalogue before replacing the active one. The verifier checks every page number, catalogue metadata, required cover and scanned image, WebP header, and exact image length. A partial upload cannot pass. The current supplied set contains 13 books, 5,296 pages and 1,276 required images. The public live checks also read the first, middle and last pages of each book and verify the supplied complete Bibiliya Yera catalogue and selected passages.

The UI catalogue is complete in `rw`, `en`, `fr` and `sw`, but the Kinyarwanda, French and Kiswahili wording remains an editorial draft pending native-speaker and church terminology review.

Local validation: `npm run lint`, `npm run typecheck`, `npm run test:mobile`. Live reading checks: `node tests/live-mobile.mjs`, with optional `RCA_API_BASE`. Check public HTTPS through the ingress as well as the internal application. An unpublished official reading is reported as unavailable, separately from a connection or service failure.

## Recovery

Keep the private server environment file and database volume. Before an application upgrade involving data changes, create a database backup with `docker compose exec -T database pg_dump -U rcasda -d rcasda -Fc` and write it to a private backup location. Test restoration before treating a backup as a recovery copy. No automated off-server backup is configured by this change.

Rollback an application image by recreating only `app` with the prior image. Never remove the database volume to roll back application code. To remove public routing, restore the specific `nginx.conf.before-rcasda-*` backup only after checking whether later unrelated ingress changes exist; otherwise remove just the RCA SDA location blocks. Validate Nginx before reloading.

## Performance update, 3 December 2026

API `rcasda-app:1.5.3` is deployed from source `b874a13`. The active Compose
configuration is `/opt/rcasda/releases/1.5.3-b874a13/ops/vps/compose.yaml`;
continue using `/opt/rcasda/.env` and project name `rcasda`. For inspection:

```sh
sudo docker compose -p rcasda --env-file /opt/rcasda/.env -f /opt/rcasda/releases/1.5.3-b874a13/ops/vps/compose.yaml ps
```

The old image and the saved `previous-compose.yaml` in that release directory
remain available for rollback. Do not rebuild from the older root source and
retag it as this release. No database migration or content import was needed.
Build and validation logs plus origin/public benchmark results are in the
release directory. See `docs/content-loading-performance.md` for scope and
measurement limits.

## Library and AI repair, 4 December 2026

The live API is `rcasda-app:1.6.1`, built from `19c548dd4e77de5fcada41f0dbc57d1c1a7b30ac`. `/api/health` reports both the application version and source revision. The active Compose file is `/opt/rcasda/releases/1.6.1-19c548d/ops/vps/compose.yaml`; keep project name `rcasda` and private environment `/opt/rcasda/.env`.

The read-only publication mount is `/opt/rcasda/releases/1.6.1-282bd73/library`: 36 editions, 15,625 pages and 36 original covers, with permission confirmation and recognition limits recorded in `study-release-readiness.md`. Original page/PDF viewing is disabled. The original `/opt/rcasda/library` is retained for rollback. Hymn audio and background-cache mounts are preserved.

The new `rcasda_study-cache` volume stores only approved, source-keyed AI results for 24 hours under `/app/.next/cache/study-aids` (`STUDY_CACHE_DIR`). Files have owner-only permissions; the Groq credential stays in the private server environment. Preserve this volume across app updates. Failed generation/review results are never cached as approved output.

A private pre-update database backup was restored successfully into an isolated temporary database containing all 22 tables; no database migration was needed. The 1.5.3 image and saved previous Compose file are retained. All 16 unrelated running services kept their container IDs, images and start times. The shared ingress reload added only the scoped study/ads routes with bounded AI timeouts.

Release-directory `verification-stage.json` and `verification-public.json` record complete catalogue/cover and real AI checks. Public `tests/live-mobile.mjs` also passed complete supplied Bible, hymn/audio, official four-language lesson, plan and private-route checks. Production advertising remains disabled.

## Original-page reader, 5 December 2026

Release 1.6.2 restores original-page viewing for the three Kinyarwanda scanned
editions at the owner's request. Their 1,262 pages (217, 459 and 586) are verified
against the registered source and complete WebP files. No recognized body text is
served for these editions. The new 459-page online edition of Messages to Young
People replaces the older 460-page copy. The printed contents were manually read
and mapped to 233 physical page destinations; the Daniel/Revelation volumes have
separate offsets for each section. The reader supports swiping, pinch zoom and
contents search, and preserves progress by source hash.

The other 32 freshly prepared embedded-text editions retain all 13,738 extracted
pages. Word/page comparison against the exact downloaded PDFs is separate from
native-language editorial review. The existing Kinyarwanda beliefs edition is
preserved from the previous library. Newly found editions with pending permission
remain unavailable; `content/publications/requested-source-status.json` records
the outstanding requested translations.

The normal Android build automatically requests Google's sample banners in
eligible English/French reading placements. No load button or first-launch sample
setup screen remains. Kinyarwanda, Kiswahili, mixed-language, private, empty and
image-only reading placements remain excluded. Production advertising remains
disabled; no live advertising identifiers are shipped. User screens omit provider
and implementation explanations; privacy information and publication credits remain.

Deployment completed on 5 December 2026: health reports `1.6.2` and backend source
`6a9350853ce0b1cf745575d8c3106ff1a73006d6`. The active Compose file is
`/opt/rcasda/releases/1.6.2-bcf1a97/ops/vps/compose.yaml`, with the library in that
release directory. The directory name identifies the initial release preparation;
the final source revision is recorded in `source-revision.txt` and health.
Continue using project `rcasda` and private environment `/opt/rcasda/.env`.

All 36 authorized editions (15,382 pages) and all 1,262 original images passed
complete file/source checks. The catalogue also records three pending editions.
All 13 Kinyarwanda editions have chapter/day contents, including 28 beliefs
chapters and ten prayer days checked against their opening pages. The existing
beliefs body text is preserved; it is not described as a newly downloaded edition.

`verification-stage.json`, `verification-origin.json`, `verification-public.json`,
`staging-final.log` and `activation-final.log` record the final checks. Public Bible,
hymn/audio, book, lesson, plan, sunset and private-route checks passed. Today's
unpublished Kinyarwanda lesson correctly remains unavailable. The private backup
restored into an isolated database with all 22 tables. Only the app was recreated;
the database and unrelated service IDs were preserved. The previous 1.6.1 image,
library and `previous-compose.yaml` remain available for rollback.

The three signed Android variants use code 4014 and the existing certificate;
signature and 16 KB alignment checks passed. Their Flutter source is
`5e0c71b5af4b29085c532ff865566c56273da08b`; subsequent source changes only update
verification and publication metadata. `build-info.json` records Android and
backend revisions separately. Flutter analysis and 246 mobile tests passed, with
six skipped; backend tests, lint, TypeScript and both production builds passed.
No phone was connected for a final automatic-banner receipt check.

Source review: <https://github.com/chrisszlycoen/sabbath-school/pull/12>. It remains
open; deployment and release do not merge the PR.
