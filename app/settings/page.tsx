"use client";

import { BookOpen, Languages, Minus, Plus, SunMoon } from "lucide-react";
import Link from "next/link";
import { LanguagePicker } from "@/components/language-picker";
import { InstallApp } from "@/components/install-app";
import { useI18n } from "@/lib/i18n/client";
import { MAX_READER_SIZE, MIN_READER_SIZE, usePreferences } from "@/lib/preferences";

const THEMES = [{ id: "light", name: "Light", color: "#fff" }, { id: "sepia", name: "Sepia", color: "#f5eddd" }, { id: "dark", name: "Dark", color: "#201b19" }] as const;

export default function SettingsPage() {
  const { t } = useI18n();
  const { prefs, changeReaderSize, setReaderSize, setTheme, setReaderFont } = usePreferences();
  return <div className="settings-page page-in">
    <div className="page-intro"><p className="eyebrow">{t("Settings")}</p><h1>{t("Make yourself at home")}</h1><p>{t("Set up a comfortable reading experience.")}</p></div>
    <div className="settings-grid">
      <section className="settings-section"><div className="section-icon"><Languages size={22} aria-hidden /></div><h2>{t("Language")}</h2><LanguagePicker /><p className="mt-3">{t("The app language does not change the published Bible edition.")}</p></section>
      <section className="settings-section"><div className="section-icon"><BookOpen size={22} aria-hidden /></div><h2>{t("Reading preferences")}</h2>
        <label htmlFor="reading-size" className="settings-label">{t("Text size")}</label>
        <div className="size-control"><button type="button" className="icon-button" onClick={() => changeReaderSize(-1)} disabled={prefs.readerSize <= MIN_READER_SIZE} aria-label={t("Decrease text size")}><Minus size={20} aria-hidden /></button>
          <input id="reading-size" type="range" min={MIN_READER_SIZE} max={MAX_READER_SIZE} step={1} value={prefs.readerSize} onChange={(event) => setReaderSize(Number(event.target.value))} />
          <button type="button" className="icon-button" onClick={() => changeReaderSize(1)} disabled={prefs.readerSize >= MAX_READER_SIZE} aria-label={t("Increase text size")}><Plus size={20} aria-hidden /></button><output htmlFor="reading-size">{prefs.readerSize}px</output></div>
        <fieldset><legend className="settings-label">{t("Reading font")}</legend><div className="choice-row">{([ ["serif", "Literary"], ["sans", "Clean"] ] as const).map(([id, name]) => <button key={id} type="button" aria-pressed={prefs.readerFont === id} onClick={() => setReaderFont(id)}>{t(name)}</button>)}</div></fieldset>
        <div className="reading-preview"><p className="settings-label">{t("Reading preview")}</p><p className="scripture">{t("Take a moment to read, reflect and pray.")}</p></div>
      </section>
      <section className="settings-section"><div className="section-icon"><SunMoon size={22} aria-hidden /></div><h2>{t("Appearance")}</h2><div className="choice-row theme-choices">{THEMES.map(({ id, name, color }) => <button key={id} type="button" aria-pressed={prefs.theme === id} onClick={() => setTheme(id)}><span style={{ background: color }} aria-hidden />{t(name)}</button>)}</div><p className="mt-3">{t("Saved on this device.")}</p></section>
      <InstallApp />
    </div>
    <div className="source-note"><p>{t("Published texts keep their original wording and attribution.")}</p><Link href="/about">{t("Sources & licensing")}</Link></div>
  </div>;
}
