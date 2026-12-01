import type { Metadata, Viewport } from "next";
import { getI18n } from "@/lib/i18n/server";
import { I18nProvider } from "@/lib/i18n/client";
import { SiteFooter } from "@/components/site-footer";
import { AppRuntime } from "@/components/app-runtime";

import { MobileTabBar } from "@/components/mobile-tab-bar";
import { SiteHeader } from "@/components/site-header";
import { getSessionUser } from "@/lib/auth";
import { LibraryProvider } from "@/lib/library";
import { PreferencesProvider, themeBootstrapScript } from "@/lib/preferences";

import "./globals.css";

export const metadata: Metadata = {
  title: {
    default: "RCA SDA — Bible, Hymnal & Sabbath School",
    template: "%s · RCA SDA",
  },
  description:
    "Read Scripture, sing from the hymnal and study the Sabbath School lesson with the RCA Seventh-day Adventist community.",
  applicationName: "RCA SDA",
  appleWebApp: { capable: true, statusBarStyle: "default", title: "RCA SDA" },
  icons: { apple: "/icons/icon-192.png" },
  openGraph: {
    title: "RCA SDA — Bible, Hymnal & Sabbath School",
    description:
      "A quiet digital home for Scripture, hymnody and Sabbath School study.",
    type: "website",
  },
};

export const viewport: Viewport = {
  themeColor: "#7b2836",
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
};

export default async function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  const [user, { locale, t }] = await Promise.all([getSessionUser(), getI18n()]);

  return (
    <html
      lang={locale}
      data-scroll-behavior="smooth"
      data-theme="light"
      data-reader-font="serif"
      suppressHydrationWarning
    >
      <head>
        <script
          // Applies the stored theme before first paint to avoid a flash.
          dangerouslySetInnerHTML={{ __html: themeBootstrapScript }}
        />
      </head>
      <body className="min-h-dvh antialiased">
        <a href="#main" className="skip-link">
          {t("Skip to content")}
        </a>
        <I18nProvider initialLocale={locale}>
        <PreferencesProvider>
          <LibraryProvider user={user}>
            <AppRuntime />
            <SiteHeader user={user} />
            <main id="main" tabIndex={-1}>
              {children}
            </main>
            <SiteFooter />
            <MobileTabBar />
          </LibraryProvider>
        </PreferencesProvider>
        </I18nProvider>
      </body>
    </html>
  );
}
