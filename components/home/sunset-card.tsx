"use client";

import { Sunset } from "lucide-react";
import { useEffect, useState } from "react";
import { formatCalendarDate } from "@/lib/i18n/dates";
import { useI18n } from "@/lib/i18n/client";
import { INTL_LOCALES } from "@/lib/i18n/messages";
import { RWANDA_TOWNS, type RwandaTown } from "@/lib/sunset";

type Times = { begins: string; ends: string };
export function SunsetCard() {
  const { t, locale } = useI18n();
  const [town, setTown] = useState<RwandaTown>("kigali");
  const [times, setTimes] = useState<Times | null>(null);
  const [failed, setFailed] = useState(false);
  const [attempt, retry] = useState(0);
  useEffect(() => {
    const controller = new AbortController();
    // The weekly sunset window stays valid until Saturday sunset.
    if (times && Date.now() < Date.parse(times.ends)) return;
    setFailed(false);
    fetch(`/api/sunset?town=${town}`, { signal: controller.signal }).then(async (response) => {
      if (!response.ok) throw new Error("unavailable");
      const data = await response.json() as Times;
      if (!controller.signal.aborted) setTimes(data);
    }).catch(() => { if (!controller.signal.aborted) setFailed(true); });
    return () => controller.abort();
  }, [town, attempt, times]);
  const time = (value: string) => new Intl.DateTimeFormat(INTL_LOCALES[locale], { timeZone: "Africa/Kigali", hour: "2-digit", minute: "2-digit", hour12: false }).format(new Date(value));
  const date = (value: string) => formatCalendarDate(value, locale);
  return <section className="sunset-card">
    <div className="flex items-center gap-3"><span className="section-icon"><Sunset size={24} aria-hidden /></span><h2>{t("Sunset in Rwanda")}</h2></div>
    <label htmlFor="sunset-town" className="sr-only">{t("Choose a town")}</label>
    <select id="sunset-town" value={town} onChange={(event) => { setTimes(null); setTown(event.target.value as RwandaTown); }}>{Object.entries(RWANDA_TOWNS).map(([id, location]) => <option key={id} value={id}>{location.name}</option>)}</select>
    <div aria-live="polite" aria-busy={!times && !failed} className="sunset-times">
      {times ? <><div><p>{t("Sabbath begins")}</p><time dateTime={times.begins}>{time(times.begins)}</time><span>{t("Friday")} · {date(times.begins)}</span></div><div><p>{t("Sabbath ends")}</p><time dateTime={times.ends}>{time(times.ends)}</time><span>{t("Sabbath")} · {date(times.ends)}</span></div></> : failed ? <div className="col-span-2"><p>{t("Sunset times are unavailable. Please try again.")}</p><button type="button" className="btn btn-secondary mt-2" onClick={() => retry((n) => n + 1)}>{t("Try again")}</button></div> : <p className="col-span-2">{t("Loading…")}</p>}
    </div>
    <p className="sunset-note">{t("Estimated sunset for the selected town. Local conditions may vary.")} <a href="https://sunrise-sunset.org/api" target="_blank" rel="noreferrer">Sunrise-Sunset.org</a></p>
  </section>;
}
