// 2026-12-07 — アカウントの画像（作者名の横に出す画像）を変えた時に、その人が公開したボスすべての画像を書き換える。
//
// 画像はゲームの絵の id（味方・ボスの顔など。英小文字・数字・_ だけ、40文字まで。空は「選んでいない」＝初期の画像）。
// 画像そのものはサーバーに置かない（ゲームが id から絵を出す）。新しく公開するボスは publish-boss が同じ id を書く。
// 本人の根拠は Steam のチケットで確かめた SteamID だけ（リクエストの SteamID は使わない。publish-boss と同じ）。
// 非公開のボスも書き換える（後で公開し直した時に古い画像が出ないように）。
// 応答に SteamID は入れない。

import { SteamTicketVerifier } from "../steam-auth/steam_ticket_verifier.ts";
import { RealSteamWebApiClient } from "../steam-auth/steam_web_api_client.ts";
import { WEB_API_IDENTITY } from "../steam-auth/index.ts";
import { RealSupabaseRestClient, SupabaseRestClient } from "../_shared/supabase_rest_client.ts";
import { AUTHOR_AVATAR_PATTERN } from "../_shared/public_boss_query.ts";

export interface SetAuthorAvatarRequestBody {
  ticket?: unknown;
  author_avatar?: unknown;
}

export interface SetAuthorAvatarResponseBody {
  ok: boolean;
  updated?: number;
  error_kind?: string;
  message?: string;
}

function isValidHexTicket(value: unknown): value is string {
  return typeof value === "string" && value.length > 0 && /^[0-9a-fA-F]+$/.test(value) && value.length % 2 === 0;
}

function jsonResponse(body: SetAuthorAvatarResponseBody, status: number): Response {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}

export async function handleSetAuthorAvatar(
  req: Request,
  verifier: SteamTicketVerifier,
  db: SupabaseRestClient,
  expectedAppId: number,
): Promise<Response> {
  if (req.method !== "POST") {
    return jsonResponse({ ok: false, error_kind: "invalid_method", message: "POST only" }, 405);
  }
  const raw = await req.text();
  if (raw.length > 4096) {
    return jsonResponse({ ok: false, error_kind: "payload_too_large", message: "Request body is too large" }, 413);
  }
  let body: SetAuthorAvatarRequestBody;
  try {
    body = JSON.parse(raw);
  } catch {
    return jsonResponse({ ok: false, error_kind: "malformed_request", message: "Request body was not valid JSON" }, 400);
  }
  if (!isValidHexTicket(body.ticket)) {
    return jsonResponse({ ok: false, error_kind: "invalid_request", message: "'ticket' must be a non-empty hex string" }, 400);
  }
  if (typeof body.author_avatar !== "string" || !AUTHOR_AVATAR_PATTERN.test(body.author_avatar)) {
    return jsonResponse({ ok: false, error_kind: "invalid_request", message: "'author_avatar' must be a short id" }, 400);
  }
  const avatar = body.author_avatar;

  const verification = await verifier.verifyTicket(body.ticket, expectedAppId, WEB_API_IDENTITY);
  if (!verification.ok) {
    const status = verification.errorKind === "not_configured" ? 503 : 401;
    return jsonResponse({ ok: false, error_kind: verification.errorKind, message: verification.message }, status);
  }
  const ownerSteamId = verification.steamId as string;

  const updated = await db.update("bosses", `owner_steam_id=eq.${ownerSteamId}`, { author_avatar: avatar });
  if (!updated.ok) {
    console.error(`db_error: ${updated.errorMessage ?? ""}`);
    return jsonResponse({ ok: false, error_kind: "db_error", message: "The server could not save the picture." }, 502);
  }
  return jsonResponse({ ok: true, updated: updated.rows.length }, 200);
}

if (import.meta.main) {
  Deno.serve(async (req: Request) => {
    const verifier = new SteamTicketVerifier({
      client: new RealSteamWebApiClient(),
      publisherWebApiKey: Deno.env.get("STEAM_PUBLISHER_WEB_API_KEY"),
    });
    const db = new RealSupabaseRestClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
    );
    const expectedAppId = Number(Deno.env.get("STEAM_APP_ID") ?? "0");
    return await handleSetAuthorAvatar(req, verifier, db, expectedAppId);
  });
}
