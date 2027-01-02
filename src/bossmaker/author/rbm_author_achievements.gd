class_name RBMAuthorAchievements
extends RefCounted
## HAMALからの挑戦状の Steam の実績（2026-12-24）。Steamworks に下の名前の実績を作ると、挑戦状を倒した時に解除される。
##   裏の挑戦状: AUTHOR_SLIME・AUTHOR_WOLF … AUTHOR_DRAGON（1通に1つ、15個）と AUTHOR_ALL（裏の15通全部）、裏ボスを入れたら AUTHOR_HAMAL。
##   表の挑戦状（2027-01-02）: AUTHOR_FRONT_SLIME … AUTHOR_FRONT_DRAGON と AUTHOR_ALL_SILVER（表の15通全部）
##   箱を足したら、その箱を全部倒した時の実績は AUTHOR_ALL_<箱の id>
## Steam につながっていない・実績をまだ作っていない間は何も起きない（ゲームの称号は Steam と関係なく手元の記録でもらえる）。
## 前に倒した分は、次に挑戦状の画面を開いた時にまとめて解除する（実績を後から作っても間に合う）。

const PREFIX := "AUTHOR_"
const ALL := "AUTHOR_ALL"
## AUTHOR_ALL の箱（最初に作った裏の15通。金羊毛の英雄）
const ALL_BOX := "fleece"

## テスト用の偽の Steam。
static var steam_for_testing: Object = null

static func api_name(id: String) -> String:
	return PREFIX + id.to_upper()

static func _steam() -> Object:
	if steam_for_testing != null:
		return steam_for_testing
	if DisplayServer.get_name() == "headless" or not Engine.has_singleton("Steam"):
		return null
	return Engine.get_singleton("Steam")

## Steam ではもう解除されているのに、手元の記録に無い挑戦状（別のパソコンで倒した分・入れ直した後）。記録を戻すのに使う。
static func achieved_elsewhere(cleared: Array[String], online: bool) -> Array[String]:
	var out: Array[String] = []
	var steam := _steam() if online else null
	if steam == null:
		return out
	for id in RBMAuthorChallenges.ids():
		if not cleared.has(id):
			var now: Variant = steam.call("getAchievement", api_name(id))
			if now is Dictionary and bool(now.get("ret", false)) and bool(now.get("achieved", false)):
				out.append(id)
	return out

## 倒した挑戦状の実績を解除する（もう解除してある物は飛ばす）。新しく解除した名前を返す。
## online: 今 Steam にログインしているか（ログインしていない時に Steam の関数を呼ばない）。
static func sync(cleared: Array[String], online: bool) -> PackedStringArray:
	var out := PackedStringArray()
	var steam := _steam() if online else null
	if steam == null or cleared.is_empty():
		return out
	var names := PackedStringArray()
	for id in cleared:
		names.append(api_name(id))
	for b in RBMAuthorChallenges.boxes():
		if RBMAuthorChallenges.box_cleared(b.id, cleared):
			names.append(ALL if b.id == ALL_BOX else "%s_%s" % [ALL, str(b.id).to_upper()])
	for n in names:
		# getAchievement は {ret, achieved}。ret が false = Steamworks にまだ無い実績
		var now: Variant = steam.call("getAchievement", n)
		if not now is Dictionary or not bool(now.get("ret", false)) or bool(now.get("achieved", false)):
			continue
		if bool(steam.call("setAchievement", n)):
			out.append(n)
	if not out.is_empty():
		steam.call("storeStats")
	return out
