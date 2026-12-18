"use client";

import { usePathname } from "next/navigation";
import { site } from "@/lib/site";

/** The page's reference, made from its address: /ranks is 9F/RANKS, the front page is 9F/INDEX. */
export function pageReference(path: string): string {
  const parts = path
    .split("/")
    .filter(Boolean)
    .slice(0, 2)
    .map((part) => (/^[0-9a-f-]{20,}$/i.test(part) ? "REC" : part.toUpperCase()));
  return ["9F", ...(parts.length > 0 ? parts : ["INDEX"])].join("/");
}

/** Pages for the fleet's own people: signed-in members, staff and admins. */
const fleetOnly = ["/admin", "/profile", "/staff", "/order-of-battle", "/operations", "/ships", "/routine-orders", "/apply"];

/** Who a page is for: everyone, or the fleet's own people. */
export function releaseOf(path: string): string {
  return fleetOnly.some((start) => path === start || path.startsWith(`${start}/`)) ? "Fleet use" : "Public release";
}

/**
 * The document-control line under the bar at the top, as a fleet publication
 * carries: who issues it, its reference and who it is for.
 */
export function DocStrip() {
  const path = usePathname() ?? "/";
  return (
    <div className="docstrip" aria-hidden="true">
      <div className="wrap docstrip-row">
        <span>UEE Navy · {site.shortName} · {site.formation}</span>
        <span className="docstrip-ref">Ref {pageReference(path)}</span>
        <span className="docstrip-release">{releaseOf(path)}</span>
      </div>
    </div>
  );
}
