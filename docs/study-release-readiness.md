# SabbathLight 1.6.1 repair — 4 December 2026

## Result and deployment

The 1.6.0 app expected multilingual catalogue, reading-availability and cover fields that the live 1.5.3 backend did not provide. The old server ignored book-language queries, and the new AI routes were absent. This repair updates both sides, preserves the existing database and records the backend version/source revision in `/api/health`.

The live backend is `rcasda-app:1.6.1`, source `19c548dd4e77de5fcada41f0dbc57d1c1a7b30ac`, deployed on 4 December 2026. Public HTTPS checks passed for all 36 readers/covers, existing Bible, hymn/audio, lesson and plan flows, and real source-reviewed AI results. All 16 other running services retained their container IDs, images and start times; the Diamond Hardware application and database were unchanged. SabbathLight remains its separate `rcasda` Compose project. The former 1.5.3 image/configuration and original library remain available for rollback. A private database backup was restored successfully in an isolated temporary database containing all 22 tables. No database migration is required.

## Reading and layout

- App language is the only language choice. The separate book-language dropdown is removed. Books follow the app language; hymns use English for English/French and Kinyarwanda for Kinyarwanda/Kiswahili.
- Compact book cards retain the exact source covers. A 32-pixel gap separates the shelf from the notebook card. Existing list/grid preference, filters, saved items, notebook redesign, audio and content-loading improvements remain.
- Cover serving supports both the existing `1.webp` and new `cover.webp` filenames. Cover availability is independent of text recognition. The catalogue reports actual prepared-file readiness; it never advertises a missing edition as readable.
- Existing supplied Kinyarwanda embedded text migrates without requiring a flag introduced after those editions were originally verified. Exact source hashes, page counts, numbering and paragraph structures remain checked. Readers start at the first prepared text page, including saved progress left on an old cover page.
- Original PDF/page viewing remains absent. Blank/illustration pages are distinguished from missing text. Copy, highlights, sharing, complete scripture ranges, source-aware notebooks and reading progress remain supported.
- Privacy has its own spaced section after device history. Font and source acknowledgements remain available inside the collapsed section on the Privacy page; they no longer occupy the main Settings list or interrupt startup.

## Editions and permission confirmation

The owner explicitly confirmed permission to use these books and covers. The 36 exact edition hashes now reference the owner declaration in `publication-authorization.md`. This is an owner confirmation, not an independently verified publisher licence or a claim that free downloads imply redistribution rights. No private permission letters or credentials are published.

| Language | Registered/prepared editions |
| --- | --- |
| Kinyarwanda | 13 |
| English | 9 |
| French | 9 |
| Kiswahili | 5 |

The Kiswahili set covers four requested works, with a separate condensed Great Controversy edition. Missing works have not been invented or silently substituted. The additional Kinyarwanda Daniel works, Seventh-day Adventists Believe and Ten Days of Prayer remain distinct resources; corresponding English/French additions were investigated but are not included in these nine-book sets.

All 10,329 pages from the 23 downloaded PDFs were re-extracted and compared with the exact source word sequences and page counts. The old 50-character threshold was removed so short headings and page-number text are retained. Image-only pages in those files were covers. Only prepared JSON text and original covers are deployed; source PDFs remain private.

The three scanned Kinyarwanda editions contain 1,263 pages. An isolated Tesseract Latin-script job retains a source-image hash, recognized paragraphs and confidence diagnostics for every page. Its text is identified as recognized scan text in the reader and details. Structural completion and source-image hashes do not establish perfect transcription: visual samples revealed recognition errors, and native proofreading/correction remains required. No AI was used to invent or rewrite book text. The original private scans and audit data are retained for correction.

The prepared library contains 15,625 numbered pages and 36 original covers. Staging and public HTTPS checks read each edition's first text, middle and final pages and validated every cover's WebP bytes and source metadata.

## AI operation and quality

The private Groq key is configured only on the backend. Default model: `openai/gpt-oss-120b`. Summaries are labelled study aids and do not replace the published lesson. Kinyarwanda Inside Story uses the matching complete English story and the requested title “Amakuru y’ahandi”. Other languages use their official published story.

Generation uses strict structured output, preserves the required paragraph structure, removes Markdown stars/backticks and renders continuous readable paragraphs. Whole stories retain paragraph order and numeric facts. A separate source comparison checks faithfulness, coverage and target-language quality. A failed result receives at most one checked revision per request; rejected text is never returned or cached as an approved result. Kinyarwanda terminology guidance addresses observed mistranslations of Easter, revival meetings and quantities; proper names are not treated as English fallback prose.

Real provider checks passed an English summary, a corrected Kinyarwanda summary and the full nine-paragraph Kinyarwanda Inside Story. These checks caught actual incomplete/mistranslated proposals before accepting corrected text. Automated source comparison still cannot guarantee semantic accuracy or replace native-language editorial review.

Requests have a 75-second generation/review deadline, three concurrent jobs, a default 100 uncached jobs per process/UTC day, a private, source-keyed 24-hour successful-result cache that survives container restarts, and bounded retries for short provider rate limits. Private correction feedback survives a rate-limited retry for ten minutes in a bounded in-memory cache. Concurrency, quota and correction feedback are process-local; approved results are stored atomically with owner-only access in the dedicated study-cache volume. This is not a durable multi-server billing limit. Provider project limits and review remain relevant before scaling.

## Advertising

The reader footer is wired to the central policy controller, but production serving remains disabled and no supplied page has received advertising approval. Only official test identifiers are present. Book permission alone cannot enable ads. Actual content/app languages, nonempty text, per-page placement/policy/audience approval, remote configuration and UMP consent all remain required. Kinyarwanda, Kiswahili, mixed-language, loading and personal screens cannot request ads.

SDK platform-channel tests cover consent before initialization, the official test banner/non-personalized request, remote kill/denied consent, stale responses and blocked-language transitions. Stable rebuilds no longer reload banners, and resuming a route rechecks eligibility. This is integration testing with a simulated native side, not proof of a real ad received on a device. See `admob-preparation.md` for publisher configuration still required.

## Validation and release artifact

- Flutter analysis passed and the integrated suite passed all 234 tests, including new language/layout/privacy and advertising-controller regressions.
- All seven backend test files passed; TypeScript and lint passed. New tests reject wrong edition hashes/incomplete files, preserve legacy text and covers, remove Markdown, reject unsupported AI claims, and retain checked revision feedback across provider limits.
- The signed arm64 APK is version 1.6.1, versionCode 4013, application ID `rw.rcasda.app`, minimum API 24 and target API 36. Its certificate matches previous releases and its version code permits upgrading 1.6.0. Credential checks passed. No source PDFs, backend key or signing files are bundled.
- No physical Android device is connected. A physical-device test and actual test-ad/network inspection have not been performed. Google Play submission, public privacy-policy/controller details, Data safety, audience/native-library and AdMob account approval checks remain separate work. No Google Play upload or live advertising is performed by this repair.
