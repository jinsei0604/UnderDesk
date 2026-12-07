// 公開するボスの文字の確認（2026-12-07、発売前の不適切なボス対策）。
//
// 他の人に見える文字（ボス名・作者名・作者メッセージ・技の名前など、payload の中の文字列すべて）に、
// 差別語・露骨な性的な言葉が入っていたら公開を断る。
//
// 方針（普通の名前を誤って断らないことを優先する。見逃しは管理者の道具 supabase/tools/moderate_bosses.mjs で
// 後から非公開にする。ここは最初の網）:
// - 一般的な悪口・汚い言葉（くそ・fuck など）は断らない。ゲームの中の「殺す」「死」なども断らない。
//   断るのは、普通のボスの名前・技の名前にまず出てこない言葉だけ。
// - 日本語: NFKC でそろえ、記号・空白を除き、カタカナをひらがなにして探す。
//   - BLOCKED_JA_ANYWHERE は、どこに含まれていても断る（普通の言葉に含まれない物だけ）。
//   - BLOCKED_JA_EDGE は、カタカナの複合語の中に偶然できる物（ヒューマン＋コード → まんこ、エセックス → せっくす）。
//     カタカナの続きの最初か最後にある時と、ひらがなの続きの中にある時だけ断る。
//   - ALLOWED_JA は、断る言葉を含む普通の言葉（ぱちんこ・がいじん・ぐれいぷにる など）。先に取り除いてから探す。
// - 英語: 記号・空白で区切った単語ごとに完全一致で探す（class の ass のような誤りを避ける）。
//   数字や記号の置き換え（n1gger など）はそろえてから比べる。区切りを入れてごまかした物（n.i.g.g.e.r）は、
//   文字だけをつないだ文字列から、長くて普通の言葉に含まれない物だけを探す。
//
// 言葉を足す時は、普通のボスの名前・技の名前に含まれないかを考え、moderation.test.ts に
// 「断る例」と「断らない例」を足す。

/** どこに含まれていても断る（ひらがなにそろえた形で比べる。漢字はそのまま）。 */
const BLOCKED_JA_ANYWHERE: readonly string[] = [
  // 露骨な性的な言葉
  "おまんこ", "ちんぽ", "おなにー", "ふぇらちお", "ぱいずり", "手こき",
  "強姦", "輪姦", "中出し", "射精", "精液", "陰茎", "膣内",
  // 差別語
  "きちがい", "気違い", "ちょんこ", "ちゃんころ", "穢多",
];

/** カタカナの続きの最初か最後・ひらがなの続きの中にある時だけ断る。 */
const BLOCKED_JA_EDGE: readonly string[] = ["まんこ", "ちんこ", "せっくす", "れいぷ", "がいじ"];

/** 上の言葉を含む普通の言葉（ひらがなにそろえた形）。 */
const ALLOWED_JA: readonly string[] = [
  "ぱちんこ", "がいじん", "がいじゅう", "しょうがいじ",
  "えせっくす", "させっくす", "うぇせっくす", "みどるせっくす", "ぐれいぷ",
];

/** 単語の完全一致で断る英語（小文字）。 */
const BLOCKED_EN_WORDS: ReadonlySet<string> = new Set([
  "nigger", "niggers", "nigga", "niggas", "faggot", "faggots", "fag", "fags",
  "kike", "kikes", "spic", "spics", "wetback", "wetbacks", "tranny", "trannies",
  "retard", "retards", "retarded",
  "cunt", "cunts", "whore", "whores", "slut", "sluts", "rape", "raped", "rapes", "rapist", "rapists",
  "blowjob", "blowjobs", "handjob", "handjobs", "dildo", "dildos", "pedo", "pedos", "pedophile", "pedophiles",
  "paedophile", "paedophiles", "porn", "porno",
]);

/** 文字だけをつないだ英語の中から探す、長くて普通の言葉に含まれない物。 */
const BLOCKED_EN_JOINED: readonly string[] = [
  "nigger", "nigga", "faggot", "blowjob", "handjob", "masturbat", "pedophil", "paedophil",
];

/** 上の物を含む普通の言葉（先に取り除いてから探す）。 */
const ALLOWED_EN_JOINED: readonly string[] = ["snigger"];

const LEET: Record<string, string> = { "0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i" };

/** カタカナをひらがなへ（長音「ー」はそのまま）。 */
function toHiragana(text: string): string {
  return text.replace(/[ァ-ヶ]/g, (c) => String.fromCharCode(c.charCodeAt(0) - 0x60));
}

/** NFKC・小文字にそろえ、文字（かな・漢字・英数字・長音）以外を除く。カタカナはカタカナのまま。 */
function stripJa(text: string): string {
  return text.normalize("NFKC").toLowerCase().replace(/[^\p{L}\p{N}ー]/gu, "");
}

/** 日本語の比較用: stripJa の上でカタカナをひらがなに。 */
export function normalizeJa(text: string): string {
  return toHiragana(stripJa(text));
}

/** 英語の単語の比較用: NFKC・小文字・置き換え文字をそろえる（区切りは残す）。 */
function normalizeEn(text: string): string {
  return text.normalize("NFKC").toLowerCase().replace(/[013457@$!]/g, (c) => LEET[c] ?? c);
}

function removeAll(text: string, words: readonly string[]): string {
  let out = text;
  for (const w of words) out = out.split(w).join("");
  return out;
}

function findJa(text: string): string | null {
  const stripped = stripJa(text);
  const all = removeAll(toHiragana(stripped), ALLOWED_JA);
  for (const w of BLOCKED_JA_ANYWHERE) {
    if (all.includes(toHiragana(w.normalize("NFKC")))) return w;
  }
  // ひらがなで書いた物は、どこにあっても断る
  for (const run of stripped.match(/[ぁ-ゖー]+/g) ?? []) {
    const r = removeAll(run, ALLOWED_JA);
    for (const w of BLOCKED_JA_EDGE) {
      if (r.includes(w)) return w;
    }
  }
  // カタカナの続きは、最初か最後にある時だけ（ヒューマンコード・エセックス・グレイプニルを断らない）
  for (const run of stripped.match(/[ァ-ヺー]+/g) ?? []) {
    const r = removeAll(toHiragana(run), ALLOWED_JA);
    for (const w of BLOCKED_JA_EDGE) {
      if (r.startsWith(w) || r.endsWith(w)) return w;
    }
  }
  return null;
}

function findEn(text: string): string | null {
  const en = normalizeEn(text);
  for (const token of en.split(/[^a-z]+/)) {
    if (BLOCKED_EN_WORDS.has(token)) return token;
  }
  const joined = removeAll(en.replace(/[^a-z]/g, ""), ALLOWED_EN_JOINED);
  for (const w of BLOCKED_EN_JOINED) {
    if (joined.includes(w)) return w;
  }
  return null;
}

/** 1つの文字列に断る言葉があれば、その言葉（記録用）を返す。無ければ null。 */
export function findBlockedWord(text: string): string | null {
  if (text.length === 0) return null;
  return findJa(text) ?? findEn(text);
}

/** payload の中の文字列（キーは含めない）を全部集める。深さと数に上限を付ける（payload の大きさは別に制限済み）。 */
function collectStrings(value: unknown, out: string[], depth = 0): void {
  if (depth > 12 || out.length > 5000) return;
  if (typeof value === "string") {
    out.push(value);
  } else if (Array.isArray(value)) {
    for (const v of value) collectStrings(v, out, depth + 1);
  } else if (value !== null && typeof value === "object") {
    for (const v of Object.values(value as Record<string, unknown>)) collectStrings(v, out, depth + 1);
  }
}

/** 公開する payload に断る言葉があれば、その言葉を返す。無ければ null。 */
export function findBlockedWordInPayload(payload: Record<string, unknown>): string | null {
  const strings: string[] = [];
  collectStrings(payload, strings);
  for (const s of strings) {
    const found = findBlockedWord(s);
    if (found !== null) return found;
  }
  return null;
}
