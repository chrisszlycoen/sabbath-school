import { readFile, stat } from 'node:fs/promises';
import * as path from 'node:path';

export const HYMN_AUDIO_ROOT = process.env.HYMN_AUDIO_DIR || path.join(process.cwd(), 'content/cache/hymn-audio');
type AudioFile = { path: string; sha: string; size: number };
type SuppliedRecording = { collection: string; number: number; filename: string; sha256: string; size: number };
let cached: { expires: number; files: AudioFile[]; recordings: SuppliedRecording[] } | undefined;

export async function hymnAudio(number: number, collection = 'sda-hymnal-en') {
  if (!['sda-hymnal-en', 'sda-hymnal-rw'].includes(collection) || !Number.isInteger(number) || number < 1 || number > (collection === 'sda-hymnal-rw' ? 500 : 695)) return null;
  try {
    if (!cached || cached.expires < Date.now()) {
      const manifest = JSON.parse(await readFile(path.join(HYMN_AUDIO_ROOT, 'manifest.json'), 'utf8')) as { files: AudioFile[]; recordings?: SuppliedRecording[] };
      cached = { expires: Date.now() + 60000, files: manifest.files, recordings: manifest.recordings ?? [] };
    }
    const recording = cached.recordings.find(file => file.collection === collection && file.number === number);
    if (recording) {
      if (!/^[a-z0-9][a-z0-9._-]*\.mp3$/.test(recording.filename) || !/^[a-f0-9]{64}$/.test(recording.sha256) || !Number.isSafeInteger(recording.size) || recording.size < 1) return null;
      const filename = path.join(HYMN_AUDIO_ROOT, recording.filename);
      const info = await stat(filename);
      return info.isFile() && info.size === recording.size ? { filename, size: recording.size, sha: recording.sha256 } : null;
    }
    if (collection !== 'sda-hymnal-en') return null;
    const file = cached.files.find(file => file.path === `warm-1/${number}.mp3`);
    if (!file) return null;
    const filename = path.join(HYMN_AUDIO_ROOT, `${number}.mp3`);
    const info = await stat(filename);
    return info.size === file.size ? { ...file, filename } : null;
  } catch { return null; }
}

export function audioRange(header: string | null, size: number) {
  if (!header) return { start: 0, end: size - 1, partial: false };
  const match = /^bytes=(\d*)-(\d*)$/.exec(header);
  if (!match || (!match[1] && !match[2])) return null;
  const start = match[1] ? Number(match[1]) : Math.max(0, size - Number(match[2]));
  const end = match[1] && match[2] ? Math.min(Number(match[2]), size - 1) : size - 1;
  if (!Number.isSafeInteger(start) || !Number.isSafeInteger(end) || start < 0 || start >= size || end < start) return null;
  return { start, end, partial: true };
}
