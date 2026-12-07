// moderation_blocks（migration 20261207000000）と管理者の道具 moderate_bosses.mjs の書き込みの SQL を、
// 本番の DB で「当ててから取り消す」確かめ（2026-12-07）。1つの transaction（begin … rollback）で流すので何も残らない。
//   node supabase/tools/check_moderate_bosses.mjs            migration を当てる前（空実行。表もこの中で作って消える）
//   node supabase/tools/check_moderate_bosses.mjs --applied  migration を当てた後（表はそのまま、試しの行だけ消える）
// 試しのボスは架空の id・SteamID（99999999999999901/02）。合えば最後に CHECK_OK、合わなければ CHECK_FAIL で止まる。

import { readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { BOSS_COLUMNS, lit, query, sqlBan, sqlHide, sqlRestore, sqlUnban } from "./moderate_bosses.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const applied = process.argv.includes("--applied");
const migration = applied ? "" : readFileSync(resolve(ROOT, "supabase/migrations/20261207000000_moderation_blocks.sql"), "utf8");

const A = "00000000-0000-4000-8000-00000000c0a1";
const B = "00000000-0000-4000-8000-00000000c0a2";
const C = "00000000-0000-4000-8000-00000000c0a3";
const OWNER1 = "99999999999999901";
const OWNER2 = "99999999999999902";

function boss(id, owner, name, key) {
  return `(${lit(id)}::uuid, ${lit(owner)}, 'テスト作者', ${lit(name)}, 1, 1,
    '{"draft_fields":{"author_notes":"メッセージ","skills":[{"name":"技"}]}}'::jsonb, repeat('a', 64), true, now(), ${lit(key)})`;
}

function check(cond, label) {
  return `do $$ begin if not (${cond}) then raise exception 'CHECK_FAIL ${label}'; end if; end $$;`;
}

const pub = (id) => `(select is_published from public.bosses where id = ${lit(id)}::uuid)`;
const blocks = (kind, target) => `(select count(*) from public.moderation_blocks where kind = '${kind}' and target = ${lit(target)})`;

const sql = `begin;
${migration}
-- 表: RLS・ゲームの鍵などから触れない・service_role は読むだけ
${check("to_regclass('public.moderation_blocks') is not null", "table missing")}
${check("(select relrowsecurity from pg_class where oid = 'public.moderation_blocks'::regclass)", "rls off")}
${check("not has_table_privilege('anon', 'public.moderation_blocks', 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE')", "anon privileges")}
${check("not has_table_privilege('authenticated', 'public.moderation_blocks', 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE')", "authenticated privileges")}
${check("has_table_privilege('service_role', 'public.moderation_blocks', 'SELECT')", "service_role select")}
${check("not has_table_privilege('service_role', 'public.moderation_blocks', 'INSERT,UPDATE,DELETE')", "service_role writes")}
-- 決まり: kind は boss・owner だけ、同じ組は1つだけ
do $$ begin
  begin insert into public.moderation_blocks (kind, target) values ('other', 'x'); raise exception 'CHECK_FAIL kind check';
  exception when check_violation then null; end;
end $$;
-- 試しのボス（A・B は同じ作者、C は別の作者）
insert into public.bosses (id, owner_steam_id, author_name, boss_name, schema_version, revision, payload, battle_hash, is_published, published_at, idempotency_key)
values ${boss(A, OWNER1, "テストA", "mc-check-a")}, ${boss(B, OWNER1, "テストB", "mc-check-b")}, ${boss(C, OWNER2, "テストC", "mc-check-c")};
-- 一覧の読み取りの列が読める
select ${BOSS_COLUMNS} from public.bosses b where b.id = ${lit(A)}::uuid;
-- hide: A だけ非公開・止める。2回しても記録は1つ。理由の ' もそのまま入る
${sqlHide(A, "it's a test")};
${sqlHide(A, "again")};
${check(`${pub(A)} = false and ${pub(B)} = true and ${pub(C)} = true`, "hide state")}
${check(`${blocks("boss", A)} = 1`, "hide block")}
${check(`(select reason from public.moderation_blocks where kind = 'boss' and target = ${lit(A)}) = 'it''s a test'`, "reason quote")}
-- restore: 公開に戻り、止めた記録が消える
${sqlRestore(A)};
${check(`${pub(A)} = true and ${blocks("boss", A)} = 0`, "restore")}
-- ban: A の作者（A・B）が全部非公開、C はそのまま、作者を止めた記録が1つ
${sqlBan(A, "test")};
${check(`${pub(A)} = false and ${pub(B)} = false and ${pub(C)} = true`, "ban state")}
${check(`${blocks("owner", OWNER1)} = 1 and ${blocks("owner", OWNER2)} = 0`, "ban block")}
-- unban: 作者の記録が消え、ボスは非公開のまま
${sqlUnban(B)};
${check(`${blocks("owner", OWNER1)} = 0 and ${pub(A)} = false and ${pub(B)} = false`, "unban")}
select 'CHECK_OK' as result;
rollback;`;

const rows = query(sql);
const result = rows[0]?.result ?? "(結果なし)";
console.log(result);
process.exit(result === "CHECK_OK" ? 0 : 1);
