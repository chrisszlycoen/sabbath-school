# English sections and variant choruses

The mobile English hymnal offers separate Hymns (1–695) and Responsive Readings
(696–920) sections. Search and pagination are scoped to the selected section.
Changing sections cancels a pending search, clears it, and starts at page one.
Reader swipes and previous/next controls stop at each section's ends. Original
numbers, collection IDs, bookmarks and history links are preserved. Responsive
readings use reading labels and do not acquire song playback controls.

The reading API accepts optional `section=hymns|readings` for `resource=hymns`.
Numeric searches are combined with the section range, so a number cannot bypass
it. Requests without the parameter retain the full legacy list. Other collections
keep their existing behaviour. This requires the compatible backend update and
a new mobile app build; it is not an audio-content-only update.

## Chorus audit — 3 December 2026

All 500 Kinyarwanda songs, 695 English songs and 225 English responsive readings
were audited from the hosted stanza order: 1,420 entries and 5,987 source blocks.
The private audit export contains published hymn content only and stays outside
Git. No supplied lyrics are added to source control by this change.

| Collection / number | Correction |
| --- | --- |
| Kinyarwanda 51 | The printed `1, 2,3:` chorus follows verses 1–3; `4:` follows verse 4. |
| Kinyarwanda 354 | The printed `Ibice 1, 2, 3:` chorus follows verses 1–3; `Igice 4:` follows verse 4. |
| Kinyarwanda 239 | The first refrain repeats through verse 4; the final variant begins at verse 5, where it is printed. |
| English 593 | The supplied six blocks alternate verse/refrain. Negative source IDs incorrectly labelled the first three as choruses. Presentation labels are corrected; the six blocks retain their source order. |

The old player appended every chorus after every verse. The corrected player
honours explicit verse lists/ranges and the location where a refrain variant
begins. One shared chorus still follows each verse. Unclear arrangements retain
their printed order instead of receiving a guessed repetition. Normal reading
and presentation use the same English 593 block labels.

The full audit verifies the expected source-block order for all four corrections,
finds no sequence changes in the other 1,416 entries, and confirms that every
original block is preserved without changing its text.

Run against a private JSONL export of `{collection, number, title, stanzas}`:

```sh
rtk dart run tool/audit_hymn_slides.dart /path/to/private-hymn-audit.jsonl
```

Run from `mobile`. Regression tests cover the two printed scope formats, range
notation, a final-only variant, alternating distinct refrains, English 593's
imported labels, ambiguous source order, shared refrains, and readings.
