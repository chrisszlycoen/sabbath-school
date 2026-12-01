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

Android application ID: `rw.rcasda.app`. Release signing is read from the ignored `android/key.properties`. The private keystore and passwords must be preserved outside Git. An unsigned release must not be distributed. This installation keeps the signing key in the owner's private `~/.local/share/rcasda` directory.

The generated APKs are under `build/app/outputs/flutter-apk`. `arm64-v8a` suits most current phones, `armeabi-v7a` supports older 32-bit ARM phones, and `x86_64` is for the Genymotion Pixel 9 emulator. Build output and signing files are excluded from version control.

Personal bookmarks, notes and progress are local to this device. Account synchronisation and offline Bible or lesson downloads are not implemented. Reading content comes from the VPS and published providers.

The Bible catalogue uses complete editions stored on the VPS, including the supplied Kinyarwanda XML Bible and English, French and Kiswahili JSON Bibles. Rufumbira is removed. Lesson Scripture links open the native Bible reader and prefer these hosted editions. A previously saved Rufumbira choice falls back to the complete Kinyarwanda Bible.

The supplied Kinyarwanda hymnal contains 500 numbered hymns. The English hymnal contains 695 hymns and 225 responsive readings. Hymns 1–695 have instrumental recordings streamed from the VPS, with play/pause, seeking and retry controls. Recordings are loaded only after Play and playback stops when the reader closes or the app leaves the foreground. The supplied 13 books are prepared separately from application source using `scripts/prepare-publications.py`; text pages support adjustable type and search, while scanned pages preserve the original page and support zoom. Readers can jump to a page and resume their saved place. Source PDFs and generated publication files are excluded from Git. The public-domain hymn collection is hidden from the catalogue. Some Kinyarwanda lesson days remain unpublished; Study selects an available day and offers other lessons without substituting English.

Backend status, 1 December 2026: version 1.2 is active on the VPS. The complete Bibles, both hymnals, 695 recordings and all 13 supplied books passed public API checks. Every prepared book page and required image passed the server file verifier.

After adding Flutter web plugins, build from a clean web build directory or change a release define so the generated plugin registry is regenerated. Verify that `web_plugin_registrant.dart` contains `JustAudioPlugin.registerWith`; a cached registry can otherwise show lyrics while audio raises a missing-plugin error.

The backend deployment and public API are described in [VPS backend](../docs/vps-backend.md).
