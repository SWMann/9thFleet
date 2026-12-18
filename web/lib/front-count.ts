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
