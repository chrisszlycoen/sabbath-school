"use client";

import { useI18n } from "@/lib/i18n/client";
import { BookOpen } from "lucide-react";

export default function ErrorPage({ reset }: { reset: () => void }) {
  const { t } = useI18n();
  return <div className="settings-page"><section className="settings-section"><span className="section-icon"><BookOpen size={24} aria-hidden /></span><h1 className="mt-5 font-serif text-2xl">{t("Some content is unavailable. Please try again shortly.")}</h1><button className="btn btn-primary mt-6" onClick={reset}>{t("Try again")}</button></section></div>;
}
