import { parseReference, type BookSummary } from "./bible";

/** Expand the catalogue's chapter ranges without omitting later chapters. */
export function planPassages(label: string, books: BookSummary[]) {
  const range = label.match(/^(.*?)\s+(\d{1,3})\s*[-–]\s*(\d{1,3})$/);
  if (!range) {
    const reference = parseReference(label, books);
    return [{ label, ...reference }];
  }
  const first = parseReference(`${range[1]} ${range[2]}`, books);
  const last = parseReference(`${range[1]} ${range[3]}`, books);
  if (!first || !last || first.bookId !== last.bookId || last.chapter < first.chapter) return [{ label }];
  return Array.from({ length: last.chapter - first.chapter + 1 }, (_, index) => ({
    label: `${first.bookName} ${first.chapter + index}`,
    ...first,
    chapter: first.chapter + index,
  }));
}
