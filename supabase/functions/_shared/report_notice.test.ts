// 通報の知らせ（2027-01-02）のテスト。Discord・Supabase へは出ない（送る関数を差し替える）。
// 実行方法: deno test supabase/functions/_shared/report_notice.test.ts

import { assertEquals } from "jsr:@std/assert";
import { isDiscordWebhook, quotedName, sendReportNotice } from "./report_notice.ts";
import { FakeSupabaseRestClient } from "./fake_supabase_rest_client.ts";

const BOSS = "53849505-1111-4111-8111-111111111111";
const OWNER = "76561198000000009";
const WEBHOOK = "https://discord.com/api/webhooks/123456789012345678/Abc-def_GHI";

function dbWith(name: string): FakeSupabaseRestClient {
  const db = new FakeSupabaseRestClient();
  db.seed("bosses", [{ id: BOSS, boss_name: name, author_name: "作者さん", owner_steam_id: OWNER, is_published: true }]);
  return db;
}

/** console.error に出た文を集める。 */
async function errorsOf(run: () => Promise<unknown>): Promise<string> {
  const before = console.error;
  const lines: string[] = [];
  console.error = (...args: unknown[]) => lines.push(args.map(String).join(" "));
  try {
    await run();
  } finally {
    console.error = before;
  }
  return lines.join("\n");
}

Deno.test("the notice carries the boss, its public id and the reason, and nobody's identity", async () => {
  const sent: { url: string; body: Record<string, unknown> }[] = [];
  const ok = await sendReportNotice(WEBHOOK, dbWith("マヨエルしんりゅう"), { bossId: BOSS, reason: "words" }, (url, body) => {
    sent.push({ url, body: body as Record<string, unknown> });
    return Promise.resolve(204);
  });
  assertEquals([ok, sent.length, sent[0].url], [true, 1, WEBHOOK]);
  assertEquals(sent[0].body.content, "通報が届きました\nボス：`マヨエルしんりゅう` 公開ID 53849505\n理由：不快な名前や言葉");
  assertEquals(sent[0].body.allowed_mentions, { parse: [] });
  const text = JSON.stringify(sent[0].body);
  for (const secret of [OWNER, "7656119", "作者さん", BOSS]) assertEquals(text.includes(secret), false, secret);
});

Deno.test("a name written by a player cannot decorate, mention, link or add lines", () => {
  assertEquals(quotedName("@everyone https://example.com **x**"), "`@everyone https://example.com **x**`");
  assertEquals(quotedName("a`b\n理由：うそ\u2028\u202Ec"), "`a'b 理由：うそ c`");
  assertEquals(quotedName("龍".repeat(60)), "`" + "龍".repeat(40) + "…`");
  for (const empty of ["", "  ", "\u200B", null, undefined]) assertEquals(quotedName(empty), "");
});

Deno.test("nothing is sent without a webhook, and never to another address", async () => {
  let posts = 0;
  const post = () => Promise.resolve(++posts && 204);
  for (const url of [undefined, "", "  "]) {
    const log = await errorsOf(async () => assertEquals(await sendReportNotice(url, dbWith("a"), { bossId: BOSS, reason: "other" }, post), false));
    assertEquals(log, "", "入っていない間は、ログにも何も出さない");
  }
  for (const url of ["http://discord.com/api/webhooks/1/a", "https://discord.com.example.com/api/webhooks/1/a", "https://example.com/?u=https://discord.com/api/webhooks/1/a", "https://discord.com/api/webhooks/1/a/../../x", "https://discord.com/channels/1/2"]) {
    assertEquals(isDiscordWebhook(url), false, url);
    const log = await errorsOf(async () => assertEquals(await sendReportNotice(url, dbWith("a"), { bossId: BOSS, reason: "other" }, post), false));
    assertEquals(log.includes("://"), false, "URL はログに出さない");
  }
  assertEquals(posts, 0);
  for (const url of [WEBHOOK, "https://discordapp.com/api/webhooks/1/a", "https://ptb.discord.com/api/v10/webhooks/1/a"]) assertEquals(isDiscordWebhook(url), true, url);
});

Deno.test("a failure is quiet for the caller and keeps the webhook address out of the log", async () => {
  const report = { bossId: BOSS, reason: "personal" };
  let log = await errorsOf(async () => assertEquals(await sendReportNotice(WEBHOOK, dbWith("a"), report, () => Promise.reject(new TypeError(`error sending request for url (${WEBHOOK})`))), false));
  log += await errorsOf(async () => assertEquals(await sendReportNotice(WEBHOOK, dbWith("a"), report, () => Promise.resolve(429)), false));
  assertEquals([log.includes("TypeError"), log.includes("429"), log.includes("discord.com"), log.includes("Abc-def")], [true, true, false, false]);
  // ボスの名前が読めない時も、公開ID で知らせる
  const broken = dbWith("a");
  broken.failSelectCall("bosses", 1);
  let content = "";
  assertEquals(await sendReportNotice(WEBHOOK, broken, report, (_url, body) => { content = String((body as Record<string, unknown>).content); return Promise.resolve(200); }), true);
  assertEquals(content, "通報が届きました\nボス：公開ID 53849505\n理由：個人の情報");
});

Deno.test("the real sender posts JSON with a time limit and throws the answer away", async () => {
  const before = globalThis.fetch;
  const calls: { url: string; init: RequestInit }[] = [];
  const answer = new Response("ignored", { status: 200 });
  globalThis.fetch = ((url: string, init: RequestInit) => {
    calls.push({ url, init });
    return Promise.resolve(answer);
  }) as typeof fetch;
  try {
    assertEquals(await sendReportNotice(` ${WEBHOOK}\n`, dbWith("龍"), { bossId: BOSS, reason: "copied" }), true);
  } finally {
    globalThis.fetch = before;
  }
  assertEquals([calls.length, calls[0].url, calls[0].init.method, calls[0].init.signal instanceof AbortSignal], [1, WEBHOOK, "POST", true]);
  assertEquals(JSON.parse(String(calls[0].init.body)).content, "通報が届きました\nボス：`龍` 公開ID 53849505\n理由：ほかの人の物の無断使用");
  assertEquals(answer.bodyUsed, true);
});
