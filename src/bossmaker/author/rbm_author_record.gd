class_name RBMAuthorRecord
extends RefCounted
## HAMALからの挑戦状の記録（2026-12-24）: 倒した挑戦状・挑んだ回数・倒した日と、アカウントにつけている称号。アカウントごとに手元の
## ファイルへ置く（討伐記録・回数と同じ置き場の隣 author_challenge/<アカウント>.json）。ネットは使わない。
## 称号は「倒した挑戦状の称号」と「箱を全部倒した時の特別な称号」だけを持つ（倒した記録がそのまま持っている称号になる）。消す操作は無い。

const FORMAT := "rbm_author_challenge"
const VERSION := 1
const SUBDIR_NAME := "author_challenge"

var account_id := RBMDefeatRecord.LOCAL_ACCOUNT
## {format, version, account,
##  tries: {id: 挑んだ回数},
##  cleared: {id: {at: 初めて倒した時刻, turns: 一番短いターン, tries: 何回目で初めて倒したか}}（at・tries の 0 = わからない）,
##  title: つけている称号の id（空＝なし）, title_language: 称号の言語（"ja"・"en"・"zh"・空＝画面の言語と同じ）,
##  boxes_seen: 全部倒した時の手紙を見せた箱の id, boxes_opened: 錠が外れる所を見せた箱の id, secret_seen: 裏ボスがあらわれる場面を見た}
var data: Dictionary = {}

func _init(account: String = RBMDefeatRecord.LOCAL_ACCOUNT) -> void:
	account_id = RBMDefeatRecord.sanitize_account(account)
	data = empty()

static func records_dir() -> String:
	return RBMLocalStageRepository.stages_dir().get_base_dir() + "/" + SUBDIR_NAME

func path() -> String:
	return "%s/%s.json" % [records_dir(), account_id]

func empty() -> Dictionary:
	return {"format": FORMAT, "version": VERSION, "account": account_id, "tries": {}, "cleared": {}, "title": "", "title_language": "",
		"boxes_seen": [], "boxes_opened": [], "secret_seen": false}

## 読む（ファイルが無ければ空。壊れたファイルは脇へ避ける）。
func load_record() -> RBMAuthorRecord:
	data = empty()
	var p := path()
	if not FileAccess.file_exists(p):
		return self
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) != OK or not json.data is Dictionary or str(json.data.get("format", "")) != FORMAT:
		DirAccess.rename_absolute(p, p + ".corrupt.%d" % int(Time.get_unix_time_from_system()))
		return self
	var tried: Variant = json.data.get("tries", {})
	if tried is Dictionary:
		for id in tried:
			if RBMAuthorChallenges.has(str(id)) and _count(tried[id]) > 0:
				data["tries"][str(id)] = _count(tried[id])
	var saved: Variant = json.data.get("cleared", {})
	if saved is Dictionary:
		for id in saved:
			if RBMAuthorChallenges.has(str(id)) and saved[id] is Dictionary:
				data["cleared"][str(id)] = {"at": _count(saved[id].get("at", 0)), "turns": _count(saved[id].get("turns", 0)), "tries": _count(saved[id].get("tries", 0))}
	var worn: Variant = json.data.get("title", "")
	data["title"] = worn if worn is String and owned_titles().has(worn) else ""
	var language: Variant = json.data.get("title_language", "")
	data["title_language"] = language if language is String and language in RBMLocale.SUPPORTED_LOCALES else ""
	for key: String in ["boxes_seen", "boxes_opened"]:
		var seen: Variant = json.data.get(key, [])
		if seen is Array:
			for b in seen:
				if b is String and not RBMAuthorChallenges.box(b).is_empty() and not data[key].has(b):
					data[key].append(b)
	var secret: Variant = json.data.get("secret_seen", false)
	data["secret_seen"] = secret is bool and secret
	return self

static func _count(v: Variant) -> int:
	return maxi(0, int(v)) if v is float or v is int else 0

func _save() -> bool:
	DirAccess.make_dir_recursive_absolute(records_dir())
	return RBMLocalStageRepository._atomic_write(path(), JSON.stringify(data, "\t", false))

func is_cleared(id: String) -> bool:
	return (data["cleared"] as Dictionary).has(id)

func cleared_ids() -> Array[String]:
	var out: Array[String] = []
	for id in RBMAuthorChallenges.ids():
		if is_cleared(id):
			out.append(id)
	return out

## 挑んだ回数（倒した挑戦状は、何回目で初めて倒したか。わからない時は 0）。
func tries(id: String) -> int:
	if is_cleared(id):
		return int(data["cleared"][id]["tries"])
	return int(data["tries"].get(id, 0))

## 初めて倒した時刻（UNIX 時間。まだ・わからない時は 0）。
func cleared_at(id: String) -> int:
	return int(data["cleared"][id]["at"]) if is_cleared(id) else 0

## 画面に出す全部（RBMAuthorChallenges.entries() に、挑んだ回数 tries と倒した時刻 at を足した物）。
func entries() -> Array[Dictionary]:
	var out := RBMAuthorChallenges.entries(cleared_ids(), title_language())
	for e in out:
		e["tries"] = tries(e.id)
		e["at"] = cleared_at(e.id)
	return out

## 挑む時に呼ぶ（戦闘が始まる時）。
func begin_try(id: String) -> void:
	if not RBMAuthorChallenges.has(id):
		return
	load_record()
	data["tries"][id] = int(data["tries"].get(id, 0)) + 1
	_save()

## 倒した時に呼ぶ。初めて倒した時だけ true（称号をもらえる時）。2回目からは、短いターンで倒した時だけ書き直す。
func mark_cleared(id: String, turns: int = 0) -> bool:
	if not RBMAuthorChallenges.has(id):
		return false
	load_record()
	var first := not is_cleared(id)
	if first:
		data["cleared"][id] = {"at": int(Time.get_unix_time_from_system()), "turns": maxi(0, turns), "tries": int(data["tries"].get(id, 0))}
	else:
		var before: int = data["cleared"][id]["turns"]
		if turns <= 0 or (before > 0 and turns >= before):
			return false
		data["cleared"][id]["turns"] = turns
	_save()
	return first

## 別のパソコンで倒した分を戻す（Steam の実績から。倒した日と回数はわからない）。
func restore_cleared(id: String) -> void:
	load_record()
	if RBMAuthorChallenges.has(id) and not is_cleared(id):
		data["cleared"][id] = {"at": 0, "turns": 0, "tries": 0}
		_save()

## 持っている称号の id。
func owned_titles() -> Array[String]:
	return RBMAuthorChallenges.owned_titles(cleared_ids())

## つけている称号の id（空＝つけていない）。
func worn_title() -> String:
	return str(data.get("title", ""))

## 称号をつける（空＝はずす）。持っていない称号はつけられない。
func wear_title(id: String) -> bool:
	load_record()
	if not id.is_empty() and not owned_titles().has(id):
		return false
	data["title"] = id
	return _save()

## 称号の言語（"ja"・"en"・"zh"・空＝画面の言語と同じ）。
func title_language() -> String:
	return str(data.get("title_language", ""))

func set_title_language(language: String) -> void:
	load_record()
	data["title_language"] = language if language in RBMLocale.SUPPORTED_LOCALES else ""
	_save()

## 全部倒したのに、まだ手紙と特別な称号を見せていない箱の id（無ければ空）。
func box_waiting() -> String:
	var cleared := cleared_ids()
	for b in RBMAuthorChallenges.boxes():
		if RBMAuthorChallenges.box_cleared(b.id, cleared) and not (data["boxes_seen"] as Array).has(b.id):
			return b.id
	return ""

func mark_box_seen(box_id: String) -> void:
	load_record()
	if not RBMAuthorChallenges.box(box_id).is_empty() and not (data["boxes_seen"] as Array).has(box_id):
		data["boxes_seen"].append(box_id)
		_save()

## 前の箱を全部倒して開けられるのに、まだ錠が外れる所を見せていない箱の id（無ければ空）。
func unlock_waiting() -> String:
	var cleared := cleared_ids()
	for b in RBMAuthorChallenges.boxes():
		if not str(b.get("needs", "")).is_empty() and RBMAuthorChallenges.box_open(b.id, cleared) and not (data["boxes_opened"] as Array).has(b.id):
			return b.id
	return ""

func mark_box_opened(box_id: String) -> void:
	load_record()
	if not RBMAuthorChallenges.box(box_id).is_empty() and not (data["boxes_opened"] as Array).has(box_id):
		data["boxes_opened"].append(box_id)
		_save()

## 裏ボスがあらわれる場面を見せる時か（挑戦できるようになって、まだ見せていない）。
func secret_waiting() -> bool:
	return data.get("secret_seen", false) != true and RBMAuthorChallenges.secret_open(cleared_ids())

func mark_secret_seen() -> void:
	load_record()
	data["secret_seen"] = true
	_save()
