export type NotebookBlock = { heading: string; body: string; quote: string; color: number; bold: boolean };
export type NotebookEntry = { id: string; title: string; createdAt: string; updatedAt: string; blocks: NotebookBlock[] };
export type NotebookPassage = { label: string; text: string };
export const NOTEBOOK_KEY = "rca-sda:notebook:v1";
export const NOTEBOOK_EVENT = "rca-sda:notebook-changed";
export const HEADING_COLORS = ["var(--note-red, #8b3046)", "var(--note-teal, #287568)", "var(--note-blue, #325c98)", "var(--note-gold, #986019)"];
export const emptyBlock = (): NotebookBlock => ({ heading: "", body: "", quote: "", color: 0, bold: false });
export function readNotebooks(): NotebookEntry[] {
  const raw = localStorage.getItem(NOTEBOOK_KEY);
  if (!raw) return [];
  const rows: unknown = JSON.parse(raw);
  if (!Array.isArray(rows) || !rows.every(n => n && typeof n.id === "string" && typeof n.title === "string" &&
    Number.isFinite(Date.parse(n.createdAt)) && Array.isArray(n.blocks) && n.blocks.every((b: NotebookBlock) =>
      b && [b.heading, b.body, b.quote].every(v => typeof v === "string") && Number.isInteger(b.color) && b.color >= 0 && b.color < 4 && typeof b.bold === "boolean"))) {
    throw new Error("Invalid notebook storage");
  }
  return rows;
}
export function writeNotebook(entry: NotebookEntry) {
  const rows = readNotebooks();
  localStorage.setItem(NOTEBOOK_KEY, JSON.stringify([entry, ...rows.filter(n => n.id !== entry.id)]));
  window.dispatchEvent(new Event(NOTEBOOK_EVENT));
}
export function deleteNotebook(id: string) {
  localStorage.setItem(NOTEBOOK_KEY, JSON.stringify(readNotebooks().filter(n => n.id !== id)));
  window.dispatchEvent(new Event(NOTEBOOK_EVENT));
}
