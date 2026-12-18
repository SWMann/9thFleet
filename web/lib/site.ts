/** Facts the whole site shares. Change them here and every page follows. */
export const site = {
  name: "UEE 9th Fleet",
  shortName: "9th Fleet",
  formation: "Task Force Jericho",
  flagship: "UEES Nexus",
  motto: "Correct before fast",
  description:
    "A Star Citizen organisation that crews UEE Navy ships properly: one chain of command, correct radio procedure, and operations that start when the checks are done.",
  recruitmentOpens: "6 February 2027",
  /** The same day for a computer: the start of it, in UTC. */
  recruitmentOpensAt: "2027-02-06T00:00:00Z",
  /**
   * The stage the fleet is at, and how many posts that stage opens. Every page
   * reads both from the database. The front page shows these two only until the
   * database answers, or if it does not.
   */
  stage: 1,
  postsOpen: 11,
  /** Cloud Imperium asks every fan site to link to the official one. */
  officialSite: "https://robertsspaceindustries.com",
  /**
   * The fleet's own page on the official site and its Discord invitation. The
   * front page and the joining page link to each one that is filled in.
   */
  rsiOrganisation: "",
  discordInvite: "",
} as const;

/**
 * The address the site is served from, for links in share previews. The
 * hosting sets it; on a developer's machine it is the local address.
 */
export const siteUrl = process.env.VERCEL_PROJECT_PRODUCTION_URL
  ? `https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}`
  : "http://localhost:3000";

/**
 * Search engines stay out until launch. Set SITE_INDEXABLE=1 in the hosting
 * settings on launch day to let them in.
 */
export const indexable = process.env.SITE_INDEXABLE === "1";
