import { cookies } from "next/headers";
import { cache } from "react";
import { isLocale, LOCALE_COOKIE, translate, type MessageValues } from "./messages";

export const getI18n = cache(async () => {
  const value = (await cookies()).get(LOCALE_COOKIE)?.value;
  const locale = isLocale(value) ? value : "rw";
  return { locale, t: (key: string, values?: MessageValues) => translate(locale, key, values) };
});
