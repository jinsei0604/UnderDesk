// 公開されたボスの管理者の道具（2026-12-07、発売前の不適切なボス対策）。
//
// 使い方（リポジトリの直下で。Supabase CLI がこのプロジェクトにつながっている＝supabase link 済みであること）:
//   node supabase/tools/moderate_bosses.mjs recent [日数]          最近公開されたボス（既定は3日）。公開できない言葉が入っていれば「★」
//   node supabase/tools/moderate_bosses.mjs find <文字>            ボス名・作者名・作者メッセージ・公開ID で探す（非公開も含む）
//   node supabase/tools/moderate_bosses.mjs show <公開ID>          1体の文字（技の名前まで）と状態
//   node supabase/tools/moderate_bosses.mjs hide <公開ID> [理由]   非公開にし、作者が公開し直せないように止める
//   node supabase/tools/moderate_bosses.mjs restore <公開ID>       hide を取り消して公開に戻す
//   node supabase/tools/moderate_bosses.mjs ban <公開ID> [理由]    そのボスの作者のボスを全部非公開にし、新しい公開も止める
//   node supabase/tools/moderate_bosses.mjs unban <公開ID>         ban を取り消す（ボスは非公開のまま。作者がまた公開できるようになる）
//   node supabase/tools/moderate_bosses.mjs blocks                 止めているボス・アカウントの一覧
//   node supabase/tools/moderate_bosses.mjs reports [all]          通報されたボス（まだ見ていない分。all は対応済みも）
//   node supabase/tools/moderate_bosses.mjs handled <公開ID>       そのボスの通報を「対応済み」にする（ボスはそのまま）
// 公開ID は、ゲームのボスの詳細に出る8文字（ボスの id の先頭）。もっと長く書いてもよい。
//
// 決まり:
// - SteamID・接続先・鍵は表示しない。アカウントは「そのボスの作者」として扱う（ban・unban はボスの公開ID で指す）。
// - 書き込み（hide・restore・ban・unban）は1つの transaction で行う。ボスの行や挑戦の記録は消さない。
// - 公開できない言葉の判定は publish-boss と同じ物（supabase/functions/_shared/moderation.ts）を使う。
// - 止めた記録は表 public.moderation_blocks（migration 20261207000000）。publish-boss がこれを読んで公開を断る。
// CLI の場所は環境変数 SUPABASE_CLI で変えられる（既定は C:/src/tools/supabase/supabase.exe、無ければ PATH の supabase）。

import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { findBlockedWord } from "../functions/_shared/moderation.ts";

const REPO_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const DEFAULT_CLI = "C:/src/tools/supabase/supabase.exe";
const CLI = process.env.SUPABASE_CLI ?? (existsSync(DEFAULT_CLI) ? DEFAULT_CLI : "supabase");

function fail(message) {
  console.error(message);
  process.exit(1);
}

/** SQL の文字列。' を2つにする（standard_conforming_strings が on の前提＝Supabase の既定）。 */
export function lit(text) {
  const s = String(text);
  if (s.includes("\0")) fail("使えない文字が入っています");
  return "'" + s.replaceAll("'", "''") + "'";
}

/** 読み取り・書き込みの SQL を流して、行の配列を返す。 */
export function query(sql) {
  const r = spawnSync(CLI, ["db", "query", "--linked", "-o", "json", sql], { cwd: REPO_ROOT, encoding: "utf8", maxBuffer: 64 * 1024 * 1024 });
  if (r.error) fail(`Supabase CLI を起動できません: ${r.error.message}`);
  const out = r.stdout ?? "";
  const start = out.indexOf("{");
  const end = out.lastIndexOf("}");
  if (r.status !== 0 || start < 0 || end < start) {
    // CLI の失敗の文（SQL の誤りなど）。接続先・鍵は CLI が出さない
    fail(`問い合わせに失敗しました:\n${(r.stderr ?? "").split("\n").filter((l) => !l.includes("new version") && !l.includes("recommend updating")).join("\n").trim()}`);
  }
  const parsed = JSON.parse(out.slice(start, end + 1));
  return Array.isArray(parsed.rows) ? parsed.rows : [];
}

/** 公開ID（先頭8文字以上）を確かめて、SQL の条件にする。 */
function idCondition(publicId) {
  const p = String(publicId ?? "").trim().toLowerCase();
  if (!/^[0-9a-f]{8}[0-9a-f-]{0,28}$/.test(p)) fail(`公開ID は英数字8文字以上で書いてください: ${publicId ?? ""}`);
  return `b.id::text like ${lit(p + "%")}`;
}

export const BOSS_COLUMNS = `
  left(b.id::text, 8) as public_id,
  b.boss_name,
  b.author_name,
  coalesce(b.payload->'draft_fields'->>'author_notes', '') as author_notes,
  b.is_published,
  coalesce(b.published_edition, '') as edition,
  coalesce(b.payload->'draft_fields'->>'creator_mode', '') as mode,
  to_char(b.published_at at time zone 'Asia/Tokyo', 'YYYY-MM-DD HH24:MI') as published_jst,
  exists (select 1 from public.moderation_blocks m where m.kind = 'boss' and m.target = b.id::text) as boss_blocked,
  exists (select 1 from public.moderation_blocks m where m.kind = 'owner' and m.target = b.owner_steam_id) as owner_blocked`;

/** 公開ID で1体だけを選ぶ（0体・2体以上なら止まる）。 */
function oneBoss(publicId) {
  const rows = query(`select ${BOSS_COLUMNS}, b.id::text as full_id from public.bosses b where ${idCondition(publicId)} order by b.published_at desc nulls last limit 5`);
  if (rows.length === 0) fail(`公開ID ${publicId} のボスは見つかりません`);
  if (rows.length > 1) {
    printBosses(rows);
    fail("同じ先頭のボスが複数あります。公開ID をもっと長く書いてください（上の一覧から）");
  }
  return rows[0];
}

function cut(text, n) {
  const s = String(text ?? "").replace(/\s+/g, " ");
  return s.length > n ? s.slice(0, n - 1) + "…" : s;
}

function stateOf(row) {
  const parts = [row.is_published ? "公開中" : "非公開"];
  if (row.boss_blocked) parts.push("ボスを停止");
  if (row.owner_blocked) parts.push("作者を停止");
  return parts.join("・");
}

function printBosses(rows) {
  if (rows.length === 0) {
    console.log("（該当なし）");
    return;
  }
  for (const r of rows) {
    const word = findBlockedWord(`${r.boss_name}\n${r.author_name}\n${r.author_notes}`);
    const mark = word !== null ? `★「${word}」 ` : "";
    console.log(`${mark}${r.public_id}  ${r.published_jst ?? "-"}  [${stateOf(r)}${r.edition ? "・" + r.edition : ""}]  ${cut(r.boss_name, 24)}  作者: ${cut(r.author_name, 20)}`);
    if (r.author_notes) console.log(`          メッセージ: ${cut(r.author_notes, 70)}`);
  }
  console.log(`（${rows.length}件。★ は公開できない言葉が入っている物）`);
}

function cmdRecent(daysArg) {
  const days = daysArg === undefined ? 3 : Number(daysArg);
  if (!Number.isInteger(days) || days < 1 || days > 365) fail("日数は 1〜365 の整数で書いてください");
  printBosses(query(`select ${BOSS_COLUMNS} from public.bosses b where b.is_published and b.published_at > now() - interval '${days} days' order by b.published_at desc limit 500`));
}

function cmdFind(text) {
  if (!text) fail("探す文字を書いてください");
  const like = lit("%" + text.replaceAll("\\", "\\\\").replaceAll("%", "\\%").replaceAll("_", "\\_") + "%");
  printBosses(query(`select ${BOSS_COLUMNS} from public.bosses b
    where b.boss_name ilike ${like} or b.author_name ilike ${like}
       or coalesce(b.payload->'draft_fields'->>'author_notes', '') ilike ${like}
       or b.id::text ilike ${like}
    order by b.published_at desc nulls last limit 100`));
}

function cmdShow(publicId) {
  const r = oneBoss(publicId);
  const skills = query(`select coalesce(s->>'name', '') as name from public.bosses b, jsonb_array_elements(coalesce(b.payload->'draft_fields'->'skills', '[]'::jsonb)) s where ${idCondition(publicId)}`);
  const others = query(`select count(*)::int as n, count(*) filter (where o.is_published)::int as published from public.bosses o where o.owner_steam_id = (select b.owner_steam_id from public.bosses b where ${idCondition(publicId)})`);
  console.log(`公開ID     : ${r.public_id}（${r.full_id}）`);
  console.log(`状態       : ${stateOf(r)}　版: ${r.edition || "-"}　モード: ${r.mode || "-"}　公開: ${r.published_jst ?? "-"}`);
  console.log(`ボス名     : ${r.boss_name}`);
  console.log(`作者名     : ${r.author_name}`);
  console.log(`メッセージ : ${r.author_notes}`);
  console.log(`技の名前   : ${skills.map((s) => s.name).filter((n) => n).join(" / ") || "-"}`);
  console.log(`同じ作者   : ${others[0]?.n ?? 0}体（公開中 ${others[0]?.published ?? 0}体）`);
  const word = findBlockedWord([r.boss_name, r.author_name, r.author_notes, ...skills.map((s) => s.name)].join("\n"));
  if (word !== null) console.log(`★ 公開できない言葉: 「${word}」`);
}

// --- 書き込みの SQL（どれも1文＝それだけで1つの transaction。check_moderate_bosses.mjs が本番の DB で当てて取り消して確かめる） ---

/** 非公開にして、作者が公開し直せないように止める。 */
export function sqlHide(fullId, reason) {
  return `with u as (update public.bosses set is_published = false where id = ${lit(fullId)}::uuid returning 1),
    i as (insert into public.moderation_blocks (kind, target, reason) values ('boss', ${lit(fullId)}, ${lit(reason ?? "")}) on conflict (kind, target) do nothing returning 1)
    select (select count(*) from u)::int as hidden`;
}

/** hide の取り消し: 止めた記録を消して公開に戻す。 */
export function sqlRestore(fullId) {
  return `with d as (delete from public.moderation_blocks where kind = 'boss' and target = ${lit(fullId)} returning 1),
    u as (update public.bosses set is_published = true where id = ${lit(fullId)}::uuid returning 1)
    select (select count(*) from u)::int as restored`;
}

/** そのボスの作者を止め、作者の公開中のボスを全部非公開にする。 */
export function sqlBan(fullId, reason) {
  return `with o as (select owner_steam_id from public.bosses where id = ${lit(fullId)}::uuid),
    i as (insert into public.moderation_blocks (kind, target, reason) select 'owner', o.owner_steam_id, ${lit(reason ?? "")} from o on conflict (kind, target) do nothing returning 1),
    h as (update public.bosses set is_published = false where is_published and owner_steam_id = (select owner_steam_id from o) returning 1)
    select (select count(*) from h)::int as hidden`;
}

/** ban の取り消し（ボスは非公開のまま）。 */
export function sqlUnban(fullId) {
  return `with d as (delete from public.moderation_blocks where kind = 'owner' and target = (select owner_steam_id from public.bosses where id = ${lit(fullId)}::uuid) returning 1)
    select (select count(*) from d)::int as removed`;
}

function cmdHide(publicId, reason) {
  const r = oneBoss(publicId);
  query(sqlHide(r.full_id, reason));
  console.log(`非公開にして止めました: ${r.public_id} ${r.boss_name}（作者は公開し直せません。取り消しは restore）`);
}

function cmdRestore(publicId) {
  const r = oneBoss(publicId);
  if (r.owner_blocked) fail("このボスの作者が止められています。先に unban してください");
  query(sqlRestore(r.full_id));
  console.log(`公開に戻しました: ${r.public_id} ${r.boss_name}`);
}

function cmdBan(publicId, reason) {
  const r = oneBoss(publicId);
  const hidden = query(sqlBan(r.full_id, reason));
  console.log(`作者を止めました（「${r.author_name}」、ボス ${r.public_id} の作者）。公開中だったボス ${hidden[0]?.n ?? "?"}体を非公開にしました。取り消しは unban`);
}

function cmdUnban(publicId) {
  const r = oneBoss(publicId);
  query(sqlUnban(r.full_id));
  console.log(`作者の停止を取り消しました（「${r.author_name}」）。ボスは非公開のまま（戻すなら restore）`);
}

function cmdBlocks() {
  const rows = query(`select m.kind, m.reason, to_char(m.created_at at time zone 'Asia/Tokyo', 'YYYY-MM-DD HH24:MI') as at_jst,
      case when m.kind = 'boss' then (select left(b.id::text, 8) || ' ' || b.boss_name from public.bosses b where b.id::text = m.target) end as boss,
      case when m.kind = 'owner' then (select count(*)::int from public.bosses b where b.owner_steam_id = m.target) end as owner_bosses,
      case when m.kind = 'owner' then (select b.author_name from public.bosses b where b.owner_steam_id = m.target order by b.published_at desc nulls last limit 1) end as owner_name
    from public.moderation_blocks m order by m.created_at desc`);
  if (rows.length === 0) {
    console.log("（止めているボス・アカウントはありません）");
    return;
  }
  for (const r of rows) {
    const what = r.kind === "boss" ? `ボス    ${r.boss ?? "（消えたボス）"}` : `作者    「${r.owner_name ?? ""}」（ボス${r.owner_bosses ?? 0}体）`;
    console.log(`${r.at_jst}  ${what}${r.reason ? "  理由: " + r.reason : ""}`);
  }
}

const REASON_WORDS = { words: "ことば", personal: "個人のこと", copied: "まねたもの", other: "そのほか" };

/** 通報のあるボスを、通報した人の多い順に。 */
export function sqlReports(all) {
  return `select ${BOSS_COLUMNS}, r.people, r.reasons, r.last_jst from (
      select boss_id, sum(n)::int as people, json_object_agg(reason, n) as reasons, max(last_jst) as last_jst from (
        select boss_id, reason, count(*)::int as n, max(to_char(created_at at time zone 'Asia/Tokyo', 'YYYY-MM-DD HH24:MI')) as last_jst
        from public.boss_reports where ${all ? "true" : "handled_at is null"} group by boss_id, reason) g group by boss_id) r
    join public.bosses b on b.id = r.boss_id order by r.people desc, r.last_jst desc limit 200`;
}

/** そのボスの、まだ見ていない通報を対応済みにする。 */
export function sqlHandled(fullId) {
  return `with u as (update public.boss_reports set handled_at = now() where boss_id = ${lit(fullId)}::uuid and handled_at is null returning 1) select (select count(*) from u)::int as n`;
}

function cmdReports(which) {
  const rows = query(sqlReports(which === "all"));
  if (rows.length === 0) {
    console.log(which === "all" ? "（通報はありません）" : "（まだ見ていない通報はありません）");
    return;
  }
  for (const r of rows) {
    const reasons = typeof r.reasons === "string" ? JSON.parse(r.reasons) : r.reasons;
    console.log(`${r.public_id}  ${Object.entries(reasons).map(([k, n]) => `${REASON_WORDS[k] ?? k} ${n}件`).join("・")}  最後の通報 ${r.last_jst}  [${stateOf(r)}]  ${cut(r.boss_name, 24)}  作者: ${cut(r.author_name, 20)}`);
  }
  console.log(`（${rows.length}体。中身は show <公開ID>、止めるのは hide、問題なければ handled）`);
}

function cmdHandled(publicId) {
  const r = oneBoss(publicId);
  const done = query(sqlHandled(r.full_id));
  console.log(`通報 ${done[0]?.n ?? 0}件を対応済みにしました: ${r.public_id} ${r.boss_name}（ボスは${stateOf(r)}のまま）`);
}

// 確かめの道具から import された時は何もしない
const isMain = process.argv[1] !== undefined && import.meta.url === pathToFileURL(resolve(process.argv[1])).href;
const [command, ...args] = isMain ? process.argv.slice(2) : ["--imported"];
switch (command) {
  case "--imported": break;
  case "recent": cmdRecent(args[0]); break;
  case "find": cmdFind(args.join(" ")); break;
  case "show": cmdShow(args[0]); break;
  case "hide": cmdHide(args[0], args.slice(1).join(" ")); break;
  case "restore": cmdRestore(args[0]); break;
  case "ban": cmdBan(args[0], args.slice(1).join(" ")); break;
  case "unban": cmdUnban(args[0]); break;
  case "blocks": cmdBlocks(); break;
  case "reports": cmdReports(args[0]); break;
  case "handled": cmdHandled(args[0]); break;
  default:
    console.log("使い方: node supabase/tools/moderate_bosses.mjs recent [日数] | find <文字> | show <公開ID> | hide <公開ID> [理由] | restore <公開ID> | ban <公開ID> [理由] | unban <公開ID> | blocks | reports [all] | handled <公開ID>");
    process.exit(command ? 1 : 0);
}
