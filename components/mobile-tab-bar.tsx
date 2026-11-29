"use client";

import { BookOpen, House, Music4, NotebookPen, Bookmark } from "lucide-react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useI18n } from "@/lib/i18n/client";

const TABS = [
  { href: "/", label: "Home", icon: House },
  { href: "/bible", label: "Bible", icon: BookOpen },
  { href: "/hymnal", label: "Hymnal", icon: Music4 },
  { href: "/sabbath-school", label: "Study", icon: NotebookPen },
  { href: "/library", label: "Library", icon: Bookmark },
];

export function MobileTabBar() {
  const pathname = usePathname();
  const { t } = useI18n();
  return <nav aria-label={t("Primary")} className="mobile-tabs"><ul>
    {TABS.map(({ href, label, icon: Icon }) => {
      const active = href === "/" ? pathname === "/" : pathname.startsWith(href);
      return <li key={href}><Link href={href} aria-current={active ? "page" : undefined}>
        <span className="tab-icon"><Icon size={22} strokeWidth={active ? 2.2 : 1.7} aria-hidden /></span><span>{t(label)}</span>
      </Link></li>;
    })}
  </ul></nav>;
}
