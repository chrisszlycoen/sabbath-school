# Multilingual study delivery — 4 December 2026

Release integration on `codex/android-release-1-6-0`, based on the latest 1.5.3 source (`9022f02`). No deployment, Google Play upload, database migration, production advertising or remote content publication was performed. Server work is paused following the user's concern about the unrelated Diamond Hardware service. The read-only SSH connection timed out before login.

## Delivered behavior

- Books follow the selected app language. Hymns use English for English/French and Kinyarwanda for Kinyarwanda/Kiswahili. Existing saved editions remain accessible from saved items; language changes do not delete them.
- Persistent grid/list library, default grid, responsive covers, author/collection/language filters, complete titles on details, saved page progress and adjustable line spacing. Authorized covers use the edition's extracted cover. Pending editions show a neutral book icon.
- Text reader with page/chapter navigation, search, bookmarks, scripture links and source-aware selection. No original PDF/page reading option. Unusable text shows a preparation message.
- “Summarise lesson” generates a separate labelled study aid for the selected day's published lesson. The original lesson stays intact. Kinyarwanda “Amakuru y’ahandi” retrieves the matching English Inside Story and translates the whole story through Groq. Errors offer retry without displaying an English fallback.
- Four-language scripture aliases, ranges, disjoint groups and cross-chapter previews. Every requested passage is resolved; missing middle verses fail rather than silently returning a partial passage. Full chapter navigation preserves the reading route beneath it.
- Copy, highlight, text sharing and new/existing notebook selection. Bible selections can span verse widgets. Saving retains the full quotation, edition, language, book, chapter and range. Book selections retain edition, source hash, chapter and page. Lesson selections retain day/story selection and source URL. Notebook editing preserves source metadata and offers “Open source passage”. Disable Focus mode in lessons to select text; Focus mode retains section-swipe navigation.
- Compact privacy information in Settings. Google ads remain disabled; only test identifiers are present.

## Bugs addressed

1. The local key form's no-referrer policy produced a rejected form origin; browser preconnects could also occupy its single-thread server. The setup now uses same-origin referrers and a threaded loopback server, and offers a native password popup. A lock makes saving one-use. The supplied key was saved with owner-only file access and verified with Groq; it was not printed or embedded in Flutter.
2. Reference handling previously rejected manual cross-chapter ranges and required choosing one reference from a group. The preview now resolves the complete group.
3. Independent Bible selection regions prevented continuous selection across verses. One chapter selection region fixes that. Partial first-verse selections are matched against the displayed text; repeated ambiguous fragments retain a chapter location rather than inventing a range.
4. Notebook editor blocks discarded source metadata. They now retain it through editing and reopening.
5. The current Google ads Android dependency uses Kotlin 2.3 metadata. Android Kotlin configuration was updated with the typed compiler-options DSL; see validation below for build status.

## Publications and exact-edition limitations

`content/publications/editions.json` registers 36 editions: English 9, French 9, Kinyarwanda 13, Kiswahili 5. The nine requested Ellen White works have shared master IDs across language editions. Matching a work does not prove identical wording, chapter/page pagination, completeness or translation. The condensed Kiswahili Great Controversy is a separate edition.

The 23 downloaded PDFs remain in `/home/code888/Documents/Adventist/{English,French,Swahili}` and were copied into ignored `content/cache/staged-editions`. Their hashes were checked. Embedded text and original cover images were extracted privately from 10,329 PDF pages. 106 low-text pages require inspection; blank covers/legal pages may be among them. No missing religious text was generated. All staged books have `textValidated: false`.

| Requested work | English / French | Kiswahili downloaded |
| --- | --- | --- |
| Prophets and Kings | Both | No usable complete source confirmed |
| Patriarchs and Prophets | Both | Not obtained |
| Last Day Events | Both | Not obtained |
| Acts of the Apostles | Both | Matendo ya Mitume |
| Great Controversy | Both | Ushindi wa Upendo wa Mungu; separate condensed Vita Kuu |
| Steps to Christ | Both | Hatua Za Ukamilifu Katika Kristo |
| Education | Both | Not obtained |
| Messages to Young People | Both | Not obtained |
| Desire of Ages | Both | Tumaini la Vizazi Vyote |

The 13 existing Kinyarwanda records identify nine corresponding Ellen White works and four additional resources: A. L. Hands's *Danyeli n’Ibyahishuwe*, Uriah Smith's *Ubusobanuro bwa Daniyeli n’Ibyahishuwe*, *Ibyo Abadiventiste b’Umunsi wa Karindwi Bizera*, and *Iminsi Icumi y’Amasengesho · 2025*. The two Daniel works are distinct. Their original PDFs were unavailable locally, so title-page verification and OCR of existing scanned editions remain incomplete. Their existing metadata is preserved without claiming a fresh title-page audit.

## Rights findings and further sources

The downloaded modern EGW files grant personal use; free download does not establish app redistribution, translation, illustration or cover permissions. All 36 registered editions remain pending. The API denies book text, search and covers unless a permission/public-domain record permits app distribution, references HTTPS evidence, matches the exact PDF hash, and the prepared book's text has been validated. Covers have an additional permission gate. Existing Kinyarwanda editions also need evidence; deploying this change will block their unverified in-app text. Saved items are preserved, but cannot bypass a rights gate.

- [White Estate legal notice](https://whiteestate.org/legal-notice/) and [electronic publication licence](https://whiteestate.org/legal-notice/eula/) are the relevant starting points for the downloaded EGW editions. Ministry mirrors are not independently proof of permission from the underlying rights holder. A ministry PDF's sharing statement was recorded, but commercial app/cover authority remains unresolved.
- [Project Gutenberg's Ellen White catalogue](https://www.gutenberg.org/ebooks/author/31602) identifies English *Education* [62102](https://www.gutenberg.org/ebooks/62102), *Great Controversy* [25833](https://www.gutenberg.org/ebooks/25833), and *Patriarchs and Prophets* [79498](https://www.gutenberg.org/ebooks/79498). Gutenberg describes these editions as public domain in the USA. They are promising separate source editions, not a licence for the modern EGW PDFs. Territorial status, Gutenberg licence/trademark terms, exact source text, covers and page mapping must be reviewed before substituting them.
- [Library of Congress's Uriah Smith record](https://www.loc.gov/item/45034000/) identifies an 1897 English *Daniel and the Revelation*. Its selected digitized books collection has a [public-domain reuse statement](https://www.loc.gov/collections/selected-digitized-books/about-this-collection/rights-and-access/). This is a candidate for a separate English edition; it does not authorize a modern Kinyarwanda translation or A. L. Hands's different work.
- The [official Ten Days of Prayer 2025 archive](https://www.tendaysofprayer.org/2025) supplies English and French download packages for *But When You Pray…*, January 8–18, 2025. These additional packages were identified, not imported or licensed for app advertising. No English/French *Seventh-day Adventists Believe* edition with established app redistribution permission was obtained.
- [Copyright Office guidance on new versions](https://www.copyright.gov/circs/circ14.pdf) explains why new material and translations require a separate assessment. Publisher permission for AI translation of Inside Story and sending published text to Groq must also be established before public release.

For each book, review the private `book.json`, compare paragraphs/headings with the exact PDF, OCR only image-only pages with an appropriate language model, and proofread. Record permission and cover scope against its hash, set `textValidated` only after review, then copy only approved prepared text and approved cover into the read-only publications mount. Do not deploy private source PDFs or the entire staging folder. No OCR or text approval was fabricated in this delivery.

## Groq operation

`GROQ_API_KEY` is private in ignored `.env.local` (mode 0600). It is configured locally, not on the VPS. Reopen setup with `python3 scripts/setup-groq.py --popup`; the browser variant prints a one-use loopback link. Never paste a key in chat or a mobile settings screen.

Default: [`openai/gpt-oss-120b`](https://console.groq.com/docs/model/openai/gpt-oss-120b), configurable with `GROQ_MODEL`. `STUDY_AI_DISABLED=true` stops new AI responses. Source text is limited to published selections resolved by the server; clients cannot submit arbitrary prompts or notebook text. Input is never truncated. Translation output must preserve paragraph count and numeric facts; this catches some omissions, not mistranslations. Responses are schema-validated and HTML-escaped. Native Kinyarwanda editorial review is still required.

The process coalesces matching work, caches successful output for 24 hours, permits three concurrent generations and defaults to 100 uncached generations per UTC day. `GROQ_DAILY_GENERATIONS` can reduce the limit (hard maximum 1,000). This is a per-process guard, not a durable shared billing limit: restarts reset it. Before exposure, set Groq project spend/rate limits and a shared per-client/overall ingress quota, especially with multiple replicas. No provider error bodies or credentials are logged by the new code.

The VPS Compose configuration accepts the key/model privately, and the ingress script includes `/api/study/v1` plus `/api/ads/config` with a 90-second read timeout. It was edited, not executed. Provision the VPS credential without copying all local environment settings, deploy the backend before the app, and verify unavailable source lessons return an explicit error. No database changes are required.

## Validation

- Flutter analysis passed; the integrated release suite passed all 227 tests, including multilingual navigation, complete ranges, notebook source persistence, legacy bookmarks following the active Bible language, language rules, layout persistence and advertising gates.
- Backend lint, TypeScript and optimized Next.js production build passed.
- All six backend test files passed: mobile API, study/rights, Sabbath backgrounds, notebooks, hymn sections and hymn recordings. Study checks include omission/numeric validation, markup escaping, private configuration, caching/coalescing and provider failures.
- Real local API checks passed: catalogues returned 13/9/9/5 records for rw/en/fr/sw; an unapproved book page returned 404; ads returned disabled; Groq returned an English lesson summary and a Kinyarwanda Inside Story. The latter passed the complete-paragraph/numeric checks and uses the requested “Amakuru y’ahandi” title. This is an integration test, not native-language editorial approval.
- Android device/emulator testing remains blocked: no physical Android device was connected, and the Pixel emulator reported insufficient disk space. Do not claim an emulator/device pass.
- Signing credentials and source PDFs are excluded from Git. A tracked-file credential scan found documentation password placeholders, not live credentials. The new key remains ignored. Generated build output is not part of the commits.

## Android test candidate

Signed arm64 Android test candidate built successfully: version 1.6.0, versionCode 4012 (greater than the previous arm64 release's 4011), application ID `rw.rcasda.app`, minimum Android API 24 and target API 36. Its signing certificate matches the previous release. Advertising ID and Android advertising-services permissions are absent from the final APK. This candidate has not been installed on a device or published.

The live SabbathLight API still lacks the new study and advertising configuration endpoints. The downloaded book editions remain blocked by rights and text-validation gates. Consequently, the APK is a test candidate, not a completed public release. Updating only the separate SabbathLight service must be explicitly scoped with the user before server work resumes; no change to the Diamond Hardware application is intended or authorized by this release work.

## Release decisions still required

Publication/translation/cover permissions and text review, native-language editorial approval, a public privacy-policy URL and controller contact/retention details, current Play Data safety/AI-content assessment, native-library compatibility checks, physical device verification and a separate AdMob review remain open. Advertising preparation is detailed in `admob-preparation.md`. Neither this work nor a free-download source guarantees Google Play or AdMob approval.

## Main changed files

Backend: `app/api/study/v1/route.ts`, `lib/groq-study.ts`, `lib/adventech.ts`, `app/api/library/v1/route.ts`, `lib/publication-rights.ts`, `content/publications/editions.json`, `app/api/ads/config/route.ts`. Preparation/deployment: `scripts/setup-groq.py`, `scripts/stage-publication-editions.py`, `ops/vps/compose.yaml`, `ops/vps/publish-api.py`, `.dockerignore`, `tsconfig.json`.

Flutter: study/publication/Bible/hymn/settings/notebook screens, `reading_selection.dart`, `scripture_preview.dart`, `scripture_passages.dart`, `scripture_reference.dart`, `study_supplements.dart`, `app_state.dart`, `api_client.dart`, `ad_policy.dart`, `ads_controller.dart`, `policy_banner.dart`, `privacy.dart`, Android/iOS ads configuration and dependency lockfile. Four language assets and relevant backend/Flutter tests were updated. Existing unrelated working changes were preserved.
