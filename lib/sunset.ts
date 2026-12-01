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

/** Rwanda uses UTC+2 without daylight saving. Calendar arithmetic uses UTC. */
export function sabbathDates(now = new Date()) {
  const key = new Intl.DateTimeFormat("en-CA", { timeZone: "Africa/Kigali", year: "numeric", month: "2-digit", day: "2-digit" }).format(now);
  const day = new Date(`${key}T12:00:00Z`);
  const offset = day.getUTCDay() === 6 ? -1 : (5 - day.getUTCDay() + 7) % 7;
  day.setUTCDate(day.getUTCDate() + offset);
  const friday = day.toISOString().slice(0, 10);
  day.setUTCDate(day.getUTCDate() + 1);
  return { friday, saturday: day.toISOString().slice(0, 10) };
}

export type SabbathSunset = { town: RwandaTown; friday: string; saturday: string; begins: string; ends: string };
export async function getSabbathSunset(town: RwandaTown, now = new Date()): Promise<SabbathSunset> {
  const location = RWANDA_TOWNS[town];
  const dates = sabbathDates(now);
  async function read(date: string) {
    const params = new URLSearchParams({ lat: String(location.lat), lng: String(location.lng), date, tz: "Africa/Kigali" });
    const response = await fetch(`https://api.sunrise-sunset.org/v2?${params}`, { next: { revalidate: 86400 }, signal: AbortSignal.timeout(8000) });
    if (!response.ok) throw new Error("Sunset service unavailable");
    const payload = await response.json() as { sunset?: unknown };
    if (typeof payload.sunset !== "string" || !Number.isFinite(Date.parse(payload.sunset))) throw new Error("Invalid sunset response");
    return payload.sunset;
  }
  const [begins, ends] = await Promise.all([read(dates.friday), read(dates.saturday)]);
  if (now.getTime() >= Date.parse(ends)) return getSabbathSunset(town, new Date(now.getTime() + 86400000));
  return { town, ...dates, begins, ends };
}
