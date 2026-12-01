import { SabbathSchoolWidget } from "@/components/sabbath/sabbath-widget";
import { getI18n } from "@/lib/i18n/server";

export const metadata = { title: "Sabbath School" };
export default async function SabbathSchoolPage() {
  const { t } = await getI18n();
  return <div className="settings-page"><div className="page-intro"><p className="eyebrow">{t("Learn together")}</p><h1>{t("Sabbath School")}</h1><p>{t("Published lessons in your language, direct from Adventech.")}</p></div><SabbathSchoolWidget /><p className="source-note">{t("If a published translation is unavailable, we show an error rather than translate the lesson ourselves.")}</p></div>;
}
