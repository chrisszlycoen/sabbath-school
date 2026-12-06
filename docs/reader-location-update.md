# SabbathLight 1.6.3 testing update

The previous book reader displayed print running titles and page numerals as
body text. Reflowed editions now separate these from the reading, render verified
chapter openings as headings, and repair a split word only when its intact
spelling occurs elsewhere in the same source. Original pagination, chapter
destinations, Scripture links, saved reading positions and scanned images remain
intact. A source audit covered 13,738 pages across 32 cached text editions; this
is a layout audit, not native-language editorial approval of every source.
Pages containing only print furniture show a neutral explanation and a next-page
button, preserving original page numbers. These pages and contents lists do not
request advertisements. Prophets and Kings physical page 16 was compared visually
against the exact registered PDF and contains only the running title and xii.
The sunset provider link is kept in Credits rather than on the home card.

Fresh installations follow the first supported phone language (`rw`, `en`, `fr`,
`sw`) and otherwise use English. An existing explicit language preference wins.
No city is assumed for a fresh installation. The existing location control opens
an offline city search, including international cities and Rwanda. Existing
saved Rwanda town identifiers remain valid. The selected city's time zone is
used for the displayed clock, calendar dates and reminders, including daylight
saving and non-hour offsets. Days without a sunset show an unavailable message.
City changes cancel old reminders before scheduling for the new city.

The bundled catalogue is derived from GeoNames cities15000 and populated places
in Rwanda: 44,483 entries. Source URLs, hashes and CC BY 4.0 attribution are in
`content/locations/sources.json`; credits and a license link appear in the app.
Searches of this catalogue happen on the device. Choosing a city sends its
identifier to the reading service; the sunset provider receives city-centre
coordinates and the time zone. No GPS permission or account is introduced.

## Release and review

Android version: **1.6.3 (6016)**, same package `rw.rcasda.app`, signing identity,
automatic sample advertisements and release advertising-ID restrictions as
6015. The separate `readerPreview` build uses `rw.rcasda.app.preview`; installing
it does not replace the Play-installed application or read its private data.
`mobile/tool/build_reader_preview.sh` builds the x86_64 emulator preview.

Upload the new AAB as a release in the existing closed-testing Alpha track.
Keep its testers and countries. The existing declarations and listing persist;
review any changed facts rather than completing all forms again. In Data safety,
approximate location now also has **App functionality** as a collection purpose
because the selected city is used to return Sabbath times. The existing SDK
collection/sharing declarations still need to reflect the shipped SDKs. The
public privacy page must match the updated source before rolling out this update.
This does not grant production access or certify publication rights.

Suggested release notes:

```text
<en-US>
Improved book headings and page layout while preserving chapter navigation.
New installations follow your phone language, with English as the fallback.
Choose a city worldwide for Sabbath times in its local time zone.
</en-US>
```

The backend change is compatible with 6015: existing clients receive cleaned
paragraphs, while 6016 also reads semantic heading blocks. Keep the current
library mounted read-only; no publication import or database migration is
required. Build a versioned candidate, verify it on an isolated loopback port,
then recreate only the app service. Preserve the existing environment, database,
cache volumes, previous image and Compose file for rollback. Include
`content/locations` in the allowlisted Docker context.

## Verification scope

Meaningful checks cover printed versus true headings, Roman page numerals,
French split words, unchanged references and scans, saved and phone language
selection, all catalogue coordinates/time zones, international date boundaries,
daylight saving, polar sunset absence, existing Rwanda identifiers, on-device
search, city selection with the keyboard open, and small-screen layouts in all
four languages. Actual device preview and final bundle validation are recorded
in the release artifacts; do not infer those from unit-test results.
