type Rights = { status?: string; evidenceUrl?: string; appRedistribution?: boolean; coverRedistribution?: boolean; sharingAllowed?: boolean;
  authorization?: { type?: string; confirmedBy?: string; confirmedAt?: string; record?: string } };
export function canDistributePublication(edition: { rights?: Rights }): boolean {
  const rights = edition.rights;
  if (!rights || !["authorized", "public-domain"].includes(rights.status ?? "") || rights.appRedistribution !== true) return false;
  const confirmation = rights.authorization;
  if (rights.status === "authorized" && confirmation?.type === "owner-confirmation" &&
      confirmation.confirmedBy === "application-owner" && /^\d{4}-\d{2}-\d{2}$/.test(confirmation.confirmedAt ?? "") &&
      confirmation.record === "docs/publication-authorization.md") return true;
  try { return new URL(rights.evidenceUrl ?? "").protocol === "https:"; } catch { return false; }
}
export function canDistributeCover(edition: { rights?: Rights }): boolean {
  return canDistributePublication(edition) && edition.rights?.coverRedistribution === true;
}
