class_name RBMAccountStats
extends RefCounted

## アカウントページの「挑戦」「勝利」の回数と、記録を始めた日（2026-12-03。表示専用の数え上げ。戦闘・乱数・保存データの中身には触れない）。
## 数えるのは挑戦の戦闘（オンライン・手元に保存したボスの両方）。TEST BATTLE・クリアチェックは数えない。
## - 挑戦: 戦闘を始めた時（「挑戦する」）と、「もう一度挑戦」「最初からやり直す」で新しい戦闘を始めた時に1回。
## - 勝利: 挑戦の戦闘で勝った時に1回（RBMChallengeBattleView.challenge_won）。
## 保存はアカウントごとの手元のファイル（討伐記録と同じ置き場の隣 account_stats/<アカウント>.json）。Steam Cloud には置かない。
## この版より前の戦闘は数えていない（記録を始めた日 since を出す）。壊れたファイルは脇へ避けて0から数え直す。
## 2026-12-07: アカウントの画像（avatar。RBMAvatar の id、空＝初期のアイコン）と、サーバー（公開したボスの作者の画像）へ
## 伝え終わったか（avatar_synced）も同じファイルに置く。伝えられなかった時は、次にアカウントページを開いた時・公開した後に送り直す。
## 2026-12-07: アカウントページの名前（name）も同じファイルに置く。ユーザー「Steam のアカウント名だと個人情報がもれるので自分で
## 設定できるように、初期は無名」。空＝無名（表示は tr("無名")）。Steam の名前は使わない。
## 2026-12-08 ユーザー「アカウント名は作者名にも使おう」: 公開する時に作者名として送り（RBMBossPublisher）、名前を変えたら公開済みの
## ボスの作者名も書き換える（set-author-avatar に author_name を付ける）。サーバーに伝えた名前を name_synced に覚える（無い＝空の名前
## を伝えた扱い。今までのボスの作者名は空なので、名前を決めていない人は何も送らない）。

## 2027-01-02: ほかの人のボスを倒した記録・挑戦状の名簿に、名前と画像をのせるか（show_records、初期は のせる）と、サーバーに伝えた値
## （show_records_synced）も同じファイルに置く。

const FORMAT := "rbm_account_stats"
const VERSION := 1
const SUBDIR_NAME := "account_stats"
## 名前の長さの上限（ボスの作者名 RBMCreatorDraft.MAX_AUTHOR_NAME_LENGTH と同じ）
const MAX_NAME_LENGTH := 20

var account_id := RBMDefeatRecord.LOCAL_ACCOUNT
var data: Dictionary = {}

func _init(account: String = RBMDefeatRecord.LOCAL_ACCOUNT) -> void:
	account_id = RBMDefeatRecord.sanitize_account(account)

static func stats_dir() -> String:
	return RBMLocalStageRepository.stages_dir().get_base_dir() + "/" + SUBDIR_NAME

func path() -> String:
	return "%s/%s.json" % [stats_dir(), account_id]

func empty() -> Dictionary:
	return {"format": FORMAT, "version": VERSION, "account": account_id, "since": int(Time.get_unix_time_from_system()), "challenges": 0, "wins": 0,
		"avatar": RBMAvatar.DEFAULT, "avatar_synced": true, "name": "", "name_synced": "", "show_records": true, "show_records_synced": true}

## 読む（無ければ今日から始める記録を作って保存する）。
func load_stats() -> Dictionary:
	data = {}
	var p := path()
	if FileAccess.file_exists(p):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(p)) == OK and json.data is Dictionary and str(json.data.get("format", "")) == FORMAT:
			var d: Dictionary = json.data
			data = {"format": FORMAT, "version": VERSION, "account": account_id, "since": maxi(0, int(d.get("since", 0))),
				"challenges": maxi(0, int(d.get("challenges", 0))), "wins": maxi(0, int(d.get("wins", 0))),
				"avatar": RBMAvatar.normalize(str(d.get("avatar", ""))), "avatar_synced": bool(d.get("avatar_synced", true)),
				"name": sanitize_name(str(d.get("name", ""))), "name_synced": sanitize_name(str(d.get("name_synced", ""))),
				"show_records": d.get("show_records", true) != false, "show_records_synced": d.get("show_records_synced", true) != false}
		else:
			DirAccess.rename_absolute(p, p + ".corrupt.%d" % int(Time.get_unix_time_from_system()))
	if data.is_empty():
		data = empty()
		_save()
	return data

func add_challenge() -> void:
	_add("challenges")

func add_win() -> void:
	_add("wins")

func _add(key: String) -> void:
	load_stats()
	data[key] = int(data.get(key, 0)) + 1
	_save()

func _save() -> bool:
	DirAccess.make_dir_recursive_absolute(stats_dir())
	return RBMLocalStageRepository._atomic_write(path(), JSON.stringify(data, "\t", false))

func challenges() -> int:
	return int(data.get("challenges", 0))

func wins() -> int:
	return int(data.get("wins", 0))

func since_unix() -> int:
	return int(data.get("since", 0))

## アカウントの画像（RBMAvatar の id。空＝初期のアイコン）。
func avatar() -> String:
	return RBMAvatar.normalize(str(data.get("avatar", RBMAvatar.DEFAULT)))

## 保存した画像だけを読む（ファイルが無くても作らない。公開の時に作者の画像として送る）。
static func saved_avatar(account: String) -> String:
	var p := RBMAccountStats.new(account).path()
	if not FileAccess.file_exists(p):
		return RBMAvatar.DEFAULT
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) != OK or not (json.data is Dictionary):
		return RBMAvatar.DEFAULT
	return RBMAvatar.normalize(str((json.data as Dictionary).get("avatar", "")))

## アカウントページの名前（空＝まだ決めていない。表示は「無名」）。
func player_name() -> String:
	return sanitize_name(str(data.get("name", "")))

## 名前を決めた時（空にすると無名へ戻る）。
func set_player_name(text: String) -> void:
	load_stats()
	data["name"] = sanitize_name(text)
	_save()

## 自分の公開したボスの作者名へ、まだ伝えていない名前があるか。
func name_needs_sync() -> bool:
	return player_name() != sanitize_name(str(data.get("name_synced", "")))

## サーバーへ名前を伝え終わった時（断られた名前も、同じ名前を何度も送らないようにここで覚える）。伝えている間に別の名前へ
## 変えていたら、そちらはまだ伝えていないので何もしない。
func mark_name_synced(text: String) -> void:
	load_stats()
	if player_name() == sanitize_name(text):
		data["name_synced"] = sanitize_name(text)
		_save()

## 倒した人の記録・挑戦状の名簿に、名前と画像をのせるか（2027-01-02）。
func show_records() -> bool:
	return data.get("show_records", true) != false

func set_show_records(on: bool) -> void:
	load_stats()
	data["show_records"] = on
	_save()

## サーバーに伝えた値と違うか。
func show_records_needs_sync() -> bool:
	return show_records() != (data.get("show_records_synced", true) != false)

func mark_show_records_synced(on: bool) -> void:
	load_stats()
	data["show_records_synced"] = on
	_save()

## 記録・名簿と一緒にサーバーへ送る、名前・画像・のせる／のせない（_shared/player_profile.ts の形）。
func record_profile() -> Dictionary:
	load_stats()
	return {"name": player_name(), "avatar": avatar(), "show_records": show_records()}

## 保存した名前だけを読む（ファイルが無くても作らない。公開の時に作者名として送る）。空＝無名。
static func saved_name(account: String) -> String:
	var p := RBMAccountStats.new(account).path()
	if not FileAccess.file_exists(p):
		return ""
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) != OK or not (json.data is Dictionary):
		return ""
	return sanitize_name(str((json.data as Dictionary).get("name", "")))

## 名前に使える形へ（改行・制御文字を除き、前後の空白を取り、上限の長さで切る）。
static func sanitize_name(text: String) -> String:
	var out := ""
	for i in range(text.length()):
		var c := text.unicode_at(i)
		if c < 32 or c == 127:
			continue
		out += char(c)
	return out.strip_edges().left(MAX_NAME_LENGTH).strip_edges()

## サーバーへ伝え終わっていない画像があるか。
func avatar_needs_sync() -> bool:
	return not bool(data.get("avatar_synced", true))

## 画像を選んだ時（サーバーへ伝えるまでは avatar_synced=false）。
func set_avatar(id: String) -> void:
	load_stats()
	data["avatar"] = RBMAvatar.normalize(id)
	data["avatar_synced"] = false
	_save()

## サーバーへ伝え終わった時。伝えている間に別の画像へ変えていたら、そちらはまだ伝えていないので何もしない。
func mark_avatar_synced(id: String) -> void:
	load_stats()
	if avatar() == RBMAvatar.normalize(id):
		data["avatar_synced"] = true
		_save()

## 今のアカウント（挑戦の画面の討伐記録・回数と同じ決め方）: ゲームとして動いている時（窓があり、保存先をテスト用に
## 差し替えていない）は Steam のアカウント、それ以外は LOCAL_ACCOUNT。
static func account_for(steam_id: String) -> String:
	if DisplayServer.get_name() == "headless" or not RBMLocalStageRepository._stages_dir_override.is_empty():
		return RBMDefeatRecord.LOCAL_ACCOUNT
	return RBMDefeatRecord.sanitize_account(steam_id)
