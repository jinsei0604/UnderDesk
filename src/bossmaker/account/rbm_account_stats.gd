class_name RBMAccountStats
extends RefCounted

## アカウントページの「挑戦」「勝利」の回数と、記録を始めた日（2026-12-03。表示専用の数え上げ。戦闘・乱数・保存データの中身には触れない）。
## 数えるのは挑戦の戦闘（オンライン・手元に保存したボスの両方）。TEST BATTLE・クリアチェックは数えない。
## - 挑戦: 戦闘を始めた時（「挑戦する」）と、「もう一度挑戦」「最初からやり直す」で新しい戦闘を始めた時に1回。
## - 勝利: 挑戦の戦闘で勝った時に1回（RBMChallengeBattleView.challenge_won）。
## 保存はアカウントごとの手元のファイル（討伐記録と同じ置き場の隣 account_stats/<アカウント>.json）。Steam Cloud には置かない。
## この版より前の戦闘は数えていない（記録を始めた日 since を出す）。壊れたファイルは脇へ避けて0から数え直す。

const FORMAT := "rbm_account_stats"
const VERSION := 1
const SUBDIR_NAME := "account_stats"

var account_id := RBMDefeatRecord.LOCAL_ACCOUNT
var data: Dictionary = {}

func _init(account: String = RBMDefeatRecord.LOCAL_ACCOUNT) -> void:
	account_id = RBMDefeatRecord.sanitize_account(account)

static func stats_dir() -> String:
	return RBMLocalStageRepository.stages_dir().get_base_dir() + "/" + SUBDIR_NAME

func path() -> String:
	return "%s/%s.json" % [stats_dir(), account_id]

func empty() -> Dictionary:
	return {"format": FORMAT, "version": VERSION, "account": account_id, "since": int(Time.get_unix_time_from_system()), "challenges": 0, "wins": 0}

## 読む（無ければ今日から始める記録を作って保存する）。
func load_stats() -> Dictionary:
	data = {}
	var p := path()
	if FileAccess.file_exists(p):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(p)) == OK and json.data is Dictionary and str(json.data.get("format", "")) == FORMAT:
			var d: Dictionary = json.data
			data = {"format": FORMAT, "version": VERSION, "account": account_id, "since": maxi(0, int(d.get("since", 0))),
				"challenges": maxi(0, int(d.get("challenges", 0))), "wins": maxi(0, int(d.get("wins", 0)))}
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
