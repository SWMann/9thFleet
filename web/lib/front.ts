import "server-only";
import { createClient } from "@supabase/supabase-js";
import { connection } from "next/server";
import { cache } from "react";
import { chartAt, postsOpenAt, type ChartUnit, type ChartUnitRow, type PostRow } from "@/lib/front-count";
import { site } from "@/lib/site";
import { supabaseEnv } from "@/lib/supabase/env";

export type FrontFigures = { stage: number; postsOpen: number; chart?: ChartUnit[] };

/**
 * The two figures on the front page that change as the fleet grows, read from
 * the records when the page is asked for. With no database, or one that does
 * not answer, the page shows the figures written in lib/site.ts.
 */
export const getFrontFigures = cache(async (): Promise<FrontFigures> => {
  const written = { stage: site.stage, postsOpen: site.postsOpen };
  await connection();
  if (!supabaseEnv) return written;
  const supabase = createClient(supabaseEnv.url, supabaseEnv.key, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
  const [settings, units, posts] = await Promise.all([
    supabase.from("fleet_settings").select("current_stage").maybeSingle(),
    supabase.from("units").select("id, parent_id, opens_at_stage, name, kind").order("sort_order").order("name"),
    supabase.from("positions").select("unit_id, kind, opens_at_stage"),
  ]);
  if (settings.error || units.error || posts.error || !settings.data) return written;
  const stage = settings.data.current_stage as number;
  const unitRows = (units.data ?? []) as ChartUnitRow[];
  const postRows = (posts.data ?? []) as PostRow[];
  return { stage, postsOpen: postsOpenAt(stage, unitRows, postRows), chart: chartAt(stage, unitRows, postRows) };
});
