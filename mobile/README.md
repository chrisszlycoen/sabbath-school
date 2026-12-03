# SabbathLight mobile

Native Flutter Android/iOS/web source for SabbathLight. Android is the built and tested target for this release. iOS requires macOS/Xcode and Apple signing before distribution.

## Notebook update (1.5.0)

Home opens a dedicated notebook with searchable cards and horizontal pages. Large
device text switches to one wider card per row. The editor has spacious writing
areas, named heading colors with a live preview, a bold switch, and one clear Save
button. Titles are optional; untitled notes display their creation date. Existing
notes and bookmarks keep their original on-device storage keys.

Bible lookup separates a single passage from a group of passages. Readers can
search ranges together and choose whether to save one passage or the whole group
as notebook headings. Saving opens the note editor for an optional title and notes.

Sabbath greetings retain the selected app font and gentle entrance animation.
Photographs cover the full greeting background and replace the sunset countdown
only during Sabbath. Pixabay requests and the API key stay on the reading server;
bundled scenery remains available if a photograph cannot load.

Validation: 190 Flutter tests pass, including the notebook editor, persisted colors,
search and pagination, grouped passage saving, and all four languages on narrow
phones with enlarged text. Flutter analysis is clean. Rendered phone previews were
reviewed; physical-device testing requires a connected Android device.

Five primary destinations cover Home, Bible, Hymnal, Study and Library. The app includes Kinyarwanda by default, English, French and Kiswahili; 48-pixel controls; scalable reading text; serif/sans reading options; light, sepia and dark appearances; on-device bookmarks, notes, reading history and completed days. New reading content needs an internet connection. Published Bible, hymn and lesson wording is not translated by the app.

Help & support is available from the toolbar's help icon and from Settings.
The Help page offers labelled email and WhatsApp contact buttons, keeping the
address and telephone number out of visible text and accessibility labels.
Email opens a draft with a SabbathLight support subject; WhatsApp opens the
contact conversation. Users complete and send their message in the chosen app.
If a device cannot open a contact option, a short retry message appears.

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

The home screen uses the supplied family-worship photo and white dove, with a photo fade
and text colors that follow light, sepia and dark appearances. Light mode uses clear white
cards over a pale neutral background; sepia retains warm paper. Image provenance and the
dove extraction prompt are in [visual assets](../docs/mobile-visual-assets.md).
Dark mode uses separate plum surfaces with no card or input
outlines at rest; focused inputs retain a visible focus border. Phone navigation stays along
the bottom. At 700 logical pixels the app uses a side navigation rail and the full available
width, with a two-column home layout when there is enough room. Publication text uses the available width on tablets. The photo tint and fade remain translucent in every appearance. Publication cards spread
into two or three columns, adapting to text size. Tabs retain their state when switching
or rotating. The dove has one brief arrival animation; tab transitions fade in and respect
the device's reduced-motion preference. Main sections, lesson cards, song changes,
and hymn presentation slides move with the finger and fade gently during swipes.
Visited main sections keep their state; hidden sections do not run animations.
The library keeps its book catalogue loaded when it scrolls out of view and restores
its scroll position on return.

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

Lesson references recognize the abbreviated French and Kiswahili book names used by the
publisher, including numbered books, nonbreaking spaces and spaced verse ranges. A list
of passages offers a choice inside the app. Ordinary source links are shown as plain text in lessons. Regression tests tap the rendered lesson text through to the selected Bible
edition, book, chapter and verse range. On 2 December 2026, all 75 Scripture anchors in the
current French and Kiswahili week (2026-04, lesson 10) were recognized; one ordinary source
link was identified separately. These checks do not independently verify the publisher's references.

The supplied Kinyarwanda hymnal contains 500 numbered hymns. The English hymnal contains 695 hymns and 225 responsive readings. Hymns 1–695 have instrumental recordings streamed from the VPS, with play/pause, seeking, playback speed and retry controls. Recordings are loaded only after Play and playback stops when the reader closes or the app leaves the foreground. The supplied 13 books are prepared separately from application source using `scripts/prepare-publications.py`; text pages support adjustable type and search, while scanned pages preserve the original page and support zoom. Readers can jump to a page and resume their saved place. Source PDFs and generated publication files are excluded from Git. The public-domain hymn collection is hidden from the catalogue. Some Kinyarwanda lesson days remain unpublished; Study selects an available day and offers other lessons without substituting English.

Backend status, 1 December 2026: version 1.2 is active on the VPS. The complete Bibles, both hymnals, 695 recordings and all 13 supplied books passed public API checks. Every prepared book page and required image passed the server file verifier.

After adding Flutter web plugins, build from a clean web build directory or change a release define so the generated plugin registry is regenerated. Verify that `web_plugin_registrant.dart` contains `JustAudioPlugin.registerWith`; a cached registry can otherwise show lyrics while audio raises a missing-plugin error.

The backend deployment and public API are described in [VPS backend](../docs/vps-backend.md).

## Reading and sharing (1.3)

Home uses a compact photo banner. Bible and hymn readers show clean edition names;
import hashes and source-status panels are kept out of reading pages. Settings retains
source information. Lessons use a single horizontal day selector and short guided
sections, with highlighted publisher questions, a continuous-reading option and personal
notes. Inside Story is requested from the publisher in the selected language only;
unpublished translations display the existing availability message.

A hymn reader owns its audio session, so scrolling and opening/closing presentation do
not dispose playback. Play opens presentation, which alternates each published stanza
with its italic refrain. Slides advance by swiping or arrows; recordings do not include
reliable stanza timestamps, so slides are manually controlled. Normal reading supports
previous/next song swipes. Closing the reader or leaving the foreground stops playback.

Bible verse actions and the daily verse open the same sharing composer. It supports
three generated backgrounds, solid colors, a gallery photo, light/dark text, square and
9:16 story images, and plain text. PNG exports are 1080×1080 or 1080×1920, preserving
the full selected text. Sharing opens the native device sheet; destination apps and
story/message options depend on what the device has installed and those apps support.
The app does not send messages automatically. Gallery access is initiated by the user.

Kinyarwanda recording matches are preserved from the earlier audio feature: 224
hymns reuse their source-backed English instrumentals (for example, Kinyarwanda
100 uses English 499). The other 276 have no confirmed match in the existing
recording catalogue. Matching references and four corrected printed numbers are
documented in [hymn audio matches](../docs/hymn-audio-matches.md). The speed choice
persists across songs and both collections.

The Bible tab opens the books of one complete edition in the current app language
(Kinyarwanda, English, French or Kiswahili). It no longer presents an edition list
or a second language selector. Missing content offers a retry without silently
changing language. Focus reading supports left/right section swipes; continuous
reading retains text selection. The hero uses a clear-to-opaque theme-colored fog
over the same photograph, so no separate solid panel edge covers the image.

App-wide font preferences and the sharing editor’s independent font picker offer
Classic, Modern, Handwritten, Typewriter and Poppins styles, bundled for offline use.
The supplied Cool Jazz font is also bundled for offline use on every device.
See [font sources and behavior](../docs/mobile-fonts.md).
