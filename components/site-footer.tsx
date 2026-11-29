"use client";

import Link from "next/link";
import { useI18n } from "@/lib/i18n/client";

export function SiteFooter() {
  const { t } = useI18n();
  return <footer className="app-footer"><div>
    <p>RCA SDA <span aria-hidden>·</span> {t("Rwanda")}</p>
    <nav aria-label={t("More")}><Link href="/plans">{t("Reading plans")}</Link><Link href="/about">{t("Sources & licensing")}</Link><Link href="/settings">{t("Settings")}</Link></nav>
  </div></footer>;
}
