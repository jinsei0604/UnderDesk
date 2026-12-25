class_name RBMAuthorChallenges
extends RefCounted
## HAMALからの挑戦状（2026-12-24 ユーザーの依頼、2026-12-25 名前・順番・称号・物語を決定）の中身: 作者 HAMAL が作った難しいボス戦。
## 箱（BOXES）に15個ずつ入っている。ネットにつながなくても遊べる。
## data_bossmaker/author_challenge/<id>.json = {format, version, boss, title, title_en, after, draft}。draft はボス作成が保存する形
## （RBMCreatorDraft.to_saved_dict()）そのままなので、ボス作成で作ったボスと入れ替えられる。
## - 名前 = draft.boss_name、手紙の物語 = draft.author_notes（倒す前）と after（倒した後の続き）、仲間 = draft.party_character_ids。
## - 名前・技の名前・物語は日本語で入れておき、出す時に今の言語にする（localization/ui_strings.csv）。
## - 称号（title・title_en）は、日本語と英語のどちらで付けるかを自分で選べるので、両方をファイルに持つ（ユーザー決定）。
## - 手紙には攻略のヒントも勝利条件も書かない（ユーザー決定）。
## - 体験版には出さない（体験版のボスは4体だけなので）。
##
## 箱を足す時（第2弾など）: BOXES に1つ足し、その15個のファイルを DIR に置く。画面には「つぎの箱」が出て、番号は続きになる。
## 箱の15個を全部倒すと、その箱の特別な称号（title・title_en）と手紙（letter）がもらえる。英語は ui_strings.csv に足す。

const DIR := "res://data_bossmaker/author_challenge/"
const FORMAT := "mc_author_challenge"
## 第1弾の並ぶ順（その1〜その15）
const ORDER: Array[String] = ["slime", "wolf", "ghost", "knight", "golem", "plush", "astronaut", "flower", "lava", "gentleman", "lion", "clock",
	"hero_boss", "musha", "dragon"]
## 箱: id（特別な称号の id を兼ねる）、中の挑戦状、全部倒した時の称号と手紙
const BOXES: Array[Dictionary] = [
	{"id": "fleece", "ids": ORDER, "title": "金羊毛の英雄", "title_en": "Golden Fleece Hero",
		"letter": "十五通の挑戦状をすべて返してくれてありがとう。HAMALの称号は君のものだ。次回の挑戦状に期待していてくれ。"},
]
## 裏ボス（2026-12-25 ユーザーの依頼「全部倒したら裏ボスとして HAMAL 自身を入れたい」）。まだ中身のファイルが無いので、どこにも出ない。
## 入れる時にすること:
##  1. DIR に hamal.json を置く（ほかの挑戦状と同じ形）。これだけで、全部の箱を倒した人の画面に「最後の挑戦状」として出て、
##     戦える・称号をもらえる・実績 AUTHOR_HAMAL が解除される（Steamworks にも同じ名前の実績を作る）。箱の数には入らない。
##  2. 名前・技・物語の英語を localization/ui_strings.csv に足す。HAMAL の見た目は、ほかのボスと同じように登録する。
##  3. あらわれる時の演出は RBMAuthorChallengeEntry._reveal_secret()、テレビへの入り方は _on_challenge_requested() で id == SECRET の時に分ける。
const SECRET := "hamal"

static var _raw: Dictionary = {}
## テスト用（箱が2つある時）。空なら BOXES。
static var boxes_for_testing: Array[Dictionary] = []

static func is_available() -> bool:
	return not RBMEdition.is_demo()

static func boxes() -> Array[Dictionary]:
	return BOXES if boxes_for_testing.is_empty() else boxes_for_testing

## 箱1つ（無い id は空）。
static func box(box_id: String) -> Dictionary:
	for b in boxes():
		if b.id == box_id:
			return b
	return {}

## その挑戦状が入っている箱の id（裏ボスは空）。
static func box_of(id: String) -> String:
	for b in boxes():
		if (b.ids as Array).has(id):
			return b.id
	return ""

static func has(id: String) -> bool:
	return ids().has(id)

## 入っている挑戦状の id（箱の順。裏ボスの中身があれば、その後ろに足す）。
static func ids() -> Array[String]:
	var out: Array[String] = []
	for b in boxes():
		out.append_array(b.ids)
	if not raw(SECRET).is_empty():
		out.append(SECRET)
	return out

## その箱を全部倒したか。
static func box_cleared(box_id: String, cleared: Array[String]) -> bool:
	var b := box(box_id)
	return not b.is_empty() and (b.ids as Array).all(func(id: String) -> bool: return cleared.has(id))

## 全部の箱を倒したか（裏ボスは数えない）。
static func all_cleared(cleared: Array[String]) -> bool:
	return boxes().all(func(b: Dictionary) -> bool: return box_cleared(b.id, cleared))

## 裏ボスに挑戦できるか（中身があって、全部の箱を倒した）。
static func secret_open(cleared: Array[String]) -> bool:
	return has(SECRET) and all_cleared(cleared)

## その何番か（箱をまたいで続きの番号。裏ボスは最後、無い id は 0）。
static func number(id: String) -> int:
	return ids().find(id) + 1

## ファイルの中身（日本語のまま）。壊れている・無い時は空。
static func raw(id: String) -> Dictionary:
	if box_of(id).is_empty() and id != SECRET:
		return {}
	if not _raw.has(id):
		var json := JSON.new()
		var path := DIR + id + ".json"
		var ok := FileAccess.file_exists(path) and json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary
		var data: Dictionary = json.data if ok else {}
		_raw[id] = data if str(data.get("format", "")) == FORMAT and data.get("draft") is Dictionary else {}
	return _raw[id]

## 今の言語の文。
static func text(ja: Variant) -> String:
	return "" if str(ja).is_empty() else str(TranslationServer.translate(str(ja)))

## 画面に出す1つ分: {id, box, number, secret, boss, name, title, story, after, party[]}（今の言語。称号だけは自分で選んだ言語）。
## secret = 裏ボス。
static func entry(id: String, title_language := "") -> Dictionary:
	var r := raw(id)
	if r.is_empty():
		return {}
	var d: Dictionary = r["draft"]
	var party: Array[String] = []
	for ally in d.get("party_character_ids", []):
		party.append(str(ally))
	return {"id": id, "box": box_of(id), "number": number(id), "secret": id == SECRET, "boss": str(r.get("boss", id)), "name": text(d.get("boss_name", "")),
		"title": title(id, title_language), "story": text(d.get("author_notes", "")), "after": text(r.get("after", "")), "party": party}

## 画面に出す全部（箱の順）。cleared で全部の箱を倒していれば、最後に裏ボスを足す。
static func entries(cleared: Array[String] = [], title_language := "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in ids():
		if id == SECRET and not secret_open(cleared):
			continue
		var e := entry(id, title_language)
		if not e.is_empty():
			out.append(e)
	return out

# ---------------------------------------------------------------------------
# 称号

## 称号の言語。"" = 今の画面の言語。
static func title_language(chosen: String) -> String:
	if chosen == "ja" or chosen == "en":
		return chosen
	return "ja" if TranslationServer.get_locale().begins_with("ja") else "en"

## 称号の名前。id = 挑戦状の id か、箱の id（特別な称号）。無い id は空。language: "ja"・"en"・""（今の画面の言語）。
static func title(id: String, language := "") -> String:
	var from := box(id)
	if from.is_empty():
		from = raw(id)
	return str(from.get("title" if title_language(language) == "ja" else "title_en", ""))

## 箱を全部倒した時の特別な称号か。
static func is_special(title_id: String) -> bool:
	return not box(title_id).is_empty()

## その称号の会員証に描くボス（特別な称号と、無い id は空 = HAMAL の印を描く）。
static func title_boss(title_id: String) -> String:
	return str(raw(title_id).get("boss", title_id)) if not is_special(title_id) and not raw(title_id).is_empty() else ""

## 何の証か（称号の一覧と、手に入れた時の窓に出す文）。
static func title_proof(title_id: String) -> String:
	if is_special(title_id):
		return text("%d通の挑戦状をすべて倒した証") % (box(title_id).ids as Array).size()
	return text("%sを倒した証") % text(raw(title_id).get("draft", {}).get("boss_name", ""))

## 持っている称号（倒した挑戦状の分と、全部倒した箱の特別な称号）。
static func owned_titles(cleared: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for id in ids():
		if cleared.has(id):
			out.append(id)
	for b in boxes():
		if box_cleared(b.id, cleared):
			out.append(b.id)
	return out

# ---------------------------------------------------------------------------

## 戦闘に使うボス（今の言語の名前・技の名前）。戦闘の中身（数字・行動）はファイルのまま。
static func draft(id: String) -> RBMCreatorDraft:
	var r := raw(id)
	if r.is_empty():
		return null
	var saved: Dictionary = (r["draft"] as Dictionary).duplicate(true)
	saved["boss_name"] = text(saved.get("boss_name", ""))
	saved["author_name"] = text(saved.get("author_name", ""))
	for skill in saved.get("skills", []):
		skill["name"] = text(skill.get("name", ""))
	var out := RBMCreatorDraft.new()
	out.restore_from_saved_dict(saved)
	return out
