# App and verse-sharing fonts

The app bundles four unmodified variable fonts from the Google Fonts repository:
Lora (Classic), Montserrat (Modern), Caveat (Handwritten), and Roboto Mono
(Typewriter). Each font is under the SIL Open Font License 1.1. The corresponding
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
