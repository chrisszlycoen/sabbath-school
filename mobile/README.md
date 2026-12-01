# RCA SDA mobile

Native Flutter Android/iOS/web source for the Rwanda-first RCA SDA reader. Android is the built and tested target for this release. iOS requires macOS/Xcode and Apple signing before distribution.

Five primary destinations cover Home, Bible, Hymnal, Study and Library. The app includes Kinyarwanda by default, English, French and Kiswahili; 48-pixel controls; scalable reading text; serif/sans reading options; light, sepia and dark appearances; on-device bookmarks, notes, reading history and completed days. New reading content needs an internet connection. Published Bible, hymn and lesson wording is not translated by the app.

The four JSON catalogues are exported from the shared website catalogue. From the repository root, run `node scripts/export-mobile-locales.cjs` whenever UI copy changes. Non-English translations are editorial drafts pending native-speaker and church terminology review.

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=https://api.diamondhardware.co/rcasda
```

The API base supports an HTTPS path prefix. Release builds connect directly to the configured VPS. An optional `ALLOW_BACKEND_OVERRIDE=true` build flag enables a server-address setting for development/review; distributed builds leave it disabled.

## Reader update 1.2.1

Bible navigation opens one readable edition in the app language directly, with
KJV preferred for English, the complete supplied Bibiliya Yera for Kinyarwanda,
and the supplied French and Kiswahili editions for their languages. Lessons,
saved passages and reading plans use the same choice. Foreign-language and old
saved edition choices cannot override it. Bible names hide XML, JSON and PDF
format labels. Both hymn collections remain available in every app language.

The supplied 500-song book provides 224 clear links to existing English hymn
recordings; unresolved tunes remain without audio. See the [matching rules and
source references](../docs/hymn-audio-matches.md). The shared player offers 0.5×,
0.75×, 1×, 1.25×, 1.5× and 2× speeds, applies the selected speed when audio loads,
and remembers the preference across songs and app restarts.

The source/copyright notice appears once, after the first app launch (or the
first update introducing the notice). Detailed attribution stays in Settings;
repeated source cards are removed from Bible and hymn reading screens. The
publisher's Sabbath School memory verse is bold in all four languages,
including ICYOKWIBUKWA, without changing verse wording or Scripture links.

Validation: 83 Flutter tests passed and Flutter analysis was clean. The tests
cover automatic edition selection, KJV priority, format labels, language changes,
saved passages/plans, source-backed recording URLs, speed persistence, one-time
notices and rendered memory-verse weight. Live requests to the existing VPS
returned HTTP 403 from the development environment, so live playback remains a
device-testing item. The update uses the existing recording endpoint and does
not require a server deployment.

Android application ID: `rw.rcasda.app`. Release signing is read from the ignored `android/key.properties`. The private keystore and passwords must be preserved outside Git. An unsigned release must not be distributed. This installation keeps the signing key in the owner's private `~/.local/share/rcasda` directory.

The generated APKs are under `build/app/outputs/flutter-apk`. `arm64-v8a` suits most current phones, `armeabi-v7a` supports older 32-bit ARM phones, and `x86_64` is for the Genymotion Pixel 9 emulator. Build output and signing files are excluded from version control.

Personal bookmarks, notes and progress are local to this device. Account synchronisation and offline Bible or lesson downloads are not implemented. Reading content comes from the VPS and published providers.

## Appearance, tablet layout and storage

The home screen uses the existing burgundy and warm paper palette, a small illustrated dove,
and a Sabbath sunset landscape. Dark mode uses separate plum surfaces with no card or input
outlines at rest; focused inputs retain a visible focus border. Phone navigation stays along
the bottom. At 840 logical pixels the app uses a side navigation rail and the full available
width, with a two-column home layout when there is enough room. Publication cards spread
into two or three columns, adapting to text size. Tabs retain their state when switching
or rotating. The dove has one brief arrival animation; tab transitions fade in and respect
the device's reduced-motion preference. Hidden tabs do not run animations.

Reading history stores at most 40 recent locations and expires each entry 48 hours after
the last visit. Expiry is applied on startup, new visits, return from the background, and
while the app stays open. Existing history without a reliable timestamp is cleared once
because its age cannot be established. Settings and Library both offer a clear-history
control. Saved bookmarks, personal notes, completed plan days, book positions and settings
are preserved. The catalogue cache lasts five minutes in memory; Bible text, hymn recordings
and book files are not downloaded into persistent local storage by this release.

`flutter test` includes history migration and exact expiry boundaries, foreground/background
expiry, dark-mode text contrast, town selection, reduced motion, and layouts in all four
languages at phone/tablet sizes with large text. Optional design review captures can be
generated with `flutter test --dart-define=CAPTURE_UI=true test/experience_test.dart` on Linux;
these use test fixtures and local fonts and write images to `/tmp/rcasda-ui-review`.
They are separate from live backend checks and native-device testing.

The Bible catalogue uses complete editions stored on the VPS, including the supplied Kinyarwanda XML Bible and English, French and Kiswahili JSON Bibles. Rufumbira is removed. Lesson Scripture links open the native Bible reader and prefer these hosted editions. A previously saved Rufumbira choice falls back to the complete Kinyarwanda Bible.

The supplied Kinyarwanda hymnal contains 500 numbered hymns. The English hymnal contains 695 hymns and 225 responsive readings. Hymns 1–695 have instrumental recordings streamed from the VPS, with play/pause, seeking and retry controls. Recordings are loaded only after Play and playback stops when the reader closes or the app leaves the foreground. The supplied 13 books are prepared separately from application source using `scripts/prepare-publications.py`; text pages support adjustable type and search, while scanned pages preserve the original page and support zoom. Readers can jump to a page and resume their saved place. Source PDFs and generated publication files are excluded from Git. The public-domain hymn collection is hidden from the catalogue. Some Kinyarwanda lesson days remain unpublished; Study selects an available day and offers other lessons without substituting English.

Backend status, 1 December 2026: version 1.2 is active on the VPS. The complete Bibles, both hymnals, 695 recordings and all 13 supplied books passed public API checks. Every prepared book page and required image passed the server file verifier.

After adding Flutter web plugins, build from a clean web build directory or change a release define so the generated plugin registry is regenerated. Verify that `web_plugin_registrant.dart` contains `JustAudioPlugin.registerWith`; a cached registry can otherwise show lyrics while audio raises a missing-plugin error.

The backend deployment and public API are described in [VPS backend](../docs/vps-backend.md).
