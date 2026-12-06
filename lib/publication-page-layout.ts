type Chapter = { title: string; page: number; level?: number };
type Page = { number: number; paragraphs: string[]; image?: boolean; [key: string]: unknown };
type Book = { title?: unknown; author?: unknown; format?: string; contents?: unknown; pages: Page[]; [key: string]: unknown };
export type ReadingBlock = { kind: "heading" | "paragraph"; text: string };

const numeral = "(?:[0-9]{1,4}|[ivxlcdm]{1,8})";
const key = (value: string) => value.normalize("NFC").toLocaleLowerCase().replace(/[^\p{L}\p{N}]/gu, "");
const headingKey = (value: string) => key(value.replace(
  /^(?:(?:chapter|chapitre|sura|igice(?:\s+cya)?|umutwe)\s*\d+\s*[—–.:-]?|\d+\s*[.—–:-])\s*/iu, ""));
const withoutMarker = (value: string) => value.replace(/^\s*\[\d+\]\s*/u, "").replace(/\s*\[\d+\]\s*$/u, "").trim();

/** Remove only a numbered margin header whose title is known from this book. */
function labelNumber(value: string) {
  if (/^\d+$/.test(value)) return Number(value);
  const roman: Record<string, number> = { i:1, v:5, x:10, l:50, c:100, d:500, m:1000 };
  const digits = [...value.toLowerCase()].map(char => roman[char]);
  return digits.reduce((sum, digit, index) => sum + (digit < (digits[index + 1] ?? 0) ? -digit : digit), 0);
}
function marginHeader(text: string, titles: Set<string>, maximumPage: number) {
  if (text.length > 240) return null;
  for (const pattern of [new RegExp(`^(${numeral})\\s+(.+)$`, "iu"), new RegExp(`^(.+?)\\s+(${numeral})$`, "iu")]) {
    const match = pattern.exec(text.trim());
    if (!match) continue;
    const leading = /^\d|^[ivxlcdm]+$/iu.test(match[1]);
    const label = leading ? match[1] : match[2];
    const title = leading ? match[2] : match[1];
    if (labelNumber(label) > maximumPage) continue;
    if (titles.has(key(title)) || titles.has(headingKey(title))) return { label, title };
  }
  return null;
}

/** Keep source pagination intact while removing print furniture from reflowed text. */
export function layoutPublication<T extends Book>(book: T, contents: unknown = book.contents): T {
  if (book.format === "scan") return book;
  const chapters = (Array.isArray(contents) ? contents : []).filter((entry): entry is Chapter =>
    !!entry && typeof entry.title === "string" && Number.isInteger(entry.page) && entry.page > 0)
    .sort((a, b) => a.page - b.page);
  const titles = new Set<string>();
  for (const title of [book.title, ...chapters.map(chapter => chapter.title)]) {
    if (typeof title !== "string") continue;
    titles.add(key(title)); titles.add(headingKey(title));
  }
  // A word split at a PDF line end is joined only when the intact spelling
  // occurs elsewhere in this same source. Genuine hyphenated words stay hyphenated.
  const vocabulary = new Set<string>();
  for (const page of book.pages) for (const text of page.paragraphs) {
    for (const match of text.matchAll(/\p{L}{3,}/gu)) vocabulary.add(match[0].toLocaleLowerCase());
  }
  const clean = (text: string) => text.replace(/(\p{L}{2,})-\s+(\p{Ll}{2,})/gu, (_, left: string, right: string) =>
    vocabulary.has((left + right).toLocaleLowerCase()) ? left + right : left + "-" + right)
    .replace(/[ \t]{2,}/gu, " ").trim();

  const maximumPage = Math.max(Number(book.pageCount) || 0, ...book.pages.map(page => page.number));
  return { ...book, pages: book.pages.map(page => {
    if (page.image) return page;
    const paragraphs = [...page.paragraphs];
    const blocks: ReadingBlock[] = [];
    const header = paragraphs.length ? marginHeader(paragraphs[0], titles, maximumPage) : null;
    let pageLabel: string | undefined;
    if (header) { pageLabel = header.label; paragraphs.shift(); }
    // A separate footer page number is layout, not a body paragraph. Never
    // strip numbers embedded in prose, Scripture references or footnotes.
    if (paragraphs.length && new RegExp(`^${numeral}$`, "iu").test(paragraphs.at(-1)!.trim()) && labelNumber(paragraphs.at(-1)!.trim()) <= maximumPage) {
      pageLabel ??= paragraphs.at(-1)!.trim(); paragraphs.pop();
    }
    const starts = chapters.filter(chapter => chapter.page === page.number);
    const current = chapters.filter(chapter => chapter.page <= page.number).at(-1);
    for (const text of paragraphs) {
      const opening = withoutMarker(text);
      const chapter = starts.find(chapter => key(chapter.title) === key(opening) || headingKey(chapter.title) === headingKey(opening));
      blocks.push({ kind: chapter ? "heading" : "paragraph", text: chapter ? withoutMarker(chapter.title) : clean(text) });
    }
    // Some chapter-openers put their title and printed number in one margin
    // block. Preserve the chapter as a proper heading at its verified destination.
    if (header && starts.some(chapter => headingKey(chapter.title) === headingKey(header.title)) && !blocks.some(block => block.kind === "heading")) {
      blocks.unshift({ kind: "heading", text: withoutMarker(starts.find(chapter => headingKey(chapter.title) === headingKey(header.title))!.title) });
    }
    return { ...page, paragraphs: blocks.map(block => block.text), blocks,
      ...(!blocks.length && (header || page.textStatus === "extracted") ? { layoutStatus: "no-reading-text" } : {}),
      ...(pageLabel ? { pageLabel } : {}), ...(current ? { chapterTitle: current.title } : {}) };
  }) };
}
