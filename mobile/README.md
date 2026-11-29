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

The Bible catalogue adds HelloAO editions in English (BSB), French (Louis Segond) and Kiswahili (ULB). The provider's `kin_ruf` edition is explicitly labelled **Rufumbira New Testament (Uganda), 27 books**; it must never be described as the complete Rwanda Kinyarwanda Bible. Lesson Scripture links open a passage chooser and the native Bible reader. When a referenced book is absent from the selected edition, the app asks the reader to choose another published edition.

The supplied Kinyarwanda hymnal contains 500 numbered hymns. The supplied 13 books are prepared separately from application source using `scripts/prepare-publications.py`; text pages support adjustable type and search, while scanned pages preserve the original page and support zoom. Readers can jump to a page and resume their saved place. Source PDFs and generated publication files are excluded from Git. The public-domain hymn collection is hidden from the catalogue. Some Kinyarwanda lesson days remain unpublished; Study selects an available day and offers other lessons without substituting English.

Deployment status, 29 November 2026: the new APK is built, but the latest backend rollout and remaining scanned-book uploads are pending because the owner confirmed that the VPS subscription has expired. These features require that deployment before live content can be verified.

The backend deployment and public API are described in [VPS backend](../docs/vps-backend.md).
