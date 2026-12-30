class_name RBMHomeNews
extends Node
## ホームの「おしらせ」と「つづき」（2026-12-21 ユーザー決定のホーム案A）。
## つづき: 手元に保存したボス戦のうち、最後に直した1つ（押すとボス作成でその続きを開く）。
## おしらせ: 自分がオンラインに公開しているボス（新しく直した順に最大 MAX_CHECK 体）の挑戦者の数を、起動して最初にホームへ
## 来た時に1回だけサーバーに尋ねる（search-bosses に公開ボスの id を入れる。1体につき1回）。前に見た数より増えていれば
## 「「名前」に新しく N人 が挑戦しました」。前に見た数は保存の置き場の home_news.json（初めての時は「新しく」を付けない）。
## サーバーは Supabase の無料プランのまま（2026-12-21 ユーザー決定）なので、起動している間に何度も尋ねない。
## 通信できない・まだ公開していない時は、手元だけで分かる文を出す（エラーは出さない）。

signal news_changed(text: String)
## 新しい挑戦者がいた時だけ（文は先に news_changed で届く）。ホームの窓が通知音を鳴らして「NEW」を付ける（RBMHomeNotice）
signal arrived

const FILE_NAME := "home_news.json"
const MAX_CHECK := 5

## RBMBossApiAdapter と同じ search_bosses(query, limit) を持つもの（テストで差し替える）。null なら作る。
var api: Node
## 今のおしらせ（言語を切り替えても出し直せるように、文ではなく中身で持つ）: {"kind": "local"|"new"|"first", "name", "count"}
var message: Dictionary = {"kind": "local"}
var _asked := false
var _busy := false

static func seen_path() -> String:
	return RBMLocalStageRepository.stages_dir().get_base_dir() + "/" + FILE_NAME

## 最後に直した保存したボス戦（無ければ空）。
static func continue_entry() -> Dictionary:
	var best: Dictionary = {}
	for e in RBMLocalStageRepository.list():
		if best.is_empty() or int(e.get("updated_unix_time", 0)) > int(best.get("updated_unix_time", 0)):
			best = e
	return best

## 公開しているボス（新しく直した順に最大 MAX_CHECK 体）: [{"id", "name"}]
static func published_entries() -> Array:
	var rows: Array = []
	for e in RBMLocalStageRepository.list():
		var online_id := str(e.get("online_boss_id", ""))
		if bool(e.get("online_published", false)) and not online_id.is_empty():
			rows.append({"id": online_id, "name": str(e.get("boss_name", "")), "updated": int(e.get("updated_unix_time", 0))})
	rows.sort_custom(func(a, b): return int(a["updated"]) > int(b["updated"]))
	return rows.slice(0, MAX_CHECK)

## 手元だけで分かる文（尋ねる前・尋ねられなかった時）。
static func local_text() -> String:
	var sticker := RBMBossBookRecord.unseen()
	if sticker != "":
		return TranslationServer.translate("図鑑に「%s」のシールが増えました") % RBMCreatorAppearanceCatalog.display_name(sticker)
	if published_entries().is_empty():
		return TranslationServer.translate("カセットを公開すると、おしらせが届きます")
	return TranslationServer.translate("新しいおしらせはありません")

## 今のおしらせの文（今の言語で）。
func current_text() -> String:
	match str(message.get("kind", "local")):
		"new":
			return _with_name(tr("「%s」に新しく %d人 が挑戦しました"), str(message["name"]), int(message["count"]))
		"first":
			return _with_name(tr("「%s」に %d人 が挑戦しました"), str(message["name"]), int(message["count"]))
	return local_text()

## 名前と人数を入れた文。窓の1行に入らない時は、文の終わりではなく名前の方を「…」で短くする（何人かが読めるように）。
static func _with_name(format: String, boss_name: String, count: int) -> String:
	return RBMDesktop.fit_name(func(shown: String) -> String: return RBMPlural.fix(format % [shown, count]), boss_name,
		(RBMDesktopHome.NEWS_WINDOW.size.x - 24.0) * RBMDesktop.K)

## ホームへ来た時に呼ぶ。最初の1回だけサーバーに尋ねる（2回目からは今の文のまま）。
func refresh() -> void:
	news_changed.emit(current_text())
	if _asked or _busy:
		return
	var rows := published_entries()
	if rows.is_empty():
		return
	if api == null:
		if DisplayServer.get_name() == "headless" or RBMSupabaseConfig.url().is_empty():
			return
		api = RBMBossApiAdapter.new()
		api.name = "HomeNewsApi"
		add_child(api)
	_asked = true
	_busy = true
	var counts := {}
	for row in rows:
		var response: Dictionary = await api.search_bosses(str(row["id"]), 1)
		if not bool(response.get("ok", false)):
			continue
		for b in response.get("bosses", []):
			if b is Dictionary and str(b.get("id", "")) == str(row["id"]):
				counts[str(row["id"])] = int(b.get("challenge_count", 0))
	_busy = false
	if counts.is_empty():
		return
	var seen := _load_seen()
	var first_time := seen.is_empty()
	var best_id := ""
	var best_new := 0
	for row in rows:
		var id := str(row["id"])
		if not counts.has(id):
			continue
		var gained := int(counts[id]) - int(seen.get(id, 0))
		if gained > best_new:
			best_new = gained
			best_id = id
	for id in counts:
		seen[id] = counts[id]
	_save_seen(seen)
	if best_id.is_empty():
		return
	var boss_name := ""
	for row in rows:
		if str(row["id"]) == best_id:
			boss_name = str(row["name"]).strip_edges()
	if boss_name.is_empty():
		boss_name = tr("無名")
	if boss_name.length() > 12:
		boss_name = boss_name.substr(0, 11) + "…"
	message = {"kind": "first" if first_time else "new", "name": boss_name, "count": best_new}
	news_changed.emit(current_text())
	arrived.emit()

func _load_seen() -> Dictionary:
	if not FileAccess.file_exists(seen_path()):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(seen_path()))
	if parsed is Dictionary and parsed.get("counts") is Dictionary:
		return parsed["counts"]
	return {}

func _save_seen(counts: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(seen_path().get_base_dir())
	var f := FileAccess.open(seen_path(), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"format": "rbm_home_news", "version": 1, "counts": counts}))
	f.close()
