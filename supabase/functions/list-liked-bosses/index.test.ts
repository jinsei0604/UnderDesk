// list-liked-bosses（2027-01-02、いいねが多い順）のテスト。実際の Supabase へは出ない。
import { assertEquals } from "jsr:@std/assert";
import { handleListLikedBosses } from "./index.ts";
import { FakeSupabaseRestClient } from "../_shared/fake_supabase_rest_client.ts";

function db(): FakeSupabaseRestClient {
  const d = new FakeSupabaseRestClient();
  d.seed("bosses", [{ id: "a", boss_name: "A", author_name: "x", author_avatar: "", like_count: 3, is_published: true, published_at: "2026-12-01T00:00:00Z", revision: 1, owner_steam_id: "76561198000000001", payload: { draft_fields: { creator_mode: "simple", appearance_id: "appearance_slime" } } }]);
  return d;
}

Deno.test("asks the database for liked bosses only, most liked first, with the limit", async () => {
  const d = db();
  const res = await handleListLikedBosses(new Request("http://localhost/list-liked-bosses?limit=5&mode=advanced&edition=demo"), d);
  assertEquals(res.status, 200);
  const q = decodeURIComponent(d.selectCalls[0].query);
  for (const part of ["is_published=eq.true", "like_count.gt.0", "payload->draft_fields->>creator_mode.eq.advanced", "appearance_id.in.(appearance_dragon", "order=like_count.desc,published_at.desc,id.asc&limit=5"]) assertEquals(q.includes(part), true, part);
});

Deno.test("returns card fields with the number of likes and nothing about the owner", async () => {
  const text = await (await handleListLikedBosses(new Request("http://localhost/list-liked-bosses"), db())).text();
  const row = JSON.parse(text).bosses[0];
  assertEquals([row.id, row.likes, row.appearance_id, row.unique_challengers], ["a", 3, "appearance_slime", 0]);
  assertEquals(text.includes("7656119"), false);
});

Deno.test("GET only, and a database failure is an error", async () => {
  assertEquals((await handleListLikedBosses(new Request("http://localhost/list-liked-bosses", { method: "POST" }), db())).status, 405);
  const d = db();
  d.failSelectCall("bosses", 1);
  assertEquals((await handleListLikedBosses(new Request("http://localhost/list-liked-bosses"), d)).status, 502);
});
