import * as catalogue from "../content/locations/cities.json";
import { RWANDA_TOWNS, type SunsetPlace } from "./sunset";

let locations: Map<string, SunsetPlace> | undefined;
export function sunsetPlace(id: string): SunsetPlace | undefined {
  if (Object.hasOwn(RWANDA_TOWNS, id)) {
    const place = RWANDA_TOWNS[id as keyof typeof RWANDA_TOWNS];
    return { id, ...place, timeZone: "Africa/Kigali", country: "Rwanda" };
  }
  locations ??= new Map(catalogue.cities.map(row => [String(row[0]), {
    id: String(row[0]), name: String(row[1]), country: catalogue.countries[row[3] as keyof typeof catalogue.countries] ?? String(row[3]),
    lat: Number(row[5]), lng: Number(row[6]), timeZone: String(row[7]),
  }]));
  return locations.get(id);
}
