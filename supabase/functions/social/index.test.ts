// social（2027-01-02、いいね・通報・倒した人の記録・挑戦状の名簿）のテスト。実際の Steam・Supabase へは出ない。
// DB の関数の中身は supabase/tools/verify_social_checks.sql と supabase/tools/local_pg/social_end_to_end.ts で確かめる。
import { assertEquals } from "jsr:@std/assert";
import { handleSocial, RECORD_LIMIT } from "./index.ts";
import { NewReport } from "../_shared/report_notice.ts";
import { SteamTicketVerifier } from "../steam-auth/steam_ticket_verifier.ts";
import { AuthenticateUserTicketParams, RawHttpResult, SteamWebApiClient } from "../steam-auth/steam_web_api_client.ts";
import { FakeSupabaseRestClient } from "../_shared/fake_supabase_rest_client.ts";

const ME = "76561198000000001";
const BOSS = "11111111-1111-4111-8111-111111111111";

class StubSteamClient implements SteamWebApiClient {
  calls = 0;
  constructor(private readonly result: RawHttpResult) {}
  authenticateUserTicket(_params: AuthenticateUserTicketParams): Promise<RawHttpResult> {
    this.calls += 1;
    return Promise.resolve(this.result);
  }
}

function steam(ok = true): { client: StubSteamClient; verifier: SteamTicketVerifier } {
  const body = ok ? JSON.stringify({ response: { params: { result: "OK", steamid: ME } } }) : JSON.stringify({ response: { error: { errorcode: 101, errordesc: "Invalid ticket" } } });
  const client = new StubSteamClient({ status: 200, body });
  return { client, verifier: new SteamTicketVerifier({ client, publisherWebApiKey: "dummy-test-key" }) };
}

async function call(db: FakeSupabaseRestClient, body: unknown, s = steam()): Promise<{ status: number; body: Record<string, unknown>; text: string }> {
  const res = await handleSocial(new Request("http://localhost/social", { method: "POST", body: typeof body === "string" ? body : JSON.stringify(body) }), s.verifier, db, 480);
  const text = await res.text();
  return { status: res.status, body: JSON.parse(text), text };
}

function replies(map: Record<string, unknown[]>): FakeSupabaseRestClient {
  const db = new FakeSupabaseRestClient();
  for (const [name, rows] of Object.entries(map)) db.rpcReplies.set(name, () => rows);
  return db;
}

Deno.test("like: the verified Steam user is used, never an id from the request", async () => {
  const db = replies({ set_boss_like: [{ status: "ok", likes: 4 }] });
  const r = await call(db, { action: "like", ticket: "4af2", boss_id: BOSS, liked: true, steam_id: "999" });
  assertEquals([r.status, r.body], [200, { ok: true, status: "ok", likes: 4 }]);
  assertEquals(db.rpcCalls, [{ name: "set_boss_like", params: { p_boss_id: BOSS, p_steam_id: ME, p_liked: true } }]);
  assertEquals(r.text.includes(ME), false);
});

Deno.test("like: refusals of the database become plain error kinds", async () => {
  for (const [status, http] of [["own", 403], ["not_found", 404], ["limit", 429]] as const) {
    const r = await call(replies({ set_boss_like: [{ status, likes: 2 }] }), { action: "like", ticket: "4af2", boss_id: BOSS, liked: true });
    assertEquals([r.status, r.body.ok, r.body.error_kind], [http, false, status]);
  }
  assertEquals((await call(replies({ set_boss_like: [{ status: "same", likes: 2 }] }), { action: "like", ticket: "4af2", boss_id: BOSS, liked: false })).body.ok, true);
});

Deno.test("report: only the four reasons, and a second report is still fine for the player", async () => {
  const db = replies({ report_boss: [{ status: "already" }] });
  assertEquals((await call(db, { action: "report", ticket: "4af2", boss_id: BOSS, reason: "words" })).body, { ok: true, status: "already" });
  const s = steam();
  assertEquals((await call(db, { action: "report", ticket: "4af2", boss_id: BOSS, reason: "I hate it" }, s)).status, 400);
  assertEquals(s.client.calls, 0, "形が違えば Steam へも出ない");
});

Deno.test("report: only a newly recorded report is announced, and the player's answer never depends on it", async () => {
  const send = async (status: string, notify: (r: NewReport) => void) =>
    await (await handleSocial(new Request("http://localhost/social", { method: "POST", body: JSON.stringify({ action: "report", ticket: "4af2", boss_id: BOSS, reason: "copied" }) }), steam().verifier, replies({ report_boss: [{ status }] }), 480, notify)).json();
  const told: NewReport[] = [];
  assertEquals(await send("received", (r) => told.push(r)), { ok: true, status: "received" });
  assertEquals(told, [{ bossId: BOSS, reason: "copied" }], "通報した人は渡さない");
  for (const status of ["already", "own", "not_found", "limit"]) await send(status, (r) => told.push(r));
  assertEquals(told.length, 1, "新しく記録された時だけ");
  assertEquals(await send("received", () => { throw new Error("down"); }), { ok: true, status: "received" });
});

Deno.test("records: readable without a ticket; the own row needs one", async () => {
  const board = { total: 2, first: [{ rank: 1, name: "A" }], fast: [], mine: null };
  const db = replies({ boss_record_board: [board] });
  const r = await call(db, { action: "boss_records", boss_id: BOSS });
  assertEquals([r.status, r.body], [200, { ok: true, ...board }]);
  await call(db, { action: "boss_records", boss_id: BOSS, ticket: "4af2" });
  await call(db, { action: "boss_records", boss_id: BOSS, ticket: "4af2" }, steam(false)); // 確かめられないチケットでも一覧は出す
  assertEquals(db.rpcCalls.map((c) => c.params), ["", ME, ""].map((p_steam_id) => ({ p_boss_id: BOSS, p_steam_id, p_limit: RECORD_LIMIT })));
});

Deno.test("letter_sync: keeps only well-formed letters, saves the profile first, returns the totals", async () => {
  const db = replies({ save_player_profile: [], submit_letter_clears: ["front_slime"], letter_totals: [{ front_slime: 3 }] });
  const r = await call(db, {
    action: "letter_sync", ticket: "4af2", profile: { name: " 勇者 ", avatar: "musha", show_records: false },
    letters: [{ id: "front_slime", turns: 8 }, { id: "BAD ID", turns: 3 }, { id: "wolf", turns: 0 }, { id: "wolf", turns: 2.5 }, 7],
  });
  assertEquals(r.body, { ok: true, saved: ["front_slime"], totals: { front_slime: 3 } });
  assertEquals(db.rpcCalls.map((c) => c.name), ["save_player_profile", "submit_letter_clears", "letter_totals"]);
  assertEquals(db.rpcCalls[0].params, { p_steam_id: ME, p_name: "勇者", p_avatar: "musha", p_show: false });
  assertEquals(db.rpcCalls[1].params, { p_steam_id: ME, p_clears: [{ id: "front_slime", turns: 8 }] });
});

Deno.test("letter_records: 1 to 60 ids", async () => {
  const db = replies({ letter_record_board: [{ total: 0, first: [], fast: [], mine: null }] });
  assertEquals((await call(db, { action: "letter_records", letters: ["slime", "wolf"] })).body, { ok: true, total: 0, first: [], fast: [], mine: null });
  for (const letters of [[], ["BAD"], "slime", Array(61).fill("slime")]) assertEquals((await call(db, { action: "letter_records", letters })).status, 400);
});

Deno.test("profile: a name with a blocked word is saved as no name; nothing usable is refused", async () => {
  const db = replies({ save_player_profile: [] });
  assertEquals((await call(db, { action: "profile", ticket: "4af2", profile: { name: "rapist", avatar: "Not An Id", show_records: true } })).body, { ok: true });
  assertEquals(db.rpcCalls[0].params, { p_steam_id: ME, p_name: "", p_avatar: null, p_show: true });
  assertEquals((await call(db, { action: "profile", ticket: "4af2", profile: { name: "x".repeat(21) } })).status, 400);
});

Deno.test("my_likes and letter_totals pass the database's map through", async () => {
  assertEquals((await call(replies({ my_boss_likes: [{ [BOSS]: 5 }] }), { action: "my_likes", ticket: "4af2" })).body, { ok: true, likes: { [BOSS]: 5 } });
  const s = steam();
  assertEquals((await call(replies({ letter_totals: [{ slime: 1 }] }), { action: "letter_totals", ticket: "4af2" }, s)).body, { ok: true, totals: { slime: 1 } });
  assertEquals(s.client.calls, 0, "人数だけなら Steam へ出ない");
});

Deno.test("malformed requests, missing or invalid tickets, and database failures", async () => {
  const db = replies({ set_boss_like: [{ status: "ok", likes: 1 }] });
  assertEquals((await handleSocial(new Request("http://localhost/social"), steam().verifier, db, 480)).status, 405);
  for (const body of ["not json", "[]", { action: "drop" }, { action: "like", ticket: "4af2", boss_id: "x", liked: true }, { action: "like", ticket: "4af2", boss_id: BOSS, liked: 1 }, { action: "like", boss_id: BOSS, liked: true }]) {
    assertEquals((await call(db, body)).status, 400, JSON.stringify(body));
  }
  assertEquals((await call(db, "x".repeat(20000))).status, 413);
  const bad = await call(db, { action: "like", ticket: "4af2", boss_id: BOSS, liked: true }, steam(false));
  assertEquals([bad.status, bad.body.ok], [401, false]);
  assertEquals(db.rpcCalls.length, 0);
  db.failRpcCall("set_boss_like", 1);
  const failed = await call(db, { action: "like", ticket: "4af2", boss_id: BOSS, liked: true });
  assertEquals([failed.status, failed.body.error_kind, failed.text.includes("fake failure")], [502, "db_error", false]);
});
