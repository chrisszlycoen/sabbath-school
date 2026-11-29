/* eslint-disable @typescript-eslint/no-require-imports -- Node build-time exporter. */
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../lib/i18n/messages.ts'), 'utf8');
const start = source.indexOf('export const messages = ') + 'export const messages = '.length;
const end = source.indexOf('} as const;', start) + 1;
if (start < 25 || end <= start) throw new Error('UI message catalogue not found');
const keys = [...source.slice(start, end).matchAll(/^\s*("(?:[^"\\]|\\.)*")\s*:/gm)].map(match => JSON.parse(match[1]));
if (new Set(keys).size !== keys.length) throw new Error('Duplicate UI translation key');
// Evaluate only the checked-in object literal, without a TypeScript dependency.
const messages = new Function(`"use strict"; return (${source.slice(start, end)});`)();
for (const [index, locale] of ['en', 'rw', 'fr', 'sw'].entries()) {
  const rows = Object.fromEntries(Object.entries(messages).map(([key, values]) => [key, index === 0 ? key : values[index - 1]]));
  fs.mkdirSync(path.join(__dirname, '../mobile/assets/i18n'), { recursive: true });
  fs.writeFileSync(path.join(__dirname, `../mobile/assets/i18n/${locale}.json`), JSON.stringify(rows, null, 2) + '\n');
}
