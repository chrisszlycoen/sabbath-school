"use client";

import { Languages } from "lucide-react";
import { useId } from "react";
import { useI18n } from "@/lib/i18n/client";
import { LANGUAGE_NAMES, LOCALES, isLocale } from "@/lib/i18n/messages";

export function LanguagePicker({ compact = false }: { compact?: boolean }) {
  const { locale, setLocale, t, ready } = useI18n();
  const id = useId();
  return (
    <label htmlFor={id} className={`language-picker ${compact ? "language-picker-compact" : ""}`}>
      <Languages size={18} aria-hidden />
      <span className="sr-only">{t("Choose your language")}</span>
      <select id={id} value={locale} disabled={!ready} onChange={(event) => { if (isLocale(event.target.value)) setLocale(event.target.value); }}>
        {LOCALES.map((code) => <option key={code} value={code} lang={code}>{LANGUAGE_NAMES[code]}</option>)}
      </select>
    </label>
  );
}
