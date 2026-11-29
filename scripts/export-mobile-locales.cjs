/* eslint-disable @typescript-eslint/no-require-imports -- Node build-time exporter. */
const fs = require('node:fs');
const path = require('node:path');
const ts = require('typescript');
const source = fs.readFileSync(path.join(__dirname, '../lib/i18n/messages.ts'), 'utf8');
const compiled = ts.transpileModule(source, { compilerOptions: { module: ts.ModuleKind.CommonJS } }).outputText;
const output = { exports: {} };
new Function('module', 'exports', compiled)(output, output.exports);
for (const locale of output.exports.LOCALES) {
  const rows = Object.fromEntries(Object.keys(output.exports.messages).map(key => [key, output.exports.translate(locale, key)]));
  fs.mkdirSync(path.join(__dirname, '../mobile/assets/i18n'), { recursive: true });
  fs.writeFileSync(path.join(__dirname, `../mobile/assets/i18n/${locale}.json`), JSON.stringify(rows, null, 2) + '\n');
}
