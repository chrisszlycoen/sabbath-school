import Link from "next/link";
import { PageHeader } from "@/components/page-header";
import { getI18n } from "@/lib/i18n/server";
import { PHOTOS } from "@/lib/photos";

export const metadata = {
  title: "About RCA SDA",
  description: "Bible reading, hymns and Sabbath School for the RCA SDA community.",
};

export default async function AboutPage() {
  const { t } = await getI18n();
  return (
    <div>
      <PageHeader eyebrow={t("About")} title="RCA SDA"
        description={t("An independent community app for Bible reading, hymns and Sabbath School.")}
        photo={PHOTOS.church} />
      <div className="mx-auto max-w-3xl space-y-10 px-4 py-10 sm:px-6">
        <section className="space-y-3 text-[0.95rem] leading-relaxed text-ink-soft">
          <h2 className="font-serif text-2xl text-ink">{t("Read, reflect and pray.")}</h2>
          <p>{t("Read the Bible, sing hymns and study the Sabbath School lesson in your language.")}</p>
          <div className="flex flex-wrap gap-3">
            <Link href="/bible" className="btn btn-secondary">{t("Bible")}</Link>
            <Link href="/hymnal" className="btn btn-secondary">{t("Hymnal")}</Link>
            <Link href="/sabbath-school" className="btn btn-secondary">{t("Sabbath School")}</Link>
          </div>
        </section>
        <section className="space-y-3 text-[0.95rem] leading-relaxed text-ink-soft">
          <h2 className="font-serif text-2xl text-ink">{t("Your library")}</h2>
          <p>{t("Keep your bookmarks, favourites and personal notes together. Reading does not require an account.")}</p>
          <Link href="/library" className="text-burgundy hover:underline">{t("Open your library")}</Link>
        </section>
        <section className="space-y-3 text-sm leading-relaxed text-ink-soft">
          <h2 className="font-serif text-2xl text-ink">{t("Privacy")}</h2>
          <p>{t("Your personal notes are private. You can remove saved items from your library.")}</p>
        </section>
        <section className="space-y-3 text-sm leading-relaxed text-ink-soft">
          <h2 className="font-serif text-2xl text-ink">{t("Credits")}</h2>
          <p>Adult Bible Study Guide · © General Conference of Seventh-day Adventists</p>
          <a href="https://absg.adventist.org" target="_blank" rel="noreferrer" className="text-burgundy hover:underline">Adult Bible Study Guide</a>
          <p>{t("The Seventh-day Adventist Church symbol belongs to the General Conference of Seventh-day Adventists.")}</p>
          <p>{t("Book and hymn copyrights belong to their respective rights holders.")}</p>
        </section>
        <section id="photography" className="space-y-3 text-sm leading-relaxed text-ink-soft">
          <h2 className="font-serif text-2xl text-ink">{t("Photography")}</h2>
          <a href="https://unsplash.com/license" target="_blank" rel="noreferrer" className="text-burgundy hover:underline">Unsplash License</a>
          <ul className="grid gap-x-6 gap-y-2 sm:grid-cols-2">
            {Object.values(PHOTOS).map(photo => <li key={photo.src}>
              <a href={photo.credit.href} target="_blank" rel="noreferrer" className="hover:text-burgundy">{photo.credit.name}</a>
            </li>)}
          </ul>
        </section>
      </div>
    </div>
  );
}
