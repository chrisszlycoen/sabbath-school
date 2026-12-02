# App and verse-sharing fonts

The app bundles five unmodified open fonts: Lora (Classic), Montserrat (Modern),
Caveat (Handwritten), Roboto Mono (Typewriter), and Poppins. Lora, Caveat, Roboto
Mono and Poppins come from the Google Fonts repository. Montserrat comes from
its upstream project at the commit identified by Google Fonts metadata. Modern
and Poppins include static regular, medium, semibold, bold and italic faces so
Android uses the correct weights. The Montserrat variable font's default axis
was Thin (100), which rendered too faintly on Android; its static faces fix that. Each font is under the SIL Open Font License 1.1. The corresponding
copyright and full license text are included beside the font and accessible from
Settings → Font licenses. `mobile/assets/fonts/sources.json` records download
URLs and SHA-256 checksums. No font request is made while using the app.

Settings → App font applies the chosen family to navigation, headings, controls,
Bible/hymn/book text and lesson HTML. The preference persists on this device.
Default preserves the earlier appearance and Literary/Clean reading preference.
Published page images retain the type in the source image.

The sharing editor has an independent Verse font picker. It initially uses the
app font (Classic when the app uses Default). The selected family is used for
verse wording in both story and square PNG exports. Text-only sharing contains
plain text; destination apps choose its typeface.

Cards lay out on a fixed 360px artboard before scaling the whole preview. Verse
text is measured with the exact exported style and reflows across the card width,
reducing its size only as needed to keep all wording. A small height allowance
avoids clipping the final line due to fractional raster rounding.

Cool Jazz is the unmodified `Cooljazz.ttf` supplied by the project owner in
`cool-jazz-2.zip`. Its embedded name is Cool jazz, Regular, version 1.800,
Build 20140509. Unlike the five open fonts above, its embedded copyright states
Samsung Electronics / Yoon Design, All Rights Reserved; the ZIP contains no
separate license. This is a user-supplied asset, not an OFL font. Its original
copyright text is retained in Settings → Font licenses and the archive and font
checksums are recorded in `sources.json`.

Cool Jazz is bundled directly, so it appears in both pickers on all platforms,
works offline, and does not require Samsung hardware or a separate installation.
French accents and the characters used in Kinyarwanda and Kiswahili are present.
