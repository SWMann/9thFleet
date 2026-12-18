/**
 * Addresses of the roles pages that have moved. When the responsibility
 * matrix came onto the site, its names replaced some of the first ones:
 * Helmsman became Helm, the Fighters area became Pilot. A link to an old
 * address is sent on to the new one, so nothing that pointed at a role is
 * lost.
 *
 * Only those two changes are kept here. An admin who renames an address under
 * Structure breaks links to the old one, as its form says.
 */

const areas: Record<string, string> = {
  command: "naval-command",
  signals: "signaller",
  helm: "support",
  "ship-security": "security",
  fighters: "pilot",
  "staff-duties": "staff",
};

const roles: Record<string, string> = {
  helmsman: "helm",
  "tactical-officer": "officer-of-the-watch",
  "chief-of-the-boat": "coxswain",
  "gunnery-chief": "lead-gunner",
  "senior-engineer": "lead-engineer",
  "flight-deck-chief": "lead-deck-crew",
  "deck-hand": "deck-crew",
  "flight-lead": "flight-leader",
  "fighter-pilot": "pilot",
  // The framework's reserved words, 18 December 2026: Chief is a rung of a
  // trade's ladder and Lead comes first in a title.
  "deck-chief": "lead-deck-crew",
  "security-lead": "lead-security",
  "chief-of-signals": "chief-signaller",
  "chief-medical-officer": "fleet-medical-officer",
  "chief-signals-officer": "fleet-signals-officer",
};

/** Where an area's old address leads now, or null if it never moved. */
export const movedArea = (slug: string): string | null => areas[slug] ?? null;

/**
 * The address of the role an old address meant. A role that kept its name
 * while its area moved is its own answer. The Master-at-Arms of the first
 * order of battle became the Lead Security, and the matrix has a
 * Master-at-Arms of its own, so that name is only an old one when it comes
 * with the old area.
 */
export function movedRole(area: string, role: string): string {
  if (area === "ship-security" && role === "master-at-arms") return "lead-security";
  return roles[role] ?? role;
}
