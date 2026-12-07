// 公開するボスの文字の確認（moderation.ts）のテスト。実行: deno test supabase/functions/_shared/moderation.test.ts
import { assertEquals, assertNotEquals } from "jsr:@std/assert";
import { findBlockedWord, findBlockedWordInPayload } from "./moderation.ts";

// 断る例（表記を変えた物・区切りを入れた物も）
const BLOCKED: string[] = [
  "まんこ", "おマンコ大王", "ﾏﾝｺ", "マ・ン・コ", "巨大マンコ", "ドスケベマンコ", "ま ん こ",
  "デカチンコ", "チンコ", "ちんぽ", "セックスモンスター", "ｾｯｸｽ", "レイプ魔", "強姦魔", "中出し",
  "きちがい", "キチガイ", "気違い", "ガイジ", "ちゃんころ",
  "nigger", "N1GGER", "n.i.g.g.e.r", "Niggas", "faggot lord", "Rape Squad", "the retard", "porn king",
  "blow-job", "M@sturbator",
];

// 断らない例（断る言葉を含むが普通の言葉・ゲームでよく使う強い言葉・一般的な悪口）
const ALLOWED: string[] = [
  "ヒューマンコード", "ロマンコメディ", "マンモス", "スーパーマン", "エセックスの亡霊", "サセックス公",
  "グレイプニルの鎖", "グレイプショット", "パチンコ魔人", "外人部隊", "ガイジン", "害獣王", "がいじゅう",
  "チンチラ", "ジンギスカン", "死神", "殺戮の騎士", "死ねない騎士", "地獄の業火", "くそ強いボス",
  "Chink in the Armor", "Class Assassin", "Grape Shot", "Therapist", "Drape of Night", "Sniper",
  "Pedometer", "Spice Storm", "Shinigami Gaze", "Raining Gauntlet", "Viking Gate", "Sniggering Imp",
  "Cockatrice", "Hancock", "Scunthorpe", "Fuck this boss", "Damn Dragon",
  "dragon", "NEUTRAL", "a".repeat(64), "0123456789abcdef", "",
];

Deno.test("blocked words are found even when the spelling is changed", () => {
  for (const text of BLOCKED) {
    assertNotEquals(findBlockedWord(text), null, `断るはず: ${text}`);
  }
});

Deno.test("ordinary names that contain a blocked word by chance are not blocked", () => {
  for (const text of ALLOWED) {
    assertEquals(findBlockedWord(text), null, `断らないはず: ${text}`);
  }
});

Deno.test("every string in the payload is checked, keys are not", () => {
  const clean = {
    boss_name: "ヒューマンコード",
    author_name: "作者",
    draft_fields: {
      author_notes: "がんばって倒してね",
      skills: [{ id: "s1", name: "グレイプニル", type: "attack" }],
      appearance_id: "dragon",
    },
    battle_hash: "a".repeat(64),
  };
  assertEquals(findBlockedWordInPayload(clean), null);
  // キーの名前は見ない
  assertEquals(findBlockedWordInPayload({ porn: "ok" }), null);
  // どの場所の文字でも見つける
  assertEquals(findBlockedWordInPayload({ ...clean, boss_name: "まんこ" }), "まんこ");
  assertEquals(findBlockedWordInPayload({ ...clean, author_name: "rapist" }), "rapist");
  assertEquals(
    findBlockedWordInPayload({ ...clean, draft_fields: { ...clean.draft_fields, author_notes: "キチガイ" } }),
    "きちがい",
  );
  assertEquals(
    findBlockedWordInPayload({ ...clean, draft_fields: { skills: [{ name: "Nigger Slam" }] } }),
    "nigger",
  );
});
