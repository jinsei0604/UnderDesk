// 2027-01-02 — 倒した人の記録・挑戦状の名簿に出す名前と画像、のせる／のせない（DB の save_player_profile()）。
// ゲームのアカウントページの値だけを使う（Steam の名前・SteamID は出さない）。公開できない言葉の入った名前は空（＝「無名」）にする。

import { AUTHOR_AVATAR_PATTERN } from "./public_boss_query.ts";
import { findBlockedWord } from "./moderation.ts";

/** 名前の長さの上限（ゲームの RBMAccountStats.MAX_NAME_LENGTH・DB の player_profiles と同じ）。 */
export const MAX_PLAYER_NAME_LENGTH = 20;

export interface PlayerProfile {
  name: string | null;
  avatar: string | null;
  showRecords: boolean | null;
}

// 本文の profile = {name?, avatar?, show_records?}。形の違う値は「送られていない」（null = 今のまま）として扱う。1つも無ければ null。
export function parseProfile(raw: unknown): PlayerProfile | null {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return null;
  const p = raw as Record<string, unknown>;
  let name: string | null = null;
  // deno-lint-ignore no-control-regex
  if (typeof p.name === "string" && !/[\u0000-\u001f\u007f]/.test(p.name)) {
    name = p.name.trim();
    if (Array.from(name).length > MAX_PLAYER_NAME_LENGTH) name = null;
    else if (findBlockedWord(name) !== null) name = "";
  }
  const avatar = typeof p.avatar === "string" && AUTHOR_AVATAR_PATTERN.test(p.avatar) ? p.avatar : null;
  const showRecords = typeof p.show_records === "boolean" ? p.show_records : null;
  return name === null && avatar === null && showRecords === null ? null : { name, avatar, showRecords };
}

type RpcClient = {
  rpc<T>(functionName: string, params: Record<string, unknown>): Promise<{ ok: boolean; rows: T[]; errorMessage?: string }>;
};

export async function saveProfile(db: RpcClient, steamId: string, profile: PlayerProfile): Promise<boolean> {
  const saved = await db.rpc<unknown>("save_player_profile", {
    p_steam_id: steamId,
    p_name: profile.name,
    p_avatar: profile.avatar,
    p_show: profile.showRecords,
  });
  if (!saved.ok) console.error("save_player_profile: db error", saved.errorMessage ?? "");
  return saved.ok;
}
