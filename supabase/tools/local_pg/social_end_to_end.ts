// 2027-01-02 — いいね・通報・記録・挑戦状の名簿を、本物の Edge Function のコードと手元の PostgreSQL（README.md の手順、127.0.0.1:55432）で
// 通しで確かめる。PostgREST の代わりに psql で同じ形（引数は名前で渡す・表を返す関数は行の配列・それ以外は値そのもの）を返す。
// 本番の Supabase・Steam へは繋がない。SteamID・ボスは試験用の架空の値だけで、最後に消す。
// 実行: deno run --allow-run --allow-env supabase/tools/local_pg/social_end_to_end.ts（PostgreSQL の置き場は README.md のとおり。別の所なら PG_BIN）
import { handleSocial } from "../../functions/social/index.ts";
import { handleListLikedBosses } from "../../functions/list-liked-bosses/index.ts";
import { handleIssueBattleTicket } from "../../functions/issue-battle-ticket/index.ts";
import { handleSubmitBattleResult } from "../../functions/submit-battle-result/index.ts";
import { handleSetAuthorAvatar } from "../../functions/set-author-avatar/index.ts";
import { SteamTicketVerifier } from "../../functions/steam-auth/steam_ticket_verifier.ts";
import { RestResult, SupabaseRestClient } from "../../functions/_shared/supabase_rest_client.ts";
import { sendReportNotice } from "../../functions/_shared/report_notice.ts";

const PSQL = (Deno.env.get("PG_BIN") ?? "C:/src/tools/postgresql/17.6/pgsql/bin") + "/psql.exe";
const PORT = Deno.env.get("PG_PORT") ?? "55432";
const lit = (v: unknown) => v === null || v === undefined ? "null" : "'" + String(typeof v === "object" ? JSON.stringify(v) : v).replaceAll("'", "''") + "'";

async function sql(text: string): Promise<string> {
  // SQL は標準入力で渡す（Windows のコマンドの引数では日本語が壊れる）
  const child = new Deno.Command(PSQL, {
    args: ["-h", "127.0.0.1", "-p", PORT, "-U", "postgres", "-v", "ON_ERROR_STOP=1", "-q", "-t", "-A", "-f", "-"],
    env: { PGCLIENTENCODING: "UTF8" },
    stdin: "piped", stdout: "piped", stderr: "piped",
  }).spawn();
  const w = child.stdin.getWriter();
  await w.write(new TextEncoder().encode(text + ";\n"));
  await w.close();
  const out = await child.output();
  if (!out.success) throw new Error(new TextDecoder().decode(out.stderr));
  return new TextDecoder().decode(out.stdout).trim();
}

/** service_role の権限で動く、PostgREST と同じ形の読み書き（rpc と、bosses を読む select だけ）。 */
class LocalPg implements SupabaseRestClient {
  async rpc<T>(name: string, params: Record<string, unknown>): Promise<RestResult<T>> {
    try {
      const types = JSON.parse(await sql(`select json_build_object('set', p.proretset, 'args', (select json_object_agg(n, format_type(t, null)) from unnest(p.proargnames[1:p.pronargs], p.proargtypes::oid[]) as a(n, t)))
        from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = ${lit(name)}`));
      const args = Object.entries(params).map(([k, v]) => {
        const type = types.args?.[k];
        if (!type) throw new Error(`no argument ${k}`);
        return `${k} => ${Array.isArray(v) && type !== "jsonb" ? `array[${v.map(lit).join(",")}]::${type}` : `${lit(v)}::${type}`}`;
      });
      const call = `public.${name}(${args.join(", ")})`;
      const text = await sql(`set role service_role; select ${types.set ? `coalesce(json_agg(x), '[]') from (select * from ${call}) x` : `to_json(${call})`}`);
      const parsed = text === "" ? [] : JSON.parse(text);
      return { ok: true, rows: (Array.isArray(parsed) ? parsed : [parsed]) as T[], status: 200 };
    } catch (e) {
      return { ok: false, rows: [], status: 400, errorMessage: String(e) };
    }
  }
  async select<T>(table: string, query: string): Promise<RestResult<T>> {
    if (table === "boss_challenge_records") return { ok: true, rows: [], status: 200 };
    const q = decodeURIComponent(query);
    const limit = Number(q.match(/limit=(\d+)/)?.[1] ?? 1000);
    const order = q.match(/order=([^&]+)/)?.[1].replaceAll(".desc", " desc").replaceAll(".asc", "") ?? "id";
    const id = q.match(/^id=eq\.([0-9a-f-]{36})&/)?.[1];
    const where = (q.includes("like_count.gt.0") ? "is_published and like_count > 0" : "is_published") + (id ? ` and id = ${lit(id)}` : "");
    const text = await sql(`set role service_role; select coalesce(json_agg(x), '[]') from (select id, boss_name, author_name, author_avatar, like_count, published_at, revision, 'simple' as creator_mode, 'appearance_slime' as appearance_id from public.bosses where ${where} order by ${order} limit ${limit}) x`);
    return { ok: true, rows: JSON.parse(text) as T[], status: 200 };
  }
  insert<T>(): Promise<RestResult<T>> {
    throw new Error("not used");
  }
  async update<T>(table: string, filter: string, patch: Record<string, unknown>): Promise<RestResult<T>> {
    const [, column, value] = filter.match(/^(\w+)=eq\.(.+)$/)!;
    const text = await sql(`set role service_role; with u as (update public.${table} set ${Object.entries(patch).map(([k, v]) => `${k} = ${lit(v)}`).join(", ")} where ${column} = ${lit(decodeURIComponent(value))} returning id) select coalesce(json_agg(u), '[]') from u`);
    return { ok: true, rows: JSON.parse(text) as T[], status: 200 };
  }
}

const OWNER = "76561190000004100", A = "76561190000004101", B = "76561190000004102", C = "76561190000004103";
const db = new LocalPg();
const as = (steamid: string) => new SteamTicketVerifier({
  client: { authenticateUserTicket: () => Promise.resolve({ status: 200, body: JSON.stringify({ response: { params: { result: "OK", steamid } } }) }) },
  publisherWebApiKey: "dummy-test-key",
});
// deno-lint-ignore no-explicit-any
type Json = any;
let checks = 0;
function check(label: string, actual: unknown, expected: unknown): void {
  checks += 1;
  if (JSON.stringify(actual) !== JSON.stringify(expected)) throw new Error(`NG ${label}\n  actual   ${JSON.stringify(actual)}\n  expected ${JSON.stringify(expected)}`);
}
const post = (name: string, body: unknown) => new Request(`http://localhost/${name}`, { method: "POST", body: JSON.stringify(body) });
// 通報の知らせ: 行き先は架空で、送る代わりに中身をためる（Discord へは出ない）
const notices: Json[] = [];
let noticeWork: Promise<unknown> = Promise.resolve();
async function social(who: string, body: Record<string, unknown>): Promise<Json> {
  const text = await (await handleSocial(post("social", { ticket: who === "" ? undefined : "aabb", ...body }), as(who === "" ? "0" : who), db, 480, (report) => {
    noticeWork = sendReportNotice("https://discord.com/api/webhooks/1/e2e", db, report, (_url, notice) => Promise.resolve(notices.push(notice) && 204));
  })).text();
  if (/7656119/.test(text)) throw new Error("NG SteamID in the answer");
  return JSON.parse(text);
}

const boss = (await sql(`insert into public.bosses (owner_steam_id, boss_name, schema_version, payload, battle_hash, idempotency_key, is_published, published_at) values ('${OWNER}', 'e2e', 1, '{}', repeat('e', 64), 'e2e-' || gen_random_uuid(), true, now()) returning id`)).split("\n")[0];
try {
  check("like", await social(A, { action: "like", boss_id: boss, liked: true }), { ok: true, status: "ok", likes: 1 });
  check("like again", await social(A, { action: "like", boss_id: boss, liked: true }), { ok: true, status: "same", likes: 1 });
  check("like by another player", (await social(B, { action: "like", boss_id: boss, liked: true })).likes, 2);
  check("own boss", (await social(OWNER, { action: "like", boss_id: boss, liked: true })).error_kind, "own");
  check("my likes", await social(OWNER, { action: "my_likes" }), { ok: true, likes: { [boss]: 2 } });
  const shelf: Json = await (await handleListLikedBosses(new Request("http://localhost/list-liked-bosses?limit=5"), db)).json();
  check("liked shelf", [shelf.ok, shelf.bosses[0].id, shelf.bosses[0].likes], [true, boss, 2]);
  check("report", [(await social(A, { action: "report", boss_id: boss, reason: "words" })).status, (await social(A, { action: "report", boss_id: boss, reason: "other" })).status], ["received", "already"]);
  await noticeWork;
  check("report notice", notices.map((n) => n.content), [`通報が届きました\nボス：\`e2e\` 公開ID ${boss.slice(0, 8)}\n理由：不快な名前や言葉`]);

  // 本当の流れ: 戦闘チケット → 結果（turns・profile つき）→ 記録
  const fight = async (who: string, turns: number, profile: Record<string, unknown>) => {
    const ticket: Json = await (await handleIssueBattleTicket(post("issue-battle-ticket", { ticket: "aabb", boss_id: boss }), as(who), db, 480)).json();
    const result = { boss_id: boss, battle_ticket: ticket.battle_ticket, result_id: crypto.randomUUID(), outcome: "clear", turns };
    return (await handleSubmitBattleResult(post("submit-battle-result", { ticket: "aabb", results: [result], profile }), as(who), db, 480)).json();
  };
  check("result A", (await fight(A, 12, { name: "エー", avatar: "musha", show_records: true })).results[0].status, "counted");
  check("result B", (await fight(B, 7, { name: "ビー", avatar: "", show_records: true })).results[0].status, "counted");
  await fight(A, 9, { name: "エー", avatar: "musha", show_records: true });
  let records = await social(A, { action: "boss_records", boss_id: boss });
  check("records", [records.total, records.first.map((r: Json) => [r.rank, r.name, r.turns, r.me]), records.fast.map((r: Json) => [r.rank, r.name, r.turns]), records.mine.rank, records.mine.rank_turns], [
    2, [[1, "エー", 9, true], [2, "ビー", 7, false]], [[1, "ビー", 7], [2, "エー", 9]], 1, 2]);
  const hidden: Json = await (await handleSetAuthorAvatar(post("set-author-avatar", { ticket: "aabb", author_avatar: "wolf", show_records: false }), as(B), db, 480)).json();
  check("のせない", [hidden.ok, hidden.profile_saved], [true, true]);
  records = await social("", { action: "boss_records", boss_id: boss });
  check("records without B", [records.total, records.first.length, records.mine], [2, 1, null]);
  check("B sees the own row only", (await social(B, { action: "boss_records", boss_id: boss })).mine.hidden, true);
  // 名前を送らない前の版の人: 人数だけ数えて並べない。本人には自分の行が見える
  check("result of an old version", (await fight(C, 5, {})).results[0].status, "counted");
  records = await social(A, { action: "boss_records", boss_id: boss });
  check("old versions are only counted", [records.total, records.first.map((r: Json) => r.name), records.fast.map((r: Json) => r.name)], [3, ["エー"], ["エー"]]);
  records = await social(C, { action: "boss_records", boss_id: boss });
  check("the own row of an old version", [records.total, records.first.length, records.mine.rank, records.mine.hidden], [3, 2, 2, undefined]);

  // 挑戦状
  const sync = await social(A, { action: "letter_sync", letters: [{ id: "zz_a", turns: 10 }, { id: "zz_b", turns: 14 }], profile: { name: "エー" } });
  check("letters", [sync.saved, sync.totals.zz_a], [["zz_a", "zz_b"], 1]);
  await social(B, { action: "letter_sync", letters: [{ id: "zz_a", turns: 8 }] });
  check("letter board", (await social(A, { action: "letter_records", letters: ["zz_a"] })).total, 2);
  check("both letters", (await social(A, { action: "letter_records", letters: ["zz_a", "zz_b"] })).fast.map((r: Json) => [r.name, r.turns]), [["エー", 24]]);
  check("totals", (await social("", { action: "letter_totals" })).totals.zz_a, 2);
  console.log(`social end to end: 合格 ${checks}件`);
} finally {
  await sql(`delete from public.bosses where owner_steam_id = '${OWNER}'; delete from public.letter_clears where letter_id like 'zz_%'; delete from public.player_profiles where steam_id in ('${A}', '${B}', '${C}', '${OWNER}')`);
}
