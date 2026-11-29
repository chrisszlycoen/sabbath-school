"use client";

import { Settings2 } from "lucide-react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { Logo } from "./logo";
import { LanguagePicker } from "./language-picker";
import { SearchDialog } from "./search-dialog";
import { useI18n } from "@/lib/i18n/client";
import type { SessionUser } from "@/lib/types";

const NAV = [["/", "Home"], ["/bible", "Bible"], ["/hymnal", "Hymnal"], ["/sabbath-school", "Sabbath School"], ["/library", "Library"]];

export function SiteHeader({ user }: { user: SessionUser | null }) {
  const pathname = usePathname();
  const { t } = useI18n();
  return <header className="app-header"><div className="app-header-inner">
    <Logo compact />
    <nav aria-label={t("Primary")} className="desktop-nav">
      {NAV.map(([href, label]) => <Link key={href} href={href} aria-current={(href === "/" ? pathname === "/" : pathname.startsWith(href)) ? "page" : undefined}>{t(label)}</Link>)}
      {user?.role === "ADMIN" ? <Link href="/admin">Admin</Link> : null}
    </nav>
    <div className="header-actions"><LanguagePicker compact /><SearchDialog />
      <Link href="/settings" className="icon-button" aria-label={t("Settings")}><Settings2 size={20} aria-hidden /></Link>
    </div>
  </div></header>;
}
