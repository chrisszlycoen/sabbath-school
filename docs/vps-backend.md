# RCA SDA VPS backend

The mobile reading API is hosted on the existing Diamond Hardware VPS as a separate Docker Compose project under `/opt/rcasda`.

- Public base URL: `https://api.diamondhardware.co/rcasda`
- Health: `/api/health` (process liveness)
- Reader: `/api/mobile/v1?resource=catalog&language=rw`
- Supplied books: `/api/library/v1?resource=catalog`, with `book`, `page`, `image` and text `search` resources
- Published lessons: `/api/sabbath-school/current` and `/api/sabbath-school/day`
- Rwanda sunset: `/api/sunset?town=kigali`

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

## Content and verification

The initial installation imported two sourced English Bible editions and three reading plans. The updated catalogue adds HelloAO English BSB, French Louis Segond, Kiswahili ULB, and the Rufumbira New Testament. The latter contains only 27 New Testament books and is explicitly identified as a Uganda edition, not a complete Rwanda Kinyarwanda Bible. Published wording is preserved and source/licence details accompany the editions. Kinyarwanda daily verses use New Testament references that this edition actually contains.

The supplied Kinyarwanda hymnal was imported as 500 numbered hymns and 2,142 stanzas, pending editorial review. The previous public-domain Hymnary collection is hidden from the catalogue; its database rows remain intact. The 13 supplied books are prepared using `scripts/prepare-publications.py`. Generated files live outside Git at `/opt/rcasda/library`, mounted read-only into the app. Search and adjustable text are available for text PDFs; three scanned books retain their printed page images and offer zoom. Original PDFs, generated pages and signing material must not be published in Git.

Official lessons are fetched from Adventech in the selected language. A Kinyarwanda publication-in-progress notice returns HTTP 404 with `CONTENT_UNPUBLISHED`; it is never substituted with English or generated text. The lesson selector exposes other lessons and selects a published day when the current day is unavailable.

Deployment status on 29 November 2026: the owner confirmed the VPS is unavailable because its subscription has not been paid. The latest application image is not active. The 500-hymn import and ten text-book uploads completed before the outage; three scanned-book uploads, backend rollout, ingress publication of the book endpoint, and public end-to-end checks remain pending. Do not treat local APK success as proof of live content availability.

After the owner renews the VPS:

1. Reconnect using the existing configured private key and agent. Preserve `/opt/rcasda/.env`, the database volume, and the previous `rcasda-app:1.0.0` image.
2. Upload the latest source archive and resume both book archives. Compare SHA-256 hashes before extracting. Extract book parts into `/opt/rcasda/library`; extract the final metadata patch last, because the partial catalogue intentionally exposed only completed books. Ensure the app's non-root user can read these files.
3. Build the versioned `rcasda-app:1.1.0` and `rcasda-content:1.1.0` images from the latest source. Run `npm run typecheck`, `npm run lint` and `npm run test:mobile` in the content container. The full application build also checks TypeScript.
4. Recreate only the app service, check its internal health, then run `ops/vps/publish-api.py` to publish the book endpoint through the existing ingress.
5. Run `node tests/live-mobile.mjs` through public HTTPS. It now checks four editions, daily verses, the 500-hymn catalogue, all 13 books including scanned pages, and route isolation. Restart the native app and verify a real lesson link through to the selected passage.

The book source PDFs remain on the owner's computer. If temporary archives no longer exist, regenerate them from those PDFs using the preparation script; never upload an incomplete catalogue as the final library.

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
