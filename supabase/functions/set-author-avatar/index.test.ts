// set-author-avatar（2026-12-07、アカウントの画像を変えた時にその人のボスすべてを書き換える）のテスト。実際の Steam・Supabase へは出ない。
import { assertEquals } from "jsr:@std/assert";
import { handleSetAuthorAvatar, SetAuthorAvatarResponseBody } from "./index.ts";
import { SteamTicketVerifier } from "../steam-auth/steam_ticket_verifier.ts";
import { AuthenticateUserTicketParams, RawHttpResult, SteamWebApiClient } from "../steam-auth/steam_web_api_client.ts";
import { FakeSupabaseRestClient } from "../_shared/fake_supabase_rest_client.ts";

class StubSteamClient implements SteamWebApiClient {
  constructor(private readonly result: RawHttpResult) {}
  authenticateUserTicket(_params: AuthenticateUserTicketParams): Promise<RawHttpResult> {
    return Promise.resolve(this.result);
  }
}

function verifierAs(steamId: string): SteamTicketVerifier {
  const body = JSON.stringify({ response: { params: { result: "OK", steamid: steamId } } });
  return new SteamTicketVerifier({ client: new StubSteamClient({ status: 200, body }), publisherWebApiKey: "dummy-test-key" });
}

function db(): FakeSupabaseRestClient {
  const d = new FakeSupabaseRestClient();
  d.seed("bosses", [
    { id: "a", owner_steam_id: "76561198000000001", author_avatar: "", is_published: true },
    { id: "b", owner_steam_id: "76561198000000001", author_avatar: "slime", is_published: false },
    { id: "c", owner_steam_id: "76561198000000002", author_avatar: "wolf", is_published: true },
  ]);
  return d;
}

function post(body: unknown): Request {
  return new Request("http://localhost/set-author-avatar", { method: "POST", body: JSON.stringify(body) });
}

Deno.test("changes the picture of every boss of the verified owner, and no one else's", async () => {
  const d = db();
  const res = await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "musha" }), verifierAs("76561198000000001"), d, 480);
  assertEquals(res.status, 200);
  const body: SetAuthorAvatarResponseBody = await res.json();
  assertEquals(body.ok, true);
  assertEquals(body.updated, 2);
  assertEquals(d.rowsOf("bosses").map((r) => r.author_avatar), ["musha", "musha", "wolf"]);
  assertEquals(JSON.stringify(body).includes("7656119"), false, "SteamID は返さない");
});

Deno.test("an empty id puts back the first picture", async () => {
  const d = db();
  const res = await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "" }), verifierAs("76561198000000001"), d, 480);
  assertEquals(res.status, 200);
  assertEquals(d.rowsOf("bosses").map((r) => r.author_avatar), ["", "", "wolf"]);
});

Deno.test("a malformed picture id or ticket is refused before Steam and the DB", async () => {
  for (const body of [{ ticket: "4af203", author_avatar: "Musha" }, { ticket: "4af203", author_avatar: "x".repeat(41) }, { ticket: "4af203" }, { ticket: "zz", author_avatar: "musha" }]) {
    const d = db();
    const res = await handleSetAuthorAvatar(post(body), verifierAs("76561198000000001"), d, 480);
    assertEquals(res.status, 400, JSON.stringify(body));
    assertEquals(d.rowsOf("bosses").map((r) => r.author_avatar), ["", "slime", "wolf"]);
  }
});

Deno.test("without the Steam key nothing changes", async () => {
  const d = db();
  const verifier = new SteamTicketVerifier({ client: new StubSteamClient({ status: 200, body: "" }), publisherWebApiKey: undefined });
  const res = await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "musha" }), verifier, d, 480);
  assertEquals(res.status, 503);
  assertEquals(d.rowsOf("bosses").map((r) => r.author_avatar), ["", "slime", "wolf"]);
});

// 2026-12-08: アカウントページの名前（作者名）も一緒に書き換える
Deno.test("with author_name, the name of every boss of the verified owner changes too", async () => {
  const d = db();
  const res = await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "musha", author_name: "  ぷるぷる職人  " }), verifierAs("76561198000000001"), d, 480);
  assertEquals(res.status, 200);
  const body: SetAuthorAvatarResponseBody = await res.json();
  assertEquals(body.author_name_saved, true);
  assertEquals(d.rowsOf("bosses").map((r) => r.author_name ?? null), ["ぷるぷる職人", "ぷるぷる職人", null]);
  assertEquals(d.rowsOf("bosses").map((r) => r.author_avatar), ["musha", "musha", "wolf"]);
});

Deno.test("an empty author_name puts the name back to unnamed", async () => {
  const d = db();
  const res = await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "", author_name: "" }), verifierAs("76561198000000001"), d, 480);
  assertEquals(res.status, 200);
  assertEquals(d.rowsOf("bosses").map((r) => r.author_name ?? null), ["", "", null]);
});

Deno.test("without author_name the name is left alone and author_name_saved is not set", async () => {
  const d = db();
  const res = await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "musha" }), verifierAs("76561198000000001"), d, 480);
  const body: SetAuthorAvatarResponseBody = await res.json();
  assertEquals(body.author_name_saved, undefined);
  assertEquals(d.rowsOf("bosses").map((r) => r.author_name ?? null), [null, null, null]);
});

Deno.test("a too long, non-text or control-character name is refused before Steam and the DB", async () => {
  for (const name of ["あ".repeat(21), 12, "a\u0007b", "line\nbreak"]) {
    const d = db();
    const res = await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "musha", author_name: name }), verifierAs("76561198000000001"), d, 480);
    assertEquals(res.status, 400, JSON.stringify(name));
    assertEquals(d.rowsOf("bosses").map((r) => r.author_avatar), ["", "slime", "wolf"]);
  }
  const ok = await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "musha", author_name: "あ".repeat(20) }), verifierAs("76561198000000001"), db(), 480);
  assertEquals(ok.status, 200, "20 characters is fine");
});

Deno.test("a name with a blocked word changes nothing and says which word", async () => {
  const d = db();
  const res = await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "musha", author_name: "porn king" }), verifierAs("76561198000000001"), d, 480);
  assertEquals(res.status, 400);
  const body: SetAuthorAvatarResponseBody = await res.json();
  assertEquals(body.error_kind, "blocked_word");
  assertEquals(typeof body.blocked_word, "string");
  assertEquals(d.rowsOf("bosses").map((r) => r.author_avatar), ["", "slime", "wolf"]);
});

// 2027-01-02: 倒した人の記録に出す名前・画像と、のせる／のせない
Deno.test("the record profile is saved together; a failure there is not reported as saved", async () => {
  const d = db();
  d.rpcReplies.set("save_player_profile", () => []);
  const res = await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "musha", author_name: "勇者", show_records: false }), verifierAs("76561198000000001"), d, 480);
  const body: SetAuthorAvatarResponseBody = await res.json();
  assertEquals([res.status, body.ok, body.author_name_saved, body.profile_saved], [200, true, true, true]);
  assertEquals(d.rpcCalls.map((c) => c.params), [{ p_steam_id: "76561198000000001", p_name: "勇者", p_avatar: "musha", p_show: false }]);
  // 画像だけ（古い版のゲーム）: のせる／のせないは変えない
  await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "" }), verifierAs("76561198000000001"), d, 480);
  assertEquals(d.rpcCalls[1].params, { p_steam_id: "76561198000000001", p_name: null, p_avatar: "", p_show: null });
  const failing = db();
  failing.failRpcCall("save_player_profile", 1);
  const kept: SetAuthorAvatarResponseBody = await (await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "musha" }), verifierAs("76561198000000001"), failing, 480)).json();
  assertEquals([kept.ok, kept.profile_saved], [true, undefined]);
  const bad = await handleSetAuthorAvatar(post({ ticket: "4af203", author_avatar: "musha", show_records: "no" }), verifierAs("76561198000000001"), db(), 480);
  assertEquals(bad.status, 400);
});
