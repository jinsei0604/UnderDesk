extends RefCounted
## いいね・通報・挑戦状の記録の、手元の控え（2027-01-02）。アカウントごとのファイル（回数・討伐記録と同じ置き場の隣 social/<アカウント>.json）。
## - likes: いいねを付けたボス。pending: まだサーバーに届いていない、付ける（true）・外す（false）。次の機会に送る。
## - reported: 通報したボス（もう一度送らないように）。
## - letters: サーバーに届けた挑戦状と、その時のターン（まだの物・もっと短くなった物だけを送るため）。
## persistent = false（保存先を分けていない画面の無いテスト）は、ファイルに書かずにメモリにだけ持つ。

const FORMAT := "rbm_social"
const VERSION := 1
const SUBDIR_NAME := "social"

var account_id := RBMDefeatRecord.LOCAL_ACCOUNT
var persistent := true
var data: Dictionary = {}

func _init(account: String = RBMDefeatRecord.LOCAL_ACCOUNT, persist := true) -> void:
	account_id = RBMDefeatRecord.sanitize_account(account)
	persistent = persist
	data = empty()
	if persistent:
		_load()

func empty() -> Dictionary:
	return {"format": FORMAT, "version": VERSION, "account": account_id, "likes": {}, "pending": {}, "reported": {}, "letters": {}}

func path() -> String:
	return "%s/%s/%s.json" % [RBMLocalStageRepository.stages_dir().get_base_dir(), SUBDIR_NAME, account_id]

func _load() -> void:
	var p := path()
	if not FileAccess.file_exists(p):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) != OK or not json.data is Dictionary or str(json.data.get("format", "")) != FORMAT:
		DirAccess.rename_absolute(p, p + ".corrupt.%d" % int(Time.get_unix_time_from_system()))
		return
	for key: String in ["likes", "pending", "reported"]:
		var saved: Variant = json.data.get(key, {})
		if saved is Dictionary:
			for id in saved:
				if saved[id] is bool:
					data[key][str(id)] = saved[id]
	var letters: Variant = json.data.get("letters", {})
	if letters is Dictionary:
		for id in letters:
			if letters[id] is float or letters[id] is int:
				data["letters"][str(id)] = maxi(0, int(letters[id]))

func _save() -> void:
	if persistent:
		DirAccess.make_dir_recursive_absolute(path().get_base_dir())
		RBMLocalStageRepository._atomic_write(path(), JSON.stringify(data, "\t", false))

func is_liked(boss_id: String) -> bool:
	return (data["likes"] as Dictionary).has(boss_id)

## いいねを付ける・外す（まだ届いていない物として覚える）。
func set_like(boss_id: String, on: bool) -> void:
	if on:
		data["likes"][boss_id] = true
	else:
		(data["likes"] as Dictionary).erase(boss_id)
	data["pending"][boss_id] = on
	_save()

func pending_likes() -> Dictionary:
	return (data["pending"] as Dictionary).duplicate()

## サーバーに届いた。送っている間に付け直していたら、その分はまだ届いていないまま残す。
func like_delivered(boss_id: String, on: bool) -> void:
	if (data["pending"] as Dictionary).get(boss_id) == on:
		(data["pending"] as Dictionary).erase(boss_id)
		_save()

## サーバーに断られた（自分のボス・公開が終わったボスなど）: 付けなかったことにする。
func like_refused(boss_id: String) -> void:
	(data["pending"] as Dictionary).erase(boss_id)
	(data["likes"] as Dictionary).erase(boss_id)
	_save()

func is_reported(boss_id: String) -> bool:
	return (data["reported"] as Dictionary).has(boss_id)

func mark_reported(boss_id: String) -> void:
	data["reported"][boss_id] = true
	_save()

## cleared = {id: {"turns": 数}}（RBMAuthorRecord）のうち、まだ届けていない物・前より短いターンの物 [{"id", "turns"}]。
## ターンのわからない物（Steam の実績から戻した物）は届けない。
func letters_to_send(cleared: Dictionary) -> Array:
	var out: Array = []
	for id in cleared:
		var turns := int((cleared[id] as Dictionary).get("turns", 0))
		var sent := int((data["letters"] as Dictionary).get(id, 0))
		if turns > 0 and (sent <= 0 or turns < sent):
			out.append({"id": str(id), "turns": turns})
	return out

func letters_delivered(sent: Array, saved: Array) -> void:
	for l: Dictionary in sent:
		if saved.has(l.id):
			data["letters"][l.id] = l.turns
	_save()
