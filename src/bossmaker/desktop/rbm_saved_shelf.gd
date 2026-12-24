class_name RBMSavedShelf
extends Control
## 保存した後の、左の紙の中の木の棚（承認された動画 02「保存した時」）: 保存してあるカセットが並び、今保存した1本が次の場所に入る。
## 3本ずつ3段。古い物から順に、一番新しい（今保存した）物が最後。多い時は新しい方から8本と、今保存した1本。
## 表示だけ。並べる物は RBMLocalStageRepository.list() の結果を渡す。動きは RBMShelveFx が rise・lift で付ける。

const K := RBMDesktop.K
const SIZE := Vector2(290, 265)
const COLUMNS := 3
const SLOTS := 9
const FIRST := Vector2(8, 6)
const PITCH := Vector2(96, 86)
## 棚板の高さ（1段の中のドット）
const BOARD_Y := 84.0
const BOARD := Color("a4703f")
const BOARD_LIGHT := Color("d9a066")
const BOARD_DARK := Color("3a1f10")
## 作業台のマット（保存する前に見えている物。棚が上がってくる時、上へ巻き上がる）
const MAT := Color("5f8f7c")
const MAT_LINE := Color("6f9d8a")

## 棚がどこまで上がったか: 1 = 棚だけ、0 = マットだけ
var rise := 1.0:
	set(v):
		rise = v
		_place()
## カセットごとの上へのずれ（ドット、並んでいる順）。RBMShelveFx が動かす
var lifts: Array[float] = []
var cassettes: Array[RBMCassette] = []
var _pool: Array[RBMCassette] = []
var _pool_ids: Array[String] = []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	size = SIZE * K

## 棚に並ぶカセットを先に作っておく（保存を押した時に、絵を読むので止まらないように）。
func prepare(entries: Array) -> void:
	for c in _pool:
		c.queue_free()
	_pool.clear()
	_pool_ids.clear()
	var sorted := entries.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("updated_unix_time", 0)) < int(b.get("updated_unix_time", 0)))
	for e: Dictionary in sorted.slice(maxi(0, sorted.size() - SLOTS)):
		var hard := str(e.get("creator_mode", "")) == RBMCreatorDraft.CREATOR_MODE_ADVANCED
		_pool.append(_add(RBMVisualAssets.boss_asset(str(e.get("appearance_id", ""))), "HARDCORE" if hard else "SIMPLE"))
		_pool_ids.append(str(e.get("stage_id", "")))

func _add(boss_id: String, mode: String) -> RBMCassette:
	var c := RBMCassette.new().setup(boss_id, "", mode, 36)
	c.visible = false
	add_child(c)
	return c

## 並べる: 今保存したボス（stage_id）を最後に、そのほかを古い順に。
func arrange(stage_id: String, boss_id: String, mode: String) -> void:
	var others: Array[RBMCassette] = []
	for i in _pool.size():
		_pool[i].visible = false
		if _pool_ids[i] != stage_id:
			others.append(_pool[i])
	cassettes.assign(others.slice(maxi(0, others.size() - (SLOTS - 1))))
	var mine := _add(boss_id, mode)
	cassettes.append(mine)
	_pool.append(mine)
	_pool_ids.append(stage_id)
	for c in cassettes:
		c.visible = true
	lifts.resize(cassettes.size())
	lifts.fill(0.0)
	_place()

func mine() -> RBMCassette:
	return cassettes.back() if not cassettes.is_empty() else null

## i 番目の場所（この部品の左上からのドット）
static func spot(i: int) -> Vector2:
	return FIRST + Vector2(i % COLUMNS, i / COLUMNS) * PITCH

func _place() -> void:
	var y := (1.0 - rise) * SIZE.y
	for i in cassettes.size():
		cassettes[i].position = (spot(i) + Vector2(0, y - lifts[i])).round() * K
	queue_redraw()

func _draw() -> void:
	var w := SIZE.x
	var y := roundf((1.0 - rise) * SIZE.y)
	if rise < 1.0:
		_draw_mat(y - SIZE.y)
	var wood := RBMOnlineBossListView.shelf_wood()
	for i in 4:
		draw_texture_rect_region(wood, Rect2(0, (y + i * PITCH.y) * K, w * K, PITCH.y * K), Rect2(20, 14, w, PITCH.y))
	for i in 3:
		var b := y + BOARD_Y + i * PITCH.y
		RBMDesktop.rect(self, 0, b, w, 8, BOARD)
		RBMDesktop.rect(self, 0, b, w, 1, BOARD_LIGHT)
		RBMDesktop.rect(self, 0, b + 8, w, 1, BOARD_DARK)
		for q in 7:
			RBMDesktop.rect(self, 0, b + 9 + q, w, 1, Color(0, 0, 0, 0.34 * (1.0 - q / 7.0)))
	RBMDesktop.rect(self, 0, y, w, 3, Color(0, 0, 0, 0.35))
	RBMDesktop.rect(self, 0, y, 3, SIZE.y, Color(0, 0, 0, 0.25))
	if rise < 1.0:
		RBMDesktop.rect(self, 0, y - 1, w, 1, Color(0, 0, 0, 0.4))

## 左の紙の台（RBMCreatorSaveView.CartStage）と同じマット
func _draw_mat(top: float) -> void:
	RBMDesktop.rect(self, 0, top, SIZE.x, SIZE.y, MAT)
	var x := 14.0
	while x < SIZE.x:
		RBMDesktop.rect(self, x, top, 1, SIZE.y, MAT_LINE)
		x += 14.0
	var y := 14.0
	while y < SIZE.y:
		RBMDesktop.rect(self, 0, top + y, SIZE.x, 1, MAT_LINE)
		y += 14.0
	RBMDesktop.ellipse(self, 145, top + 237, 112, 7, Color(0, 0, 0, 0.25))
