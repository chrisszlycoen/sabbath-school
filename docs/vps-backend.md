# RCA SDA VPS backend

The mobile reading API is hosted on the existing Diamond Hardware VPS as a separate Docker Compose project under `/opt/rcasda`.

- Public base URL: `https://api.diamondhardware.co/rcasda`
- Health: `/api/health` (process liveness)
- Reader: `/api/mobile/v1?resource=catalog&language=rw`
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

The initial installation imports two sourced English Bible editions, the public-domain Hymnary library, and three reading plans. Importers validate structure and record their sources. Official lesson content is fetched from Adventech in the selected language; a known Kinyarwanda publication-in-progress notice returns HTTP 404 with `CONTENT_UNPUBLISHED`. It is never substituted with an English or generated reading.

The original supplied Kinyarwanda Bible and hymnal PDFs are absent from this checkout. Their text remains unavailable until authorised source files are supplied and validated. The public-domain hymn catalogue uses platform catalogue numbers, not official SDA hymnal numbering.

The UI catalogue is complete in `rw`, `en`, `fr` and `sw`, but the Kinyarwanda, French and Kiswahili wording remains an editorial draft pending native-speaker and church terminology review.

Local validation: `npm run lint`, `npm run typecheck`, `npm run test:mobile`. Live reading checks: `node tests/live-mobile.mjs`, with optional `RCA_API_BASE`. Check public HTTPS through the ingress as well as the internal application. An unpublished official reading is reported as unavailable, separately from a connection or service failure.

## Recovery

Keep the private server environment file and database volume. Before an application upgrade involving data changes, create a database backup with `docker compose exec -T database pg_dump -U rcasda -d rcasda -Fc` and write it to a private backup location. Test restoration before treating a backup as a recovery copy. No automated off-server backup is configured by this change.

Rollback an application image by recreating only `app` with the prior image. Never remove the database volume to roll back application code. To remove public routing, restore the specific `nginx.conf.before-rcasda-*` backup only after checking whether later unrelated ingress changes exist; otherwise remove just the RCA SDA location blocks. Validate Nginx before reloading.
