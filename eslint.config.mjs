import { dirname } from "path";
import { fileURLToPath } from "url";
import { FlatCompat } from "@eslint/eslintrc";

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

const compat = new FlatCompat({
  baseDirectory: __dirname,
});

const eslintConfig = [
  ...compat.extends("next/core-web-vitals", "next/typescript"),
  {
    ignores: [
      "node_modules/**",
      ".next/**",
      "out/**",
      "build/**",
      "mobile/build/**",
      "mobile/.dart_tool/**",
      "bible/**",
      "Hymns-Enlgish/**",
      "next-env.d.ts",
      "content/cache/**",
      "freebuff.open-next.config.ts",
      "freebuff.wrangler.jsonc",
      "freebuff-sites-build/**",
      ".open-next/**",
      ".wrangler/**",
    ],
  },
];

export default eslintConfig;
