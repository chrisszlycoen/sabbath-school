# Shared Kinyarwanda and English hymn recordings

On 2 December 2026 the owner supplied a separate recording for Kinyarwanda hymn
**2, “Umwam’ Ageze Kw’ Irembo”**: “SDAH 119 The Coming King Is at the Door — SDA
Hymnal Philippine Edition”, credited in the supplied filename to Gwen Daffodille.
The original MP3 is 7,474,714 bytes and 186.864 seconds, with SHA-256
`8ade441352e0f6973732034c367a5f742c8977eb6962a99aa4a9b5de102097ce`.
It is attached only to Kinyarwanda hymn 2. The binary stays outside Git, alongside
the server recordings. The existing mobile player uses the hymn API's supplied
audio URL, so this addition does not require an Android rebuild.

The mobile app reuses the existing verified English instrumental recording for a
Kinyarwanda hymn only when the supplied 500-song hymnal provides a clear match.
Hymn numbers are independent across the two books. For example, Kinyarwanda hymn
1 uses English recording 368, not recording 1.

`mobile/assets/data/hymn_audio_matches.json` contains 224 links and their printed
PDF page references. All 500 source hymns were inspected by the generator; 276
have no unambiguous match in the supplied 695-song English recording catalogue.
Those hymns keep their lyrics and do not receive a guessed recording. Exact
English headings/first lines and explicit SDAH references are accepted. Fuzzy
matching and same-number assumptions are excluded. Ambiguous alternate tunes
remain unlinked.

Four printed SDAH numbers conflict with the English heading and tune/composer on
the same source page. The generator records these corrections explicitly:

- Kinyarwanda 52: printed SDAH 258; “Come, Thou Fount”, NETTLETON, uses 334.
- Kinyarwanda 143: printed SDAH 69; “Lord, Dismiss Us”, SICILIAN, uses 64.
- Kinyarwanda 161: printed SDAH 453; “I Have a Friend So Precious”, Hubert P.
  Main, uses 456 (“My Lord and I”).
- Kinyarwanda 197: printed SDAH 218; “There Will Be No Dark Valley”, Ira D.
  Sankey, uses 208.

The corresponding PDF pages (65, 164, 184 and 221) were rendered and visually
checked. The asset records hashes of both source files, the match basis and the
original misprinted number where applicable. It contains no hymn lyrics or
recordings. Original supplied files remain outside Git.

Regenerate or verify with the supplied files:

```sh
python3 scripts/build-hymn-audio-matches.py \
  --pdf /path/to/supplied-500-hymns.pdf \
  --english /path/to/supplied-english-hymns.json
```

Add `--check` to compare a fresh extraction against the committed asset. The
generator requires every hymn number 1–500 and all 695 English hymn entries.
The responsive readings numbered 696–920 do not acquire audio.

The app streams the shared `/api/hymn-audio/v1?number=...` recording; it does not
download duplicate audio files or require a backend schema change. Playback
speed is shared across both collections and persists as a small preference.
The existing recording/content attribution is available in Settings and the
one-time source notice.

These source-backed matches were restored from commit `e2eec3b` when integrating
the presentation player; the original matching work and its source hashes are preserved.
