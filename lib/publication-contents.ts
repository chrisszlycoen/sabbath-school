export type PublicationChapter = {
  title: string;
  page: number;
  level: number;
  pageLabel?: string;
  tocPage?: number;
};

/** Destinations are physical, one-based PDF pages; printed labels are display only. */
export function publicationContents(value: unknown, pageCount: number): PublicationChapter[] {
  if (!Array.isArray(value)) return [];
  const seen = new Set<string>();
  return value.flatMap((entry: unknown) => {
    if (!entry || typeof entry !== 'object') return [];
    const chapter = entry as Record<string, unknown>;
    if (typeof chapter.title !== 'string' || !Number.isInteger(chapter.page)) return [];
    const page = chapter.page as number;
    const title = chapter.title.replace(/\s*[.·…]{2,}\s*\d*\s*$/, '').replace(/\s+/g, ' ').trim();
    const key = `${page}:${title}`;
    if (!title || page < 1 || page > pageCount || seen.has(key)) return [];
    seen.add(key);
    return [{ title, page, level: Math.min(3, Math.max(0, Number.isInteger(chapter.level) ? chapter.level as number : 0)),
      ...(typeof chapter.pageLabel === 'string' ? { pageLabel: chapter.pageLabel } : {}),
      ...(Number.isInteger(chapter.tocPage) && (chapter.tocPage as number) >= 1 && (chapter.tocPage as number) <= pageCount ? { tocPage: chapter.tocPage as number } : {}),
    }];
  }).sort((a, b) => a.page - b.page);
}
