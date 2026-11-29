"use client";

import { createContext, useContext, useEffect, useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import { LOCALE_COOKIE, translate, type Locale, type MessageValues } from "./messages";

type I18n = { ready: boolean; locale: Locale; t: (key: string, values?: MessageValues) => string; setLocale: (locale: Locale) => void };
const Context = createContext<I18n | null>(null);

export function I18nProvider({ initialLocale, children }: { initialLocale: Locale; children: React.ReactNode }) {
  const [locale, updateLocale] = useState(initialLocale);
  const router = useRouter();
  const [ready, setReady] = useState(false);
  useEffect(() => setReady(true), []);
  const value = useMemo<I18n>(() => ({
    ready,
    locale,
    t: (key, values) => translate(locale, key, values),
    setLocale: (next) => {
      document.cookie = `${LOCALE_COOKIE}=${next}; Path=/; Max-Age=31536000; SameSite=Lax${location.protocol === "https:" ? "; Secure" : ""}`;
      document.documentElement.lang = next;
      updateLocale(next);
      router.refresh();
    },
  }), [locale, router, ready]);
  return <Context.Provider value={value}>{children}</Context.Provider>;
}

export function useI18n() {
  const context = useContext(Context);
  if (!context) throw new Error("useI18n requires I18nProvider");
  return context;
}
