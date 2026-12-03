export type HymnalSection = 'hymns' | 'readings';

/** Keep the supplied book's numbering and existing collection identifiers. */
export function hymnSectionRange(collection: string, section?: HymnalSection) {
  if (collection !== 'sda-hymnal-en' || !section) return undefined;
  return section === 'readings' ? { gte: 696, lte: 920 } : { gte: 1, lte: 695 };
}
