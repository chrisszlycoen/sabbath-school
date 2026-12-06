export const RWANDA_TOWNS = {
  kigali: { name: "Kigali", lat: -1.9441, lng: 30.0619 },
  huye: { name: "Huye", lat: -2.5967, lng: 29.7394 },
  musanze: { name: "Musanze", lat: -1.4998, lng: 29.6349 },
  rubavu: { name: "Rubavu", lat: -1.701, lng: 29.2564 },
  rusizi: { name: "Rusizi", lat: -2.4846, lng: 28.9078 },
  nyagatare: { name: "Nyagatare", lat: -1.2975, lng: 30.3272 },
  rwamagana: { name: "Rwamagana", lat: -1.9487, lng: 30.4347 },
} as const;
export type RwandaTown = keyof typeof RWANDA_TOWNS;

/** Resolve the local date first; perform date-only calendar arithmetic in UTC. */
export function sabbathDates(now = new Date(), timeZone = "Africa/Kigali") {
  const key = new Intl.DateTimeFormat("en-CA", { timeZone, year: "numeric", month: "2-digit", day: "2-digit" }).format(now);
  const day = new Date(`${key}T12:00:00Z`);
  const offset = day.getUTCDay() === 6 ? -1 : (5 - day.getUTCDay() + 7) % 7;
  day.setUTCDate(day.getUTCDate() + offset);
  const friday = day.toISOString().slice(0, 10);
  day.setUTCDate(day.getUTCDate() + 1);
  return { friday, saturday: day.toISOString().slice(0, 10) };
}

export type SunsetPlace = { id: string; name: string; country?: string; lat: number; lng: number; timeZone: string };
export function localSunsetTime(value: string, timeZone: string) {
  const instant = new Date(value);
  const parts = Object.fromEntries(new Intl.DateTimeFormat("en-CA", {
    timeZone, year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit", second: "2-digit", hourCycle: "h23",
  }).formatToParts(instant).map(part => [part.type, part.value]));
  const wall = `${parts.year}-${parts.month}-${parts.day}T${parts.hour}:${parts.minute}:${parts.second}`;
  const offset = Math.round((Date.parse(wall + "Z") - instant.getTime()) / 60_000);
  const absolute = Math.abs(offset);
  return `${wall}${offset < 0 ? "-" : "+"}${String(Math.floor(absolute / 60)).padStart(2,"0")}:${String(absolute % 60).padStart(2,"0")}`;
}
export type SabbathSunset = { town: string; name?: string; country?: string; timeZone?: string; friday: string; saturday: string; begins: string; ends: string; status?: "available" | "no-sunset" };
export async function getSabbathSunset(town: RwandaTown | SunsetPlace, now = new Date(), week = 0): Promise<SabbathSunset> {
  const location: SunsetPlace = typeof town === "string" ? { id: town, ...RWANDA_TOWNS[town], country: "Rwanda", timeZone: "Africa/Kigali" } : town;
  const initial = sabbathDates(now, location.timeZone);
  function datesAfter(days: number) {
    const friday = new Date(`${initial.friday}T12:00:00Z`);
    friday.setUTCDate(friday.getUTCDate() + days);
    const saturday = new Date(friday); saturday.setUTCDate(saturday.getUTCDate() + 1);
    return { friday: friday.toISOString().slice(0, 10), saturday: saturday.toISOString().slice(0, 10) };
  }
  async function read(date: string) {
    const params = new URLSearchParams({ lat: String(location.lat), lng: String(location.lng), date, tz: location.timeZone });
    const response = await fetch(`https://api.sunrise-sunset.org/v2?${params}`, { next: { revalidate: 86400 }, signal: AbortSignal.timeout(8000) });
    if (!response.ok) throw new Error("Sunset service unavailable");
    const payload = await response.json() as { sunset?: unknown; sun_status?: unknown };
    if (payload.sunset === null && ["normal", "midnight_sun", "polar_night"].includes(String(payload.sun_status))) return null;
    if (typeof payload.sunset !== "string" || !Number.isFinite(Date.parse(payload.sunset))) throw new Error("Invalid sunset response");
    return localSunsetTime(payload.sunset, location.timeZone);
  }
  for (const extra of [0, 7]) {
    const dates = datesAfter(week * 7 + extra);
    const [begins, ends] = await Promise.all([read(dates.friday), read(dates.saturday)]);
    const context = { town: location.id, name: location.name, country: location.country, timeZone: location.timeZone, ...dates };
    if (begins === null || ends === null) return { ...context, begins: "", ends: "", status: "no-sunset" };
    if (now.getTime() < Date.parse(ends)) return { ...context, begins, ends, status: "available" };
  }
  throw new Error("Sunset service returned an expired Sabbath window");
}
