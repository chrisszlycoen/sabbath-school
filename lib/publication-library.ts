import { readFile, access } from "node:fs/promises";
import path from "node:path";
import { canDistributeCover, canDistributePublication } from "./publication-rights";
import { publicationContents } from "./publication-contents";
import { layoutPublication } from "./publication-page-layout";

type Edition = Parameters<typeof canDistributePublication>[0] & {
  id: string; sourceSha256: string; pageCount: number; languageCode: string;
};
type Page = { number: number; paragraphs: string[]; image?: boolean; textStatus?: string };
type PreparedBook = { id: string; sourceSha256: string; pageCount: number;
  format?: string; textValidated?: boolean; pages: Page[]; [key: string]: unknown };

export function validatePreparedBook(edition: Edition, book: PreparedBook): boolean {
  if (book.id !== edition.id || book.sourceSha256 !== edition.sourceSha256 ||
      book.pageCount !== edition.pageCount || !Array.isArray(book.pages) || book.pages.length !== book.pageCount ||
      !book.pages.every((p, i) => p.number === i + 1 && Array.isArray(p.paragraphs) && p.paragraphs.every(t => typeof t === "string"))) {
    throw new Error("Prepared edition does not match the registered source");
  }
  // Existing supplied embedded-text editions were verified on the server before
  // 1.6.0. Migrate their original text without requiring a newly introduced flag.
  // Explicitly unvalidated new books and image-only scans remain unavailable.
  const legacyText = edition.languageCode === "rw" && book.textValidated === undefined && book.format === "text";
  return (book.textValidated === true || legacyText) && book.pages.some(p => p.paragraphs.some(t => t.trim()));
}

export class PublicationLibrary {
  private cache = new Map<string, { expires: number; book: PreparedBook; textReady: boolean; imageReady: boolean }>();
  constructor(private root: string, private editions: Edition[]) {}

  async prepared(id: string) {
    const edition = this.editions.find(e => e.id === id);
    if (!edition || !canDistributePublication(edition)) throw new Error("Edition is not authorized");
    const cached = this.cache.get(id);
    if (cached && cached.expires > Date.now()) return { edition, ...cached };
    const source = JSON.parse(await readFile(path.join(this.root, id, "book.json"), "utf8")) as PreparedBook;
    const textReady = validatePreparedBook(edition, source);
    const book = layoutPublication(source, (edition as Record<string, unknown>).contents ?? source.contents);
    const imageReady = book.format === "scan" && book.imagesValidated === true &&
      book.pages.every(p => p.image === true) && await this.imagesPresent(id, book.pageCount);
    const result = { expires: Date.now() + 60_000, book, textReady, imageReady };
    this.cache.set(id, result);
    return { edition, ...result };
  }

  private async imagesPresent(id: string, count: number) {
    try {
      for (let page = 1; page <= count; page++) await access(path.join(this.root, id, `${page}.webp`));
      return true;
    } catch { return false; }
  }

  async imagePath(id: string, page: number) {
    const { book, imageReady } = await this.prepared(id);
    if (!imageReady || page < 1 || page > book.pageCount || book.pages[page - 1].image !== true) {
      throw new Error("Original page has not been prepared");
    }
    return path.join(this.root, id, `${page}.webp`);
  }

  async coverPath(id: string) {
    const { edition } = await this.prepared(id);
    if (!canDistributeCover(edition)) throw new Error("Cover is not authorized");
    for (const filename of ["cover.webp", "1.webp"]) {
      const file = path.join(this.root, id, filename);
      try { await access(file); return file; } catch { /* Try the original cover. */ }
    }
    throw new Error("Cover has not been prepared");
  }

  async metadata(id: string) {
    const { edition, book, textReady, imageReady } = await this.prepared(id);
    const { pages, ...metadata } = book;
    return { ...metadata, ...edition, format: book.format, availability: textReady || imageReady ? "readable" : "preparing",
      contents: publicationContents((edition as Record<string, unknown>).contents ?? book.contents, book.pageCount),
      firstTextPage: imageReady ? 1 : pages.find(p => p.paragraphs.some(t => t.trim()))?.number ?? 1,
      coverAvailable: await this.coverPath(id).then(() => true, () => false) };
  }

  async catalog(language?: string) {
    return Promise.all(this.editions.filter(e => !language || e.languageCode === language).map(async edition => {
      try { return await this.metadata(edition.id); }
      catch { return { ...edition, availability: "preparing", coverAvailable: false }; }
    }));
  }
}
