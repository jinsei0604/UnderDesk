// 通報の知らせ（2027-01-02、ユーザー決定「ディスコードにくるようにしよう」）。
// 新しい通報が記録されたら、Discord のウェブフックへ1通送る。通報そのものは表 boss_reports に残っているので、
// 知らせが届かなくても失われない（見るのは supabase/tools/moderate_bosses.mjs reports）。
//
// - 行き先は Secret の DISCORD_REPORT_WEBHOOK_URL。入っていなければ何もしない。URL は鍵と同じ扱いで、
//   ログ・応答・Git に出さない（fetch の失敗の文には URL が入るので、失敗の文はログに書かない）。
// - 送るのは ボスの名前・公開ID・理由だけ。通報した人・作者・SteamID は送らない。
// - ボスの名前は人が書いた文字。Discord の飾り・呼びかけ（@everyone）・リンクとして働かないようにして出す。
// - 失敗しても例外を出さない。プレイヤーへの答えは、この結果を待たない（social/index.ts）。

import { SupabaseRestClient } from "./supabase_rest_client.ts";

export interface NewReport {
  bossId: string;
  reason: string;
}

/** JSON を送って、HTTP の状態の番号を返す。 */
export type PostJson = (url: string, body: unknown) => Promise<number>;

const REASON_WORDS: Record<string, string> = {
  words: "不快な名前や言葉",
  personal: "個人の情報",
  copied: "ほかの人の物の無断使用",
  other: "そのほか",
};
const NAME_LIMIT = 40;

/** Discord の公式のウェブフックの形か（間違った行き先へ送らないため）。 */
export function isDiscordWebhook(url: string): boolean {
  return /^https:\/\/(?:ptb\.|canary\.)?discord(?:app)?\.com\/api\/(?:v\d+\/)?webhooks\/\d+\/[\w-]+$/.test(url);
}

/** 人が書いた名前を、1行の ` ` で囲んだ文字にする（中では飾り・呼びかけ・リンクが働かない）。空なら ""。 */
export function quotedName(name: unknown): string {
  const plain = String(name ?? "").replace(/[\p{C}\p{Zl}\p{Zp}]+/gu, " ").replaceAll("`", "'").trim();
  const letters = [...plain];
  if (letters.length === 0) return "";
  return "`" + (letters.length > NAME_LIMIT ? letters.slice(0, NAME_LIMIT).join("") + "…" : plain) + "`";
}

export function reportMessage(report: NewReport, bossName: unknown): Record<string, unknown> {
  const publicId = report.bossId.slice(0, 8);
  const name = quotedName(bossName);
  return {
    username: "通報のお知らせ",
    content: `通報が届きました\nボス：${name === "" ? "" : `${name} `}公開ID ${publicId}\n理由：${REASON_WORDS[report.reason] ?? "そのほか"}`,
    allowed_mentions: { parse: [] },
  };
}

async function postWithFetch(url: string, body: unknown): Promise<number> {
  const response = await fetch(url, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(8000),
  });
  await response.body?.cancel();
  return response.status;
}

/** 知らせを1通送る。送れたら true。行き先が無い・違う・届かない時は false（例外は出さない）。 */
export async function sendReportNotice(
  webhookUrl: string | undefined,
  db: SupabaseRestClient,
  report: NewReport,
  post: PostJson = postWithFetch,
): Promise<boolean> {
  const url = (webhookUrl ?? "").trim();
  if (url === "") return false;
  if (!isDiscordWebhook(url)) {
    console.error("report notice: DISCORD_REPORT_WEBHOOK_URL is not a Discord webhook url");
    return false;
  }
  try {
    const boss = await db.select<{ boss_name: string }>("bosses", `id=eq.${encodeURIComponent(report.bossId)}&select=boss_name&limit=1`);
    const status = await post(url, reportMessage(report, boss.rows[0]?.boss_name));
    if (status >= 200 && status < 300) return true;
    console.error("report notice: Discord answered", status);
  } catch (error) {
    console.error("report notice: could not be sent", error instanceof Error ? error.name : "unknown");
  }
  return false;
}
