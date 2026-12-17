extends RefCounted
## 挑戦の戦闘への入り（rbm_tv_entry.gd）の、題の画面の絵（2026-12-17 ユーザーが候補18枚から選んだ11枚。表示専用）。
## - 絵は assets_bossmaker/ui/entry_tv/ の <名前>_<night|day>.png（題入りの 320×180 を16コマ＝横4×縦4。2秒で1周）と
##   <名前>_<night|day>_plate.png（看板だけ。上から 普段・字の点滅・白く光る の3段）。
## - 11枚を切った札のように1枚ずつ出す（全部出るまで同じ絵は出ず、配り直した時も直前の絵は続かない）。戦闘の乱数は使わない。
## - 1枚が 1280×720 あるので、使う1枚だけを裏で読み、終わったら手放す。

const FOLDER := "res://assets_bossmaker/ui/entry_tv/"
const COLUMNS := 4
const FRAMES := 16
const FPS := 8.0
const SIZE := Vector2(320, 180)
## 看板の大きさと、絵ごとの左上（題の画面のドット）。看板の絵の1段は、板の上 PLATE_MARGIN ドットから始まる。
const BOARD_SIZE := Vector2(132, 22)
const PLATE_MARGIN := 6.0
const LIST := {
	"door": {"board": Vector2(94, 154), "kind": "stone"},      # 巨大な扉
	"bridge": {"board": Vector2(94, 152), "kind": "wood"},     # 魔王の城へ続く橋
	"arena": {"board": Vector2(94, 156), "kind": "iron"},      # 闘技場の門
	"throne": {"board": Vector2(94, 150), "kind": "ribbon"},   # 玉座の間
	"giant": {"board": Vector2(94, 153), "kind": "stone"},     # 霧の巨人
	"dragon": {"board": Vector2(94, 153), "kind": "wood"},     # 満月と竜
	"reaper": {"board": Vector2(94, 154), "kind": "stone"},    # 墓地の死神
	"versus": {"board": Vector2(94, 153), "kind": "iron"},     # 対決
	"sea": {"board": Vector2(94, 154), "kind": "wood"},        # 嵐の海の怪物
	"forest": {"board": Vector2(94, 154), "kind": "wood"},     # 目の光る森
	"crest": {"board": Vector2(94, 148), "kind": "ribbon"},    # 盾と剣の紋章
}
## 看板が開いた所の枠の色（外・明・中・暗）。看板の材質に合わせる。
const EDGE := {
	"stone": {"night": [Color("14131b"), Color("6b6984"), Color("4c4a66"), Color("353447")], "day": [Color("25242a"), Color("a9a5b2"), Color("8c8798"), Color("625f6a")]},
	"wood": {"night": [Color("1a0f14"), Color("94684a"), Color("6e4732"), Color("4a2c24")], "day": [Color("4a2c1c"), Color("dba66a"), Color("b9824c"), Color("8a5a34")]},
	"iron": {"night": [Color("0c0a10"), Color("7a7490"), Color("3a3648"), Color("211d2c")], "day": [Color("0c0a10"), Color("a8a0b8"), Color("565064"), Color("332e40")]},
	"ribbon": {"night": [Color("380e16"), Color("f2cc6a"), Color("8c2436"), Color("5b1723")], "day": [Color("4e171b"), Color("f2cc6a"), Color("c43a44"), Color("7f262c")]},
}

static var _deck: Array = []
static var _last := ""
## 検証・撮影で、絵と朝夜（"night"/"day"）を決める時だけ入れる（空=ふだんどおり）。
static var forced := ""
static var forced_time := ""

## 次に出す絵の名前。
static func draw_next() -> String:
	if LIST.has(forced):
		return forced
	if _deck.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		_deck = LIST.keys()
		for i in range(_deck.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var held: Variant = _deck[i]
			_deck[i] = _deck[j]
			_deck[j] = held
		if _deck.back() == _last:
			_deck.push_front(_deck.pop_back())
	_last = str(_deck.pop_back())
	return _last

static func paths(id: String, night: bool) -> Array[String]:
	var base := FOLDER + id + ("_night" if night else "_day")
	return [base + ".png", base + "_plate.png"]

static func board(id: String) -> Rect2:
	return Rect2(LIST[id].board, BOARD_SIZE)

static func edge(id: String, night: bool) -> Array:
	return EDGE[LIST[id].kind]["night" if night else "day"]

## 題の画面が出てからの秒 → コマの場所。
static func frame_rect(seconds: float) -> Rect2:
	var i := int(maxf(seconds, 0.0) * FPS) % FRAMES
	return Rect2(Vector2(i % COLUMNS, i / COLUMNS) * SIZE, SIZE)
