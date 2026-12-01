import { BookOpen, Music4, NotebookPen, Bookmark, MapPin } from "lucide-react";
import Image from "next/image";
import Link from "next/link";
import { ContinueReadingCard } from "@/components/home/home-personal";
import { SunsetCard } from "@/components/home/sunset-card";
import { getDailyVerse } from "@/lib/bible";
import { listTranslations } from "@/lib/content";
import { getI18n } from "@/lib/i18n/server";
import { INTL_LOCALES } from "@/lib/i18n/messages";
import { safeDb } from "@/lib/safe-db";
import { PHOTOS } from "@/lib/photos";

export const dynamic = "force-dynamic";

export default async function Home() {
  const { locale, t } = await getI18n();
  const [translations, dailyVerse] = await Promise.all([
    safeDb(listTranslations, []), safeDb(() => getDailyVerse(locale), null),
  ]);
  const preferred = translations.find((edition) => edition.languageCode === locale && edition.isComplete && edition.verificationStatus === "VERIFIED");
  const bibleHref = preferred ? `/bible/${preferred.id}` : "/bible";
  const date = new Intl.DateTimeFormat(INTL_LOCALES[locale], { timeZone: "Africa/Kigali", weekday: "long", day: "numeric", month: "long" }).format(new Date());
  const resources = [
    { href: "/bible", title: "Bible", description: "Scripture for every day", icon: BookOpen, photo: PHOTOS.bible },
    { href: "/hymnal", title: "Hymnal", description: "Songs for worship", icon: Music4, photo: PHOTOS.hymnal },
    { href: "/sabbath-school", title: "Sabbath School", description: "Learn together", icon: NotebookPen, photo: PHOTOS.sabbathSchool },
  ];
  return <div className="home-page">
    <div className="home-date"><time>{date}</time><span><MapPin size={14} aria-hidden />{t("Rwanda")}</span></div>
    <section className="devotion-hero"><div className="hero-copy"><p className="eyebrow">{t("For you and your family")}</p><h1>{t("A little time with God.")}</h1><p>{t("Read, sing and study. At your own pace.")}</p>
      <div className="hero-actions"><Link href={bibleHref} className="btn hero-primary"><BookOpen size={19} aria-hidden />{t("Open the Bible")}</Link><Link href="/sabbath-school" className="btn hero-secondary">{t("This week’s lesson")}</Link></div></div>
      <div className="hero-photo" aria-hidden><Image src={PHOTOS.hero.src} alt="" fill priority sizes="(min-width: 768px) 40vw, 100vw" className="object-cover" style={{ objectPosition: PHOTOS.hero.position }} /></div>
    </section>
    <section className="verse-card"><div className="verse-heading"><span className="eyebrow">{t("Verse for today")}</span>{dailyVerse ? <span className="edition-label">{dailyVerse.translationName}</span> : null}</div>
      {dailyVerse ? <><blockquote className="scripture">{dailyVerse.text}</blockquote><div className="verse-footer"><p>{dailyVerse.bookName} {dailyVerse.chapter}:{dailyVerse.verse}</p><Link href={`/bible/${dailyVerse.translationId}/${dailyVerse.bookId}/${dailyVerse.chapter}#v${dailyVerse.verse}`}>{t("Read the chapter")}</Link></div></> : <p className="mt-4 text-ink-soft">{t("Today’s verse is unavailable.")}</p>}
    </section>
    <section className="worship-section"><h2>{t("Make time for worship")}</h2><div className="resource-grid">{resources.map(({ href, title, description, icon: Icon, photo }) => <Link key={href} href={href} className="resource-tile"><div className="resource-photo" aria-hidden><Image src={photo.src} alt="" fill sizes="(min-width: 768px) 30vw, 33vw" className="object-cover" /></div><div className="resource-label"><Icon size={20} aria-hidden /><h3>{t(title)}</h3></div><p>{t(description)}</p></Link>)}</div></section>
    <section className="home-lower"><ContinueReadingCard /><SunsetCard /></section>
    <section className="library-invite"><span className="section-icon"><Bookmark size={24} aria-hidden /></span><div><h2>{t("Your space, your pace")}</h2><p>{t("Keep your bookmarks, notes and reading history together.")} {t("No account needed to start.")}</p></div><Link href="/library" className="btn btn-secondary">{t("Your library")}</Link></section>
  </div>;
}
