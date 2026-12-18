/** Counting open posts, kept apart from the database so it can be tested. */

export type UnitRow = { id: string; parent_id: string | null; opens_at_stage: number };
export type PostRow = { unit_id: string; kind: string; opens_at_stage: number };

/** How many primary posts are open at a stage. A post opens no sooner than the units above it. */
export function postsOpenAt(stage: number, units: UnitRow[], posts: PostRow[]): number {
  const byId = new Map(units.map((unit) => [unit.id, unit]));
  const opensAt = (id: string | null, seen = new Set<string>()): number => {
    const unit = id ? byId.get(id) : undefined;
    if (!unit || seen.has(unit.id)) return 1;
    seen.add(unit.id);
    return Math.max(unit.opens_at_stage, opensAt(unit.parent_id, seen));
  };
  return posts.filter((post) => post.kind === "primary" && Math.max(post.opens_at_stage, opensAt(post.unit_id)) <= stage).length;
}

export type ChartUnitRow = UnitRow & { name: string; kind: string };

/** A unit on the front page's chart: its name, its kind, its open primary posts and the units under it. */
export type ChartUnit = { id: string; name: string; kind: string; posts: number; under: ChartUnit[] };

/**
 * The units open at a stage, as a tree from the top, each with the primary posts
 * open in it. A unit opens no sooner than the units above it. Units are in the
 * order given.
 */
export function chartAt(stage: number, units: ChartUnitRow[], posts: PostRow[]): ChartUnit[] {
  const byId = new Map(units.map((unit) => [unit.id, unit]));
  const opensAt = (id: string | null, seen = new Set<string>()): number => {
    const unit = id ? byId.get(id) : undefined;
    if (!unit || seen.has(unit.id)) return 1;
    seen.add(unit.id);
    return Math.max(unit.opens_at_stage, opensAt(unit.parent_id, seen));
  };
  const open = units.filter((unit) => opensAt(unit.id) <= stage);
  const build = (parent: string | null, seen: Set<string>): ChartUnit[] =>
    open
      .filter((unit) => unit.parent_id === parent && !seen.has(unit.id))
      .map((unit) => ({
        id: unit.id,
        name: unit.name,
        kind: unit.kind,
        posts: posts.filter(
          (post) => post.unit_id === unit.id && post.kind === "primary" && post.opens_at_stage <= stage,
        ).length,
        under: build(unit.id, new Set([...seen, unit.id])),
      }));
  return build(null, new Set());
}
