import { getI18n } from "@/lib/i18n/server";

export default async function Loading() {
  const { t } = await getI18n();
  return <div className="settings-page" role="status" aria-live="polite"><div className="settings-section"><p>{t("Loading…")}</p></div></div>;
}
