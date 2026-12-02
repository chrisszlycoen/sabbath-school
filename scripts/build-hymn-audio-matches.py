"""Build tune links from the supplied 500-song PDF; never copy or translate lyrics."""
import argparse
import hashlib
import json
import re
import subprocess
import unicodedata
from pathlib import Path


def normalized(value):
    return re.sub(r"[^A-Z0-9]", "", unicodedata.normalize("NFKD", value).upper())


# These printed SDAH numbers contradict the printed English heading and composer.
# Keep the correction explicit so a future import cannot silently undo it.
CORRECTIONS = {
    52: (258, 334, "COME, THOU FOUNT", "Nettleton"),
    143: (69, 64, "LORD, DISMISS US", "Sicilian"),
    161: (453, 456, "I HAVE A FRIEND SO PRECIOUS", "Hubert P. Main"),
    197: (218, 208, "THERE WILL BE NO DARK VALLEY", "Sankey"),
}


def build(pdf, english_file):
    text = subprocess.check_output(
        ["rtk", "proxy", "pdftotext", "-layout", str(pdf), "-"], text=True
    )
    pages = text.split("\f")
    english = json.loads(english_file.read_text())[:695]
    assert [h["id"] for h in english] == list(range(1, 696))
    lookup = {}
    for hymn in english:
        first = next(v["text"].split("\n")[0] for v in hymn["verses"] if v["id"] >= 0)
        for name in [hymn["name"], first]:
            lookup.setdefault(normalized(name), set()).add(hymn["id"])
    matches, seen, unmatched = [], set(), []
    for page, content in enumerate(pages, 1):
        if not 10 <= page <= 550:
            continue
        lines = [line for line in content.splitlines() if line.strip()]
        header = re.match(r"^\s*(\d{1,3})\s+(.+)$", lines[0]) if lines else None
        if not header or not 1 <= int(header[1]) <= 500:
            continue
        number = int(header[1])
        assert number not in seen, f"Duplicate hymn {number}"
        seen.add(number)
        metadata = "\n".join(lines[:12])
        refs = {int(n) for n in re.findall(r"\bSDAH\s+(\d+)", metadata)}
        assert len(refs) <= 1, f"Ambiguous SDAH reference: {number}"
        titles = []
        for raw in lines[1:8]:
            for part in re.split(r"\s{2,}", raw.strip()):
                part = re.sub(r"^(?:SDAH|AH|CS|CH|HL|SP|GH|SSS)\s+\d+\s*", "", part).strip()
                if (len(re.sub(r"[^A-Z]", "", part)) >= 7 and part == part.upper()
                        and not re.match(r"^(SDAH|AH|CS|CH|HL|SP|GH|SSS)\b", part)):
                    titles.append(part)
        if number in CORRECTIONS:
            printed, target, cue, composer = CORRECTIONS[number]
            assert refs == {printed} and cue in metadata and composer in metadata
            basis = "printed-heading-and-tune-correction"
        elif refs:
            target = next(iter(refs))
            basis = "printed-sdah"
        else:
            candidates = set()
            for title in titles:
                key = normalized(title)
                candidates.update(lookup.get(key, set()))
            if len(candidates) != 1:
                unmatched.append(number)
                continue
            target = next(iter(candidates))
            basis = "unique-printed-english-heading"
        assert 1 <= target <= 695
        row = {"kinyarwanda": number, "english": target, "page": page, "basis": basis,
               "englishTitle": english[target - 1]["name"]}
        if number in CORRECTIONS:
            row["printedSdah"] = CORRECTIONS[number][0]
            row["printedHeading"] = CORRECTIONS[number][2]
            row["printedTuneOrComposer"] = CORRECTIONS[number][3]
        matches.append(row)
    assert seen == set(range(1, 501)), "The complete 500-song source is required"
    return {
        "source": {"title": "Indirimbo zo Guhimbaza Imana - 500 hymns", "pageCount": 560,
                   "sha256": hashlib.sha256(pdf.read_bytes()).hexdigest(),
                   "englishSha256": hashlib.sha256(english_file.read_bytes()).hexdigest()},
        "matches": sorted(matches, key=lambda row: row["kinyarwanda"]),
        "unmatched": unmatched,
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pdf", type=Path, required=True)
    parser.add_argument("--english", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=Path("mobile/assets/data/hymn_audio_matches.json"))
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    result = build(args.pdf, args.english)
    if args.check:
        assert json.loads(args.output.read_text()) == result, "Saved tune links differ from their sources"
    else:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n")
    print(f"{len(result['matches'])} source-backed tune links; {len(result['unmatched'])} hymns without an unambiguous recording match.")
