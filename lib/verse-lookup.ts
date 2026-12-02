import aliases from "./scripture-books.json";
export type LookupBook = { id: string; name: string; chapterCount: number };
export type LookupReference = { book: LookupBook; chapter: number; first?: number; last?: number };
const normalize = (s: string) => s.toLocaleLowerCase().replace(/[.\s]/g, "");
export function parseVerseGroup(input: string, books: LookupBook[]): LookupReference[] {
  const parts = input.split(/[;\n]+/).map(s => s.trim()).filter(Boolean);
  if (!parts.length || parts.length > 30) throw new Error("references");
  const result: LookupReference[] = [];
  for (const part of parts) {
    const match = part.match(/^(.+?)\s+(\d{1,3})(?:\s*:\s*(\d{1,3}(?:\s*[-–—]\s*\d{1,3})?(?:\s*,\s*\d{1,3}(?:\s*[-–—]\s*\d{1,3})?)*))?$/u);
    if (!match) throw new Error("references");
    const token = normalize(match[1]);
    const alias = Object.entries(aliases).find(([usfm, a]) => [usfm, a.id, ...a.names].some(n => normalize(n) === token));
    const book = books.find(b => normalize(b.name) === token || normalize(b.id) === token || b.id === alias?.[0] || b.id === alias?.[1].id);
    const chapter = Number(match[2]);
    if (!book || chapter < 1 || chapter > book.chapterCount) throw new Error("references");
    if (!match[3]) result.push({ book, chapter });
    else for (const range of match[3].split(",")) {
      const [first, last = first] = range.split(/[-–—]/).map(Number);
      if (first < 1 || last < first) throw new Error("references");
      result.push({ book, chapter, first, last });
    }
  }
  if (result.length > 30) throw new Error("references");
  return result;
}
