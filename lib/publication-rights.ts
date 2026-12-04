type Rights = { status?: string; evidenceUrl?: string; appRedistribution?: boolean; coverRedistribution?: boolean; sharingAllowed?: boolean };
export function canDistributePublication(edition: { rights?: Rights }): boolean {
  const rights = edition.rights;
  if (!rights || !["authorized", "public-domain"].includes(rights.status ?? "") || rights.appRedistribution !== true) return false;
  try { return new URL(rights.evidenceUrl ?? "").protocol === "https:"; } catch { return false; }
}
export function canDistributeCover(edition: { rights?: Rights }): boolean {
  return canDistributePublication(edition) && edition.rights?.coverRedistribution === true;
}
