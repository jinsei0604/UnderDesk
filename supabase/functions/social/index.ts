// 2027-01-02 — いいね・通報・倒した人の記録・HAMALからの挑戦状の名簿（ユーザー決定 2027-01-01〜02）。
//
// POST だけ。本文の action で分ける（関数を分けないのは、起動の待ちを減らし、デプロイを1つにするため）:
//   like            {ticket, boss_id, liked}        いいねを付ける・外す → {status, likes}
//   report          {ticket, boss_id, reason}       通報（words・personal・copied・other）→ {status}
//   boss_records    {ticket?, boss_id}              倒した人の記録 → {total, first, fast, mine}
//   letter_sync     {ticket, letters, profile?}     倒した挑戦状をまとめて届ける（[{id, turns}]）→ {saved, totals}
//   letter_totals   {}                              挑戦状ごとの倒した人の数 → {totals}
//   letter_records  {ticket?, letters: [id, ...]}   挑戦状の名簿（いくつも渡すと、その全部を倒した人）→ {total, first, fast, mine}
//   my_likes        {ticket}                        自分が公開したボスのいいねの数 → {likes: {id: 数}}
//   profile         {ticket, profile}               記録に出す名前・画像・のせる／のせない
//
// - 本人の根拠は Steam のチケットで確かめた SteamID だけ（本文の SteamID は使わない）。応答に SteamID は入れない。
// - 読むだけの boss_records・letter_records は、チケットが無い・確かめられない時も一覧は返す（mine だけが null）。
// - DB の失敗の文は返さず、関数のログにだけ残す。
// - 新しい通報が記録された時だけ、Discord へ知らせる（_shared/report_notice.ts。Secret DISCORD_REPORT_WEBHOOK_URL が無ければ何もしない）。

import { SteamTicketVerifier } from "../steam-auth/steam_ticket_verifier.ts";
import { RealSteamWebApiClient } from "../steam-auth/steam_web_api_client.ts";
import { WEB_API_IDENTITY } from "../steam-auth/index.ts";
import { RealSupabaseRestClient, SupabaseRestClient } from "../_shared/supabase_rest_client.ts";
import { isUuid } from "../_shared/battle_tickets.ts";
import { parseProfile, saveProfile } from "../_shared/player_profile.ts";
import { NewReport, sendReportNotice } from "../_shared/report_notice.ts";

export const REPORT_REASONS = ["words", "personal", "copied", "other"];
export const MAX_LETTERS = 60;
export const RECORD_LIMIT = 50;
const LETTER_ID = /^[a-z0-9_]{1,40}$/;
/** チケットが無くても使える action（読むだけ）。 */
const OPEN_ACTIONS = new Set(["boss_records", "letter_records", "letter_totals"]);
const ACTIONS = new Set(["like", "report", "letter_sync", "my_likes", "profile", ...OPEN_ACTIONS]);

type Body = Record<string, unknown>;

function json(body: Body, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}

function invalid(message: string): Response {
  return json({ ok: false, error_kind: "invalid_request", message }, 400);
}

function dbError(action: string, message?: string): Response {
  console.error(`social ${action}: db error`, message ?? "");
  return json({ ok: false, error_kind: "db_error", message: "The server could not read or save the data." }, 502);
}

function isValidHexTicket(value: unknown): value is string {
  return typeof value === "string" && value.length > 0 && /^[0-9a-fA-F]+$/.test(value) && value.length % 2 === 0;
}

function isTurns(value: unknown): value is number {
  return typeof value === "number" && Number.isInteger(value) && value >= 1 && value <= 9999;
}

/** 記録・名簿の応答（DB の record_board_json の形をそのまま返す）。 */
function board(raw: unknown): Body {
  const b = (typeof raw === "object" && raw !== null ? raw : {}) as Body;
  return { ok: true, total: Number(b.total ?? 0), first: Array.isArray(b.first) ? b.first : [], fast: Array.isArray(b.fast) ? b.fast : [], mine: b.mine ?? null };
}

/** onNewReport は、新しい通報が記録された時に1回だけ呼ばれる（答えを待たせない・失敗しても答えを変えない）。 */
export async function handleSocial(req: Request, verifier: SteamTicketVerifier, db: SupabaseRestClient, expectedAppId: number, onNewReport: (report: NewReport) => void = () => {}): Promise<Response> {
  if (req.method !== "POST") return json({ ok: false, error_kind: "invalid_method", message: "POST only" }, 405);
  const raw = await req.text();
  if (raw.length > 16384) return json({ ok: false, error_kind: "payload_too_large", message: "Request body is too large" }, 413);
  let body: Body;
  try {
    const parsed = JSON.parse(raw);
    if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) throw new Error("not an object");
    body = parsed as Body;
  } catch {
    return json({ ok: false, error_kind: "malformed_request", message: "Request body was not valid JSON" }, 400);
  }
  const action = String(body.action ?? "");
  if (!ACTIONS.has(action)) return invalid("unknown 'action'");

  // 形の確かめ（Steam・DB へ出る前）
  if (["like", "report", "boss_records"].includes(action) && !isUuid(body.boss_id)) return invalid("'boss_id' must be a valid boss id");
  if (action === "like" && typeof body.liked !== "boolean") return invalid("'liked' must be true or false");
  if (action === "report" && !REPORT_REASONS.includes(String(body.reason))) return invalid("'reason' is not one of the choices");
  let clears: { id: string; turns: number }[] = [];
  let letterIds: string[] = [];
  if (action === "letter_sync") {
    if (!Array.isArray(body.letters) || body.letters.length > MAX_LETTERS) return invalid(`'letters' must be an array of at most ${MAX_LETTERS}`);
    clears = (body.letters as Body[]).filter((l) => typeof l === "object" && l !== null && LETTER_ID.test(String(l.id)) && isTurns(l.turns))
      .map((l) => ({ id: String(l.id), turns: l.turns as number }));
  }
  if (action === "letter_records") {
    if (!Array.isArray(body.letters) || body.letters.length === 0 || body.letters.length > MAX_LETTERS || !body.letters.every((l) => typeof l === "string" && LETTER_ID.test(l))) {
      return invalid(`'letters' must be 1 to ${MAX_LETTERS} letter ids`);
    }
    letterIds = body.letters as string[];
  }
  const profile = parseProfile(body.profile);
  if (action === "profile" && profile === null) return invalid("'profile' has no usable value");
  if (!OPEN_ACTIONS.has(action) && !isValidHexTicket(body.ticket)) return invalid("'ticket' must be a non-empty hex string");

  // 本人
  let steamId = "";
  if (action !== "letter_totals" && isValidHexTicket(body.ticket)) {
    const verification = await verifier.verifyTicket(body.ticket, expectedAppId, WEB_API_IDENTITY);
    if (verification.ok && /^[0-9]+$/.test(String(verification.steamId))) steamId = String(verification.steamId);
    else if (!OPEN_ACTIONS.has(action)) {
      return json({ ok: false, error_kind: verification.errorKind || "invalid_ticket", message: verification.message }, verification.errorKind === "not_configured" ? 503 : 401);
    }
  }

  switch (action) {
    case "like": {
      const r = await db.rpc<{ status: string; likes: number }>("set_boss_like", { p_boss_id: body.boss_id, p_steam_id: steamId, p_liked: body.liked });
      if (!r.ok || r.rows.length === 0) return dbError(action, r.errorMessage);
      const { status, likes } = r.rows[0];
      const ok = status === "ok" || status === "same";
      return json({ ok, status, likes: Number(likes ?? 0), ...(ok ? {} : { error_kind: status }) }, ok ? 200 : status === "not_found" ? 404 : status === "limit" ? 429 : 403);
    }
    case "report": {
      const r = await db.rpc<{ status: string }>("report_boss", { p_boss_id: body.boss_id, p_steam_id: steamId, p_reason: body.reason });
      if (!r.ok || r.rows.length === 0) return dbError(action, r.errorMessage);
      const status = String(r.rows[0].status);
      const ok = status === "received" || status === "already";
      if (status === "received") {
        try {
          onNewReport({ bossId: String(body.boss_id), reason: String(body.reason) });
        } catch {
          console.error("social report: notice could not be started");
        }
      }
      return json({ ok, status, ...(ok ? {} : { error_kind: status }) }, ok ? 200 : status === "not_found" ? 404 : status === "limit" ? 429 : 403);
    }
    case "boss_records": {
      const r = await db.rpc<unknown>("boss_record_board", { p_boss_id: body.boss_id, p_steam_id: steamId, p_limit: RECORD_LIMIT });
      return r.ok ? json(board(r.rows[0])) : dbError(action, r.errorMessage);
    }
    case "letter_records": {
      const r = await db.rpc<unknown>("letter_record_board", { p_letter_ids: letterIds, p_steam_id: steamId, p_limit: RECORD_LIMIT });
      return r.ok ? json(board(r.rows[0])) : dbError(action, r.errorMessage);
    }
    case "letter_sync": {
      if (profile !== null && !(await saveProfile(db, steamId, profile))) return dbError(action, "profile");
      const saved = await db.rpc<string>("submit_letter_clears", { p_steam_id: steamId, p_clears: clears });
      if (!saved.ok) return dbError(action, saved.errorMessage);
      const totals = await db.rpc<unknown>("letter_totals", {});
      return json({ ok: true, saved: saved.rows.map(String), totals: totals.ok ? totals.rows[0] ?? {} : {} });
    }
    case "letter_totals": {
      const totals = await db.rpc<unknown>("letter_totals", {});
      return totals.ok ? json({ ok: true, totals: totals.rows[0] ?? {} }) : dbError(action, totals.errorMessage);
    }
    case "my_likes": {
      const r = await db.rpc<unknown>("my_boss_likes", { p_steam_id: steamId });
      return r.ok ? json({ ok: true, likes: r.rows[0] ?? {} }) : dbError(action, r.errorMessage);
    }
    default: // profile
      return (await saveProfile(db, steamId, profile!)) ? json({ ok: true }) : dbError(action, "profile");
  }
}

/** 答えを返した後も、仕事が終わるまで関数を生かしておく（Supabase の EdgeRuntime.waitUntil）。 */
function afterResponse(work: Promise<unknown>): void {
  (globalThis as { EdgeRuntime?: { waitUntil(work: Promise<unknown>): void } }).EdgeRuntime?.waitUntil(work);
}

if (import.meta.main) {
  Deno.serve(async (req: Request) => {
    const verifier = new SteamTicketVerifier({
      client: new RealSteamWebApiClient(),
      publisherWebApiKey: Deno.env.get("STEAM_PUBLISHER_WEB_API_KEY"),
    });
    const db = new RealSupabaseRestClient(Deno.env.get("SUPABASE_URL") ?? "", Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "");
    return await handleSocial(req, verifier, db, Number(Deno.env.get("STEAM_APP_ID") ?? "0"), (report) => afterResponse(sendReportNotice(Deno.env.get("DISCORD_REPORT_WEBHOOK_URL"), db, report)));
  });
}
