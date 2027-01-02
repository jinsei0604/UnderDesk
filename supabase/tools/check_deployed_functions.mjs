// 本番の Edge Functions の読み取りだけの確認（2026-10-20、デプロイの前後で同じものを流す）。
// 接続先と公開用の鍵は supabase_poc.local.env から読む。値は出力しない（状態コード・項目の名前・件数だけ）。
// 書き込む関数は呼ばない。Steam の ticket が要る関数は、ticket 無し・形だけの ticket で入口の振る舞いだけを見る
// （Steam の確認で止まり、DB には届かない。2026-10-23 から、戦闘チケット・結果・認定の一覧の関数も同じ形で見る）。
// 実行（リポジトリの直下）: node supabase/tools/check_deployed_functions.mjs [出力.json]
import fs from "node:fs";

const env = Object.fromEntries(
  fs.readFileSync("supabase_poc.local.env", "utf8").split(/\r?\n/)
    .filter((l) => l.includes("=") && !l.trim().startsWith("#"))
    .map((l) => [l.slice(0, l.indexOf("=")).trim(), l.slice(l.indexOf("=") + 1).trim()]),
);
const URL_BASE = env.SUPABASE_URL;
const KEY = env.SUPABASE_PUBLISHABLE_KEY;
if (!URL_BASE || !KEY) throw new Error("config missing");
const STEAM_ID_LIKE = /765611\d{11}/;

async function call(label, path, { method = "GET", body, key = KEY } = {}) {
  const res = await fetch(`${URL_BASE}${path}`, {
    method,
    headers: { apikey: key, Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* not json */ }
  const entry = {
    label, status: res.status,
    keys: json && typeof json === "object" && !Array.isArray(json) ? Object.keys(json).sort() : (Array.isArray(json) ? ["<array>"] : []),
    bosses: json && Array.isArray(json.bosses) ? json.bosses.length : undefined,
    rows: Array.isArray(json) ? json.length : undefined,
    error_kind: json && json.error_kind ? json.error_kind : undefined,
    leaks_steam_id: STEAM_ID_LIKE.test(text) || text.includes("owner_steam_id") || text.includes("challenger_steam_id"),
  };
  console.log(JSON.stringify(entry));
  return entry;
}

const fn = (name) => `/functions/v1/${name}`;
const out = [];
// 読み取りの関数（正しい公開用の鍵）
out.push(await call("list-bosses", fn("list-bosses?limit=5")));
out.push(await call("list-bosses mode=simple", fn("list-bosses?limit=5&mode=simple")));
out.push(await call("list-bosses old cursor", fn(`list-bosses?limit=5&cursor=${encodeURIComponent(Buffer.from(JSON.stringify({ p: 1760000000000, i: "00000000-0000-4000-8000-000000000000" })).toString("base64url"))}`)));
out.push(await call("list-popular-bosses", fn("list-popular-bosses?limit=5")));
out.push(await call("list-hard-bosses", fn("list-hard-bosses?limit=5")));
out.push(await call("search-bosses", fn(`search-bosses?q=${encodeURIComponent("zz-check")}`)));
out.push(await call("random-boss", fn("random-boss")));
out.push(await call("get-boss missing id", fn("get-boss?id=00000000-0000-4000-8000-000000000000")));
out.push(await call("get-boss invalid id", fn("get-boss?id=not-a-uuid")));
// Steam の ticket が要る関数（入口だけ）
out.push(await call("list-unchallenged no ticket", fn("list-unchallenged-bosses"), { method: "POST", body: {} }));
out.push(await call("list-unchallenged fake ticket", fn("list-unchallenged-bosses"), { method: "POST", body: { ticket: "aabbcc", limit: 5 } }));
const NO_ID = "00000000-0000-4000-8000-000000000000";
out.push(await call("record-challenge-attempt no ticket", fn("record-challenge-attempt"), { method: "POST", body: {} }));
out.push(await call("issue-battle-ticket no ticket", fn("issue-battle-ticket"), { method: "POST", body: {} }));
out.push(await call("issue-battle-ticket fake ticket", fn("issue-battle-ticket"), { method: "POST", body: { ticket: "aabbcc", boss_id: NO_ID } }));
out.push(await call("submit-battle-result no ticket", fn("submit-battle-result"), { method: "POST", body: {} }));
out.push(await call("submit-battle-result fake ticket", fn("submit-battle-result"), { method: "POST", body: { ticket: "aabbcc", results: [], next_ticket_boss_id: NO_ID } }));
out.push(await call("list-my-hard-awards fake ticket", fn("list-my-hard-awards"), { method: "POST", body: { ticket: "aabbcc" } }));
out.push(await call("record-challenge-clear fake ticket", fn("record-challenge-clear"), { method: "POST", body: { ticket: "aabbcc", boss_id: NO_ID } }));
// 体験版（2026-10-28）と15体の制限（2026-10-29〜30）。デプロイの前は demo-challenge-status が 404、edition=demo は無視される
out.push(await call("list-bosses edition=demo", fn("list-bosses?limit=5&edition=demo")));
out.push(await call("search-bosses edition=demo", fn(`search-bosses?q=${encodeURIComponent("zz-check")}&edition=demo`)));
out.push(await call("get-boss missing id edition=demo", fn("get-boss?id=00000000-0000-4000-8000-000000000000&edition=demo")));
out.push(await call("demo-challenge-status no ticket", fn("demo-challenge-status"), { method: "POST", body: {} }));
out.push(await call("demo-challenge-status fake ticket", fn("demo-challenge-status"), { method: "POST", body: { ticket: "aabbcc" } }));
// 公開の入口（2026-12-07 の禁止語・作者の画像）。どちらも入力の確認か Steam の確認で止まり、DB には書かない。
// デプロイの前は set-author-avatar が 404
out.push(await call("publish-boss no ticket", fn("publish-boss"), { method: "POST", body: {} }));
out.push(await call("set-author-avatar no ticket", fn("set-author-avatar"), { method: "POST", body: {} }));
out.push(await call("set-author-avatar bad picture", fn("set-author-avatar"), { method: "POST", body: { ticket: "aabbcc", author_avatar: "Not Valid!" } }));
out.push(await call("set-author-avatar fake ticket", fn("set-author-avatar"), { method: "POST", body: { ticket: "aabbcc", author_avatar: "lion" } }));
// いいね・通報・記録・名簿（2027-01-02）。デプロイの前は 404。チケットの要る action は Steam の確認で止まり、DB には書かない
out.push(await call("list-liked-bosses", fn("list-liked-bosses?limit=5")));
out.push(await call("social letter_totals", fn("social"), { method: "POST", body: { action: "letter_totals" } }));
out.push(await call("social boss_records (no ticket)", fn("social"), { method: "POST", body: { action: "boss_records", boss_id: NO_ID } }));
out.push(await call("social like no ticket", fn("social"), { method: "POST", body: { action: "like", boss_id: NO_ID, liked: true } }));
out.push(await call("social like fake ticket", fn("social"), { method: "POST", body: { action: "like", ticket: "aabbcc", boss_id: NO_ID, liked: true } }));
// 違う鍵（JWT の確認が効いているか）
const BAD = "sb_publishable_this_key_does_not_exist_0000";
out.push(await call("list-bosses bad key", fn("list-bosses?limit=5"), { key: BAD }));
out.push(await call("get-boss bad key", fn("get-boss?id=00000000-0000-4000-8000-000000000000"), { key: BAD }));
// 表を直接読めないか（公開範囲）
out.push(await call("REST bosses (direct)", "/rest/v1/bosses?select=id,owner_steam_id&limit=1"));
out.push(await call("REST boss_challenge_records (direct)", "/rest/v1/boss_challenge_records?select=boss_id,challenger_steam_id&limit=1"));
out.push(await call("REST boss_battle_tickets (direct)", "/rest/v1/boss_battle_tickets?select=id&limit=1"));
out.push(await call("REST demo_challenge_slots (direct)", "/rest/v1/demo_challenge_slots?select=steam_id&limit=1"));
out.push(await call("REST moderation_blocks (direct)", "/rest/v1/moderation_blocks?select=kind,target&limit=1"));
out.push(await call("RPC claim_demo_challenge_slot (direct)", "/rest/v1/rpc/claim_demo_challenge_slot", { method: "POST", body: { p_boss_id: NO_ID, p_steam_id: "1" } }));
for (const table of ["boss_likes", "boss_reports", "player_profiles", "letter_clears"]) out.push(await call(`REST ${table} (direct)`, `/rest/v1/${table}?select=*&limit=1`));
out.push(await call("RPC letter_totals (direct)", "/rest/v1/rpc/letter_totals", { method: "POST", body: {} }));
if (process.argv[2]) fs.writeFileSync(process.argv[2], JSON.stringify(out, null, 2));
