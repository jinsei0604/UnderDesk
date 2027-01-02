// 2027-01-02 — 挑戦の棚「いいね」: いいねが多い順（同じ数なら新しい順）。1つも付いていないボスは出さない。
// list-popular-bosses と同じく本人確認は要らない。数は bosses.like_count（set_boss_like() が数える）なので、絞り込み・並べ替え・
// 件数の打ち切りは DB に任せ、カードに要る列だけを読む。

import { RealSupabaseRestClient, SupabaseRestClient } from "../_shared/supabase_rest_client.ts";
import { loadChallengeStats } from "../_shared/boss_card_fields.ts";
import { BossSummaryDbRow, dbError, jsonResponse, modeCondition, publicBossQuery, requestedMode, toPublicRow } from "../_shared/public_boss_query.ts";
import { demoCondition, requestedDemo } from "../_shared/edition.ts";

const DEFAULT_LIMIT = 20;
const MAX_LIMIT = 50;

export async function handleListLikedBosses(req: Request, db: SupabaseRestClient): Promise<Response> {
  if (req.method !== "GET") return jsonResponse({ ok: false, error_kind: "invalid_method", message: "GET only" }, 405);
  const url = new URL(req.url);
  const requested = Number(url.searchParams.get("limit") ?? DEFAULT_LIMIT);
  const limit = Number.isFinite(requested) && requested >= 1 ? Math.min(Math.floor(requested), MAX_LIMIT) : DEFAULT_LIMIT;
  const mode = requestedMode(url);
  const conditions = ["like_count.gt.0"];
  if (mode !== null) conditions.push(modeCondition(mode));
  if (requestedDemo(url)) conditions.push(demoCondition());
  const found = await db.select<BossSummaryDbRow>("bosses", publicBossQuery(conditions, `order=like_count.desc,published_at.desc,id.asc&limit=${limit}`));
  if (!found.ok) return dbError(found);
  const stats = await loadChallengeStats(db, found.rows.map((row) => String(row.id)));
  if (!stats.ok) return dbError(stats);
  return jsonResponse({ ok: true, bosses: found.rows.map((row) => toPublicRow(row, stats.stats.get(String(row.id))!)) }, 200);
}

if (import.meta.main) {
  Deno.serve(async (req: Request) => {
    const db = new RealSupabaseRestClient(Deno.env.get("SUPABASE_URL") ?? "", Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "");
    return await handleListLikedBosses(req, db);
  });
}
