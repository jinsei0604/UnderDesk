class_name RBMBossBookRecord
extends RefCounted
## ボス図鑑の記録（2026-12-30 ユーザー決定）: ボスを完成させて（＝戦える状態で）保存すると、その見た目のボスのシールが図鑑に貼られる。
## - 一度貼ったシールは、そのボス戦を後から消しても残る（保存の置き場の boss_book.json。体験版と製品版は別の置き場）。
## - 図鑑ができる前に保存したボス戦・体験版から引き継いだボス戦も数える（opened() が保存したボス戦と合わせる）。
## - 保存したボス戦のファイル・戦闘には触れない。

const FILE_NAME := "boss_book.json"

static func path() -> String:
	return RBMLocalStageRepository.stages_dir().get_base_dir() + "/" + FILE_NAME

## 図鑑に並べるボス（この版で使える見た目。番号の順）
static func bosses() -> Array[String]:
	var out: Array[String] = []
	for entry in RBMCreatorAppearanceCatalog.ENTRIES:
		if RBMEdition.allows_appearance(str(entry["id"])):
			out.append(str(entry["id"]))
	return out

## シールが貼ってあるボス（番号の順）。保存したボス戦のうち、まだ記録に無い物もここで記録に足す。
static func opened() -> Array[String]:
	var data := _read()
	var known: Dictionary = data["opened"]
	var before := known.size()
	if not bosses().all(func(id: String) -> bool: return known.has(id)):
		known.merge(_saved_looks(known))
	if known.size() > before:
		_write(data)
	return bosses().filter(func(id: String) -> bool: return known.has(id))

## 保存できた時に呼ぶ。このボスのシールが新しく増えたなら true。
static func note_saved(stage_id: String, draft: RBMCreatorDraft) -> bool:
	var id := draft.appearance_id
	if not bosses().has(id):
		return false
	var data := _read()
	if data["opened"].has(id) or not draft.is_playable():
		return false
	var others := _saved_looks(data["opened"], stage_id)
	data["opened"].merge(others)
	data["opened"][id] = true
	var fresh := not others.has(id)
	if fresh:
		data["unseen"] = id
	_write(data)
	return fresh

## まだ図鑑で見ていない、一番新しいシール（無ければ空）。ホームの「おしらせ」に出す。
static func unseen() -> String:
	var id: String = _read()["unseen"]
	return id if bosses().has(id) else ""

static func mark_seen() -> void:
	var data := _read()
	if data["unseen"] != "":
		data["unseen"] = ""
		_write(data)

## 戦える状態で保存してあるボス戦の、known にまだ無い見た目 {appearance_id: true}（except の stage_id は数えない）。
## ファイルの見た目だけを先に読み、まだ無い見た目のボス戦だけを組み立てて確かめる（保存が100体あっても待たせない）。
static func _saved_looks(known: Dictionary, except := "") -> Dictionary:
	var out := {}
	var dir := RBMLocalStageRepository.stages_dir()
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for file_name in DirAccess.get_files_at(dir):
		var stage_id := file_name.get_basename()
		if not file_name.ends_with(".json") or stage_id == except or not RBMLocalStageRepository._is_valid_stage_id(stage_id):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(dir.path_join(file_name))) != OK or not (json.data is Dictionary) or not (json.data.get("draft") is Dictionary):
			continue
		var look := str(json.data["draft"].get("appearance_id", ""))
		if known.has(look) or out.has(look):
			continue
		var saved := RBMLocalStageRepository.load_stage(stage_id)
		if not bool(saved.get("ok", false)):
			continue
		var draft := RBMCreatorDraft.new()
		draft.restore_from_saved_dict(saved.get("draft_data", {}))
		if draft.is_playable():
			out[draft.appearance_id] = true
	return out

static func _read() -> Dictionary:
	var out := {"opened": {}, "unseen": ""}
	if not FileAccess.file_exists(path()):
		return out
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path())) != OK or not (json.data is Dictionary):
		return out
	if json.data.get("opened") is Array:
		for id in json.data["opened"]:
			if id is String:
				out["opened"][id] = true
	if json.data.get("unseen") is String:
		out["unseen"] = json.data["unseen"]
	return out

static func _write(data: Dictionary) -> void:
	RBMLocalStageRepository._atomic_write(path(), JSON.stringify({"format": "rbm_boss_book", "version": 1, "opened": data["opened"].keys(), "unseen": data["unseen"]}))
