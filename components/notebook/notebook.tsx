"use client";

import { useEffect, useState } from "react";
import { useI18n } from "@/lib/i18n/client";
import { INTL_LOCALES } from "@/lib/i18n/messages";
import { Modal } from "@/components/modal";
import { deleteNotebook, emptyBlock, HEADING_COLORS, NOTEBOOK_EVENT, NOTEBOOK_KEY, readNotebooks, writeNotebook, type NotebookEntry, type NotebookPassage } from "@/lib/notebook";

function useNotebooks() {
  const [notes, setNotes] = useState<NotebookEntry[]>([]);
  const [error, setError] = useState(false);
  useEffect(() => {
    const load = () => { try { setNotes(readNotebooks()); setError(false); } catch { setError(true); } };
    const storage = (e: StorageEvent) => { if (e.key === NOTEBOOK_KEY || e.key === null) load(); };
    load(); window.addEventListener(NOTEBOOK_EVENT, load); window.addEventListener("storage", storage);
    return () => { window.removeEventListener(NOTEBOOK_EVENT, load); window.removeEventListener("storage", storage); };
  }, []);
  return { notes, error };
}

export function NotebookEditor({ entry, passages = [], onClose }: { entry?: NotebookEntry; passages?: NotebookPassage[]; onClose: () => void }) {
  const { t, locale } = useI18n();
  const [draft, setDraft] = useState<NotebookEntry>(() => {
    const now = new Date().toISOString();
    return { id: entry?.id ?? crypto.randomUUID(), title: entry?.title ?? "", createdAt: entry?.createdAt ?? now, updatedAt: now,
      blocks: [...(entry?.blocks ?? (passages.length ? [] : [emptyBlock()])), ...passages.map(p => ({ ...emptyBlock(), heading: p.label, quote: p.text }))] };
  });
  const [dirty, setDirty] = useState(passages.length > 0);
  const [error, setError] = useState(false);
  const date = new Intl.DateTimeFormat(INTL_LOCALES[locale], { dateStyle: "long" }).format(new Date(draft.createdAt));
  function close() { if (!dirty || window.confirm(t("Discard unsaved changes?"))) onClose(); }
  useEffect(() => {
    if (!dirty) return;
    const beforeUnload = (e: BeforeUnloadEvent) => { e.preventDefault(); };
    window.addEventListener("beforeunload", beforeUnload);
    return () => window.removeEventListener("beforeunload", beforeUnload);
  }, [dirty]);
  function block(index: number, patch: Partial<NotebookEntry["blocks"][number]>) {
    setDirty(true); setDraft(d => ({ ...d, blocks: d.blocks.map((b, i) => i === index ? { ...b, ...patch } : b) }));
  }
  return <Modal label={t("Notebook")} onClose={close}><div className="card w-full max-w-3xl bg-paper p-5 sm:p-8">
    <div className="flex justify-between gap-4"><h2 className="font-serif text-2xl">{t("Notebook")}</h2><button className="btn btn-quiet" onClick={close}>{t("Close")}</button></div>
    <label className="mt-5 block">{t("Title (optional)")}<input className="notebook-input font-serif text-2xl" value={draft.title} placeholder={date} onChange={e => { setDirty(true); setDraft({ ...draft, title: e.target.value }); }} /></label>
    <p className="my-3 text-sm text-muted">{t("Created")} · {date} · {t("Saved on this device.")}</p>
    <div className="space-y-5">{draft.blocks.map((b, i) => <section className="rounded-xl border border-rule p-4" key={i}>
      <label className="sr-only" htmlFor={`heading-${i}`}>{t("Heading")}</label>
      <input id={`heading-${i}`} className="notebook-input text-xl font-bold" style={{ color: HEADING_COLORS[b.color] }} placeholder={t("Heading")} value={b.heading} onChange={e => block(i, { heading: e.target.value })} />
      {b.quote ? <blockquote className="my-4 whitespace-pre-line border-l-2 border-burgundy/30 pl-4 font-serif leading-relaxed">{b.quote}</blockquote> : null}
      <label className="sr-only" htmlFor={`body-${i}`}>{t("Write your notes…")}</label>
      <textarea id={`body-${i}`} className="notebook-input min-h-32 leading-loose" style={{ fontWeight: b.bold ? 700 : 400 }} placeholder={t("Write your notes…")} value={b.body} onChange={e => block(i, { body: e.target.value })} />
      <div className="flex flex-wrap items-center gap-2">{HEADING_COLORS.map((color, c) => <button key={color} type="button" aria-label={`${t("Heading color")} ${c + 1}`} aria-pressed={b.color === c} style={{ backgroundColor: color }} className={`size-9 rounded-full border-4 ${b.color === c ? "border-ink" : "border-transparent"}`} onClick={() => block(i, { color: c })} />)}
        <button type="button" className="btn btn-secondary font-bold" aria-pressed={b.bold} onClick={() => block(i, { bold: !b.bold })}>{t("Bold")}</button>
        <button type="button" className="btn btn-quiet" onClick={() => { setDirty(true); setDraft(d => ({ ...d, blocks: d.blocks.filter((_, n) => n !== i) })); }}>{t("Remove section")}</button>
      </div>
    </section>)}</div>
    <button className="btn btn-secondary mt-4" onClick={() => { setDirty(true); setDraft(d => ({ ...d, blocks: [...d.blocks, emptyBlock()] })); }}>{t("Add heading")}</button>
    {error ? <p role="alert" className="mt-3 text-burgundy">{t("Could not save. Keep this page open and try again.")}</p> : null}
    <div className="mt-5 flex flex-wrap justify-between gap-3">{entry ? <button className="btn btn-quiet" onClick={() => {
      if (!confirm(t("Delete note?"))) return;
      try { deleteNotebook(entry.id); onClose(); } catch { setError(true); }
    }}>{t("Delete note")}</button> : <span />}
    <button className="btn btn-primary" onClick={() => { try { writeNotebook({ ...draft, updatedAt: new Date().toISOString() }); onClose(); } catch { setError(true); } }}>{t("Save note")}</button></div>
  </div></Modal>;
}

export function SaveToNotebook({ passages, label = "Save to notebook" }: { passages: NotebookPassage[]; label?: string }) {
  const { t, locale } = useI18n();
  const { notes, error } = useNotebooks();
  const [choosing, setChoosing] = useState(false);
  const [selected, setSelected] = useState<NotebookEntry | "new" | null>(null);
  const date = (s: string) => new Date(s).toLocaleDateString(INTL_LOCALES[locale]);
  return <><button type="button" className="btn btn-secondary" onClick={() => setChoosing(true)}>{t(label)}</button>
    {choosing ? <Modal label={t("Save to notebook")} onClose={() => setChoosing(false)}><div className="card w-full max-w-md bg-paper p-6">
      <h2 className="mb-4 font-serif text-xl">{t("Save to notebook")}</h2>
      {error ? <p role="alert">{t("Could not save. Keep this page open and try again.")}</p> : <>
        <button className="btn btn-primary mb-3" onClick={() => { setChoosing(false); setSelected("new"); }}>{t("New notebook entry")}</button>
        {notes.map(n => <button key={n.id} className="block w-full border-t border-rule py-3 text-left font-bold" onClick={() => { setChoosing(false); setSelected(n); }}>{n.title || date(n.createdAt)}</button>)}</>}
      <button className="btn btn-quiet mt-3" onClick={() => setChoosing(false)}>{t("Cancel")}</button>
    </div></Modal> : null}
    {selected ? <NotebookEditor entry={selected === "new" ? undefined : selected} passages={passages} onClose={() => setSelected(null)} /> : null}
  </>;
}

export function NotebookShelf() {
  const { t, locale } = useI18n();
  const { notes, error } = useNotebooks();
  const [selected, setSelected] = useState<NotebookEntry | "new" | null>(null);
  return <section className="mb-10"><div className="flex flex-wrap items-center justify-between gap-3"><h2 className="font-serif text-2xl">{t("Notebook")}</h2><button className="btn btn-primary" onClick={() => setSelected("new")}>{t("New notebook entry")}</button></div>
    <p className="my-3 text-sm text-muted">{t("Saved on this device.")}</p>
    {error ? <p role="alert">{t("Could not save. Keep this page open and try again.")}</p> : null}
    {!notes.length ? <p className="py-5 text-muted">{t("Keep sermon notes and verse groups here.")}</p> : null}
    <div className="grid grid-cols-2 gap-3 lg:grid-cols-3">{notes.map(n => <button key={n.id} className="card min-w-0 bg-paper p-5 text-left transition-colors hover:border-burgundy" onClick={() => setSelected(n)}>
      <p className="mb-4 text-xs text-muted">{new Date(n.createdAt).toLocaleDateString(INTL_LOCALES[locale])}</p>
      <h3 className="break-words font-serif text-xl font-bold text-burgundy">{n.title || new Date(n.createdAt).toLocaleDateString(INTL_LOCALES[locale])}</h3>
      <p className="mt-3 line-clamp-3 text-sm leading-relaxed text-ink-soft">{n.blocks.map(b => b.heading || b.body).join(" · ")}</p>
    </button>)}</div>
    {selected ? <NotebookEditor entry={selected === "new" ? undefined : selected} onClose={() => setSelected(null)} /> : null}
  </section>;
}
