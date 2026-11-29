import { INTL_LOCALES, type Locale } from "./messages";

// Unicode CLDR Kinyarwanda Gregorian month names. Some mobile browsers do not
// include rw locale data and silently format dates in English instead.
// https://github.com/unicode-org/cldr-json/blob/main/cldr-json/cldr-dates-full/main/rw/ca-gregorian.json
const RW_MONTHS = ["Mutarama", "Gashyantare", "Werurwe", "Mata", "Gicurasi", "Kamena", "Nyakanga", "Kanama", "Nzeri", "Ukwakira", "Ugushyingo", "Ukuboza"];

export function formatCalendarDate(value: Date | string, locale: Locale, includeYear = false): string {
  const date = new Date(value);
  if (!Number.isFinite(date.getTime())) return "";
  if (locale === "rw") {
    const local = new Date(date.getTime() + 7_200_000);
    return `${local.getUTCDate()} ${RW_MONTHS[local.getUTCMonth()]}${includeYear ? ` ${local.getUTCFullYear()}` : ""}`;
  }
  return new Intl.DateTimeFormat(INTL_LOCALES[locale], { timeZone: "Africa/Kigali", day: "numeric", month: "short", ...(includeYear ? { year: "numeric" } : {}) }).format(date);
}
