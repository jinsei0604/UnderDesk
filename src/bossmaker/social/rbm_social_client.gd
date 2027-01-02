extends Node
## いいね・通報・倒した人の記録・挑戦状の名簿（2027-01-02）の、ゲームの中の窓口。RBMChallengeEntry が1つだけ持ち、挑戦の棚・戦闘の後・
## HAMALからの挑戦状・アカウントのページが同じ物を使う。画面は持たない（届いた・断られたを合図で知らせるだけ）。
##
## - いいねは手元に覚えてから送る。届かなければ残しておき、次に棚や挑戦状を開いた時に送る。サーバーに断られた時だけ取り消す。
## - 記録・名簿は見る時に読み、少しの間覚える（Supabase の無料の枠を使い過ぎないように）。
## - Steam を使えない時（窓の無いテスト・ログインしていない時）は何も送らない。読むだけの物は、自分の行なしで読む。

signal like_changed(boss_id: String, liked: bool, likes: int)
## 断られた（own = 自分のボス、not_found = 公開が終わった、limit = 多すぎる）
signal like_refused(boss_id: String, reason: String)
## 挑戦状の名簿・人数が新しくなった
signal letters_changed
## 自分のボスのいいねの数が届いた
signal my_likes_changed

const Store := preload("res://src/bossmaker/social/rbm_social_store.gd")
const BOARD_SECONDS := 60.0
const RETRY_SECONDS := 3.0
const TOTALS_SECONDS := 300.0
const REFUSALS := ["own", "not_found", "limit"]

## 通信する係（RBMOnlineChallengeRecorder）・今のアカウントの手元の控え（Store）・記録に出す名前など・通信してよいか
var recorder_source: Callable
var store_source: Callable
var profile_source: Callable
var allowed_source: Callable

## 記録・名簿の覚え {鍵: {"at", "state", "data"}}。state = loading・ok・failed
var _boards: Dictionary = {}
var _totals: Dictionary = {}
var _totals_at := -1
var _totals_busy := false
var _my_likes: Dictionary = {}
var _sending_likes := false
var _sending_letters := false
var _letters_again: Dictionary = {}

func allowed() -> bool:
	return allowed_source.is_valid() and bool(allowed_source.call())

func _recorder() -> RBMOnlineChallengeRecorder:
	return recorder_source.call()

func store() -> Store:
	return store_source.call()

## Steam の本人として送れるか（いいね・通報のボタンを押せるか）。
func can_send() -> bool:
	return allowed() and _recorder().steam_logged_on()

# --- いいね ----------------------------------------------------------------

func is_liked(boss_id: String) -> bool:
	return store().is_liked(boss_id)

func set_like(boss_id: String, on: bool) -> void:
	store().set_like(boss_id, on)
	send_likes()

## まだ届いていないいいねを1つずつ送る。
func send_likes() -> void:
	if _sending_likes or store().pending_likes().is_empty() or not can_send():
		return
	_sending_likes = true
	while true:
		var box := store()
		var pending := box.pending_likes()
		if pending.is_empty():
			break
		var boss_id: String = pending.keys()[0]
		var on: bool = pending[boss_id]
		var response: Dictionary = await _recorder().social("like", {"boss_id": boss_id, "liked": on})
		if bool(response.get("ok", false)):
			box.like_delivered(boss_id, on)
			if box.is_liked(boss_id) == on:
				like_changed.emit(boss_id, on, int(response.get("likes", 0)))
		elif str(response.get("server_error_kind", "")) in REFUSALS:
			box.like_refused(boss_id)
			like_refused.emit(boss_id, str(response.server_error_kind))
		else:
			break  # 届かなかった。次の機会に
	_sending_likes = false

# --- 通報 ------------------------------------------------------------------

func is_reported(boss_id: String) -> bool:
	return store().is_reported(boss_id)

func report(boss_id: String, reason: String) -> Dictionary:
	var response: Dictionary = await _recorder().social("report", {"boss_id": boss_id, "reason": reason})
	if bool(response.get("ok", false)):
		store().mark_reported(boss_id)
	return response

# --- 倒した人の記録・名簿 --------------------------------------------------------

## ボスを倒した人の記録 {"state": "ok"・"failed", "total", "first", "fast", "mine"}。
func boss_records(boss_id: String) -> Dictionary:
	return await _read_board("boss:" + boss_id, "boss_records", {"boss_id": boss_id})

## 新しい勝ちが数えられた時: 覚えている記録を捨てる。
func forget_boss_records(boss_id: String) -> void:
	_boards.erase("boss:" + boss_id)

## 挑戦状の名簿。今わかっている物をすぐ返し（state = loading・ok・failed）、古ければ読み直して letters_changed で知らせる。
## ids が2つ以上なら、その全部を倒した人の名簿。
func letter_board(ids: Array) -> Dictionary:
	if not allowed():
		return {"state": "failed"}
	var key := "letter:" + ",".join(PackedStringArray(ids))
	if not _fresh(key):
		_load_letter_board(key, ids)
	return _board(key)

func _load_letter_board(key: String, ids: Array) -> void:
	await _read_board(key, "letter_records", {"letters": ids})
	letters_changed.emit()

func _board(key: String) -> Dictionary:
	var kept: Dictionary = _boards.get(key, {})
	var out: Dictionary = (kept.get("data", {}) as Dictionary).duplicate()
	out["state"] = kept.get("state", "loading") if out.is_empty() else "ok"
	return out

## 読めなかった物は、少し待てばもう一度読みに行く。
func _fresh(key: String) -> bool:
	var kept: Dictionary = _boards.get(key, {})
	return not kept.is_empty() and (kept.state == "loading" or Time.get_ticks_msec() - int(kept.at) < (BOARD_SECONDS if kept.state == "ok" else RETRY_SECONDS) * 1000.0)

func _read_board(key: String, action: String, params: Dictionary) -> Dictionary:
	if not allowed():
		return {"state": "failed"}
	while _boards.get(key, {}).get("state", "") == "loading":
		await get_tree().process_frame
	if _fresh(key):
		return _board(key)
	_boards[key] = {"at": Time.get_ticks_msec(), "state": "loading", "data": _boards.get(key, {}).get("data", {})}
	var response: Dictionary = await _recorder().social(action, params, RBMOnlineChallengeRecorder.TICKET_IF_ANY)
	var ok := bool(response.get("ok", false))
	_boards[key] = {"at": Time.get_ticks_msec(), "state": "ok" if ok else "failed", "data": response if ok else _boards[key].data}
	return _board(key)

# --- HAMALからの挑戦状 --------------------------------------------------------

## 挑戦状を倒した人の数（わからない時は -1）。
func letter_total(id: String) -> int:
	return int(_totals.get(id, 0)) if _totals_at >= 0 else -1

## 挑戦状の画面を開いた時・倒した時: まだ届けていない記録を送り、無ければ人数だけを読む。cleared = RBMAuthorRecord の cleared。
func sync_letters(cleared: Dictionary) -> void:
	if not allowed():
		return
	var box := store()
	var rows := box.letters_to_send(cleared)
	if rows.is_empty() or not can_send():
		_read_totals()
		return
	if _sending_letters:
		_letters_again = cleared.duplicate(true)
		return
	_sending_letters = true
	var response: Dictionary = await _recorder().social("letter_sync", {"letters": rows, "profile": profile_source.call() if profile_source.is_valid() else {}})
	_sending_letters = false
	if bool(response.get("ok", false)):
		box.letters_delivered(rows, response.get("saved", []))
		for key: String in _boards.keys():
			if key.begins_with("letter:"):
				_boards.erase(key)
		_take_totals(response)
	if not _letters_again.is_empty():
		var again := _letters_again
		_letters_again = {}
		sync_letters(again)

func _read_totals() -> void:
	if _totals_busy or (_totals_at >= 0 and Time.get_ticks_msec() - _totals_at < TOTALS_SECONDS * 1000.0):
		return
	_totals_busy = true
	var response: Dictionary = await _recorder().social("letter_totals", {}, RBMOnlineChallengeRecorder.TICKET_NONE)
	_totals_busy = false
	if bool(response.get("ok", false)):
		_take_totals(response)

func _take_totals(response: Dictionary) -> void:
	if response.get("totals", null) is Dictionary:
		_totals = response.totals
		_totals_at = Time.get_ticks_msec()
	letters_changed.emit()

# --- アカウントのページ --------------------------------------------------------

## 自分が公開したボスのいいねの数 {ボスの id: 数}（まだ読んでいなければ空）。
func my_likes() -> Dictionary:
	return _my_likes

func read_my_likes() -> void:
	if not can_send():
		return
	var response: Dictionary = await _recorder().social("my_likes")
	if bool(response.get("ok", false)) and response.get("likes", null) is Dictionary and response.likes != _my_likes:
		_my_likes = response.likes
		my_likes_changed.emit()
