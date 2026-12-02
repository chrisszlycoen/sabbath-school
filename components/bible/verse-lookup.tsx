"use client";
import { useCallback, useEffect, useRef, useState } from "react";
import { useI18n } from "@/lib/i18n/client";
import { parseVerseGroup, type LookupBook, type LookupReference } from "@/lib/verse-lookup";
import { SaveToNotebook } from "@/components/notebook/notebook";
import type { NotebookPassage } from "@/lib/notebook";

type Edition = { id: string; name: string; languageCode: string; verseCount: number; verificationStatus: string };
type Chapter = { verses: { number: number; text: string }[] };
export function VerseLookup({ initialEdition }: { initialEdition?: string }) {
  const { t, locale } = useI18n();
  const [editions, setEditions] = useState<Edition[]>([]), [edition, setEdition] = useState(initialEdition ?? "");
  const [books, setBooks] = useState<LookupBook[]>([]), [bookId, setBookId] = useState("");
  const [chapter, setChapter] = useState(1), [first, setFirst] = useState(1), [last, setLast] = useState(1);
  const [verses, setVerses] = useState<Chapter["verses"]>([]), [query, setQuery] = useState("");
  const [results, setResults] = useState<NotebookPassage[]>([]), [error, setError] = useState("");
  const [busy, setBusy] = useState(false), [attempt, setAttempt] = useState(0);
  const generation = useRef(0);
  const book = books.find(b => b.id === bookId);
  const read = useCallback(async function read<T>(resource: string, params: Record<string, string>, signal?: AbortSignal): Promise<T> {
    const response = await fetch(`/api/mobile/v1?${new URLSearchParams({ resource, language: locale, ...params })}`, { signal });
    if (!response.ok) throw new Error("unavailable");
    return response.json();
  }, [locale]);
  useEffect(() => {
    const controller = new AbortController();
    setError("");
    read<{ translations: Edition[] }>("catalog", {}, controller.signal).then(data => {
      const available = data.translations.filter(e => e.verseCount > 0 && e.verificationStatus !== "UNAVAILABLE");
      setEditions(available); setEdition(old => available.some(e => e.id === old) ? old : (available.find(e => e.languageCode === locale) ?? available[0])?.id ?? "");
    }).catch(() => { if (!controller.signal.aborted) setError("Some content is unavailable. Please try again shortly."); });
    return () => controller.abort();
  }, [locale, attempt, read]);
  useEffect(() => {
    generation.current++; setResults([]); setBusy(false); setBooks([]); setVerses([]);
    if (!edition) return;
    const controller = new AbortController();
    read<{ books: LookupBook[] }>("books", { translation: edition }, controller.signal).then(data => {
      setBooks(data.books); setBookId(data.books[0]?.id ?? ""); setChapter(1);
    }).catch(() => { if (!controller.signal.aborted) setError("Some content is unavailable. Please try again shortly."); });
    return () => controller.abort();
  }, [edition, locale, attempt, read]);
  useEffect(() => {
    generation.current++; setBusy(false); setVerses([]);
    if (!edition || !book) return;
    const controller = new AbortController();
    read<Chapter>("chapter", { translation: edition, book: book.id, chapter: String(chapter) }, controller.signal).then(data => {
      setVerses(data.verses); setFirst(data.verses[0]?.number ?? 1); setLast(data.verses[0]?.number ?? 1);
    }).catch(() => { if (!controller.signal.aborted) setError("Some content is unavailable. Please try again shortly."); });
    return () => controller.abort();
  }, [book, chapter, edition, locale, attempt, read]);
  useEffect(() => () => { generation.current++; }, []);
  const passage = (r: LookupReference, all: Chapter["verses"]): NotebookPassage => {
    const selected = all.filter(v => (r.first === undefined || v.number >= r.first) && (r.last === undefined || v.number <= r.last));
    if (!selected.length || (r.first !== undefined && selected[0].number !== r.first) || (r.last !== undefined && selected.at(-1)?.number !== r.last)) throw new Error("references");
    return { label: `${r.book.name} ${r.chapter}:${selected[0].number}${selected.length > 1 ? `–${selected.at(-1)!.number}` : ""}`, text: selected.map(v => `${v.number}  ${v.text}`).join("\n") };
  };
  async function search() {
    const ticket = ++generation.current; setBusy(true); setError(""); setResults([]);
    try {
      const refs = parseVerseGroup(query, books);
      const cache = new Map<string, Promise<Chapter>>();
      const found = await Promise.all(refs.map(async r => {
        const key = `${r.book.id}:${r.chapter}`;
        if (!cache.has(key)) cache.set(key, read<Chapter>("chapter", { translation: edition, book: r.book.id, chapter: String(r.chapter) }));
        return passage(r, (await cache.get(key)!).verses);
      }));
      if (ticket === generation.current) setResults(found);
    } catch (e) { if (ticket === generation.current) setError(e instanceof Error && e.message === "references" ? "Check every reference. Use a semicolon between passages." : "Some content is unavailable. Please try again shortly."); }
    finally { if (ticket === generation.current) setBusy(false); }
  }
  return <section id="verse-lookup" className="card mb-8 bg-paper p-5 sm:p-7"><h2 className="font-serif text-2xl">{t("Find verses")}</h2>
    <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
      <label>{t("Editions")}<select className="notebook-input" value={edition} onChange={e => { setEdition(e.target.value); setError(""); }}>{editions.map(e => <option key={e.id} value={e.id}>{e.name}</option>)}</select></label>
      <label>{t("Book")}<select className="notebook-input" value={bookId} onChange={e => { setBookId(e.target.value); setChapter(1); }}>{books.map(b => <option key={b.id} value={b.id}>{b.name}</option>)}</select></label>
      <label>{t("Chapter")}<select className="notebook-input" value={chapter} onChange={e => setChapter(Number(e.target.value))}>{Array.from({ length: book?.chapterCount ?? 0 }, (_, i) => <option key={i} value={i + 1}>{i + 1}</option>)}</select></label>
      <label>{t("From verse")}<select className="notebook-input" value={first} onChange={e => { const n = Number(e.target.value); setFirst(n); setLast(l => Math.max(l, n)); }}>{verses.map(v => <option key={v.number}>{v.number}</option>)}</select></label>
      <label>{t("To verse")}<select className="notebook-input" value={last} onChange={e => setLast(Number(e.target.value))}>{verses.filter(v => v.number >= first).map(v => <option key={v.number}>{v.number}</option>)}</select></label>
    </div>
    <div className="my-4 flex flex-wrap gap-3"><button className="btn btn-primary" disabled={!verses.length} onClick={() => { if (book) { setError(""); setResults([passage({ book, chapter, first, last }, verses)]); document.getElementById("lookup-results")?.scrollIntoView({ block: "nearest" }); } }}>{t("Go to a verse")}</button>
      <button className="btn btn-secondary" disabled={!verses.length} onClick={() => { if (book) setResults(r => [...r, passage({ book, chapter, first, last }, verses)]); }}>{t("Add passage to group")}</button></div>
    <form className="border-t border-rule pt-4" onSubmit={e => { e.preventDefault(); void search(); }}><label className="font-bold" htmlFor="verse-group">{t("Search verse group")}</label>
      <p className="my-2 text-sm text-muted">{t("Separate passages with a semicolon. Example: John 3:16–18; Psalms 23:1–6; Romans 8:28")}</p>
      <textarea id="verse-group" className="notebook-input" rows={2} maxLength={4000} value={query} onChange={e => setQuery(e.target.value)} />
      <button className="btn btn-primary mt-3" disabled={busy || !books.length}>{t(busy ? "Loading…" : "Search verse group")}</button>
    </form>
    {error ? <div role="alert" className="mt-3"><p>{t(error)}</p><button className="btn btn-secondary mt-2" onClick={() => { setError(""); setAttempt(a => a + 1); }}>{t("Try again")}</button></div> : null}
    <div id="lookup-results" aria-live="polite" className="mt-5 space-y-4">{results.length ? <SaveToNotebook passages={results} label="Save all to notebook" /> : null}
      {results.map((p, i) => <article key={i} className="rounded-xl border border-rule p-5"><h3 className="font-serif text-xl font-bold text-burgundy">{p.label}</h3><p className="my-4 whitespace-pre-line font-serif text-lg leading-loose">{p.text}</p><SaveToNotebook passages={[p]} /><button className="btn btn-quiet" onClick={() => setResults(r => r.filter((_, n) => n !== i))}>{t("Remove section")}</button></article>)}
    </div>
  </section>;
}
