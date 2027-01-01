class_name RBMShelfSpinFx
extends RBMDeskFx
## 挑戦の棚の「おまかせで1本」（承認された動画 06）: 棚の2段が左右に回り、だんだん遅くなって止まる。真ん中の1本がはねて、手に取る動きへ続く。
## 選ばれた1本はサーバーの返事で決まる。返事が遅い時は、同じ速さで回り続けて、届いてから止まり始める。

const START := 4.0
const RUN := 26                     # 返事がすぐ届いた時に進むカセットの数
const RUN_TIME := 62.0
const SPEED_UP := 0.12              # 全体のうち、速くなる所・同じ速さの所の終わり
const STEADY := 0.42
const STEP := 126.0
const PICK_WAIT := 10.0             # 止まってから手に取るまで
const NOTICE_FROM := 30.0
const TICK_GAP := 2.0
const CHOSEN := 2                   # 選ばれた1本が止まる所（上の段の真ん中）
## 流れている間は棚を暗くする（2027-01-01 承認）。明るい枠と暗い絵が同じ所を何度も通り、画面の広い範囲が1秒に4回以上
## 明滅していたため（docs/quality/ACCESSIBILITY.md §5）。速さ = 1コマに進むドット
const DARK := 0.55
const DARK_FROM := 2.0              # この速さから暗くなり始め
const DARK_FULL := 22.0             # この速さで一番暗い
const BLUR := 6                     # 速い時、1コマの中で重ねる数（横の流れ）

var _view: RBMOnlineBossListView
var _detail: Control
var _quiet: Array = []
var _shelf: SubViewport             # 流す札の絵（10枚ずつ2段組み: 上 = 回す前の棚、下 = 引き直しの時に流す札）
var _start_cells: Array = []        # 回す前の棚（場所 → 絵の番号。無い所は -1）
var _end_cells: Array = []          # 止まった時の棚
var _end_ids: Array = []
var _pool: Array = []               # 流れる途中の札
var _pass_step := 1
var _run := RUN                     # 止まる所（カセットの数）。返事が届くまでは仮の値
var _brake := -1.0                  # 遅くなり始めるコマ（-1 = 返事を待っている）
var _stop := 1.0e9
var _chosen: RBMOnlineBossCard
var _picked := false
var _last_tick := -9.0
var _last_board := 0
var _marks: Control

## old_rows = 今の棚の札。neighbours = 引き直す時に流す札 [[場所, ボス, 一覧の種類, 順位], …]（空なら今の棚の札をそのまま流す）
static func play(view: RBMOnlineBossListView, old_rows: Control, detail: Control, quiet: Array, neighbours: Array) -> RBMShelfSpinFx:
	var fx := RBMShelfSpinFx.new()
	fx._view = view
	fx._detail = detail
	fx._quiet = quiet
	fx._take(old_rows, neighbours)
	fx.length = 1.0e9
	fx.cues = [[START, "desk_spin_start"]]
	fx.start(view)
	view.move_child(fx, detail.get_index())   # 「はこのうら」の下
	return fx

## 棚を1枚の絵にする（同じ札を何度も流すので）
func _take(old_rows: Control, neighbours: Array) -> void:
	_start_cells.resize(10)
	_start_cells.fill(-1)
	_end_ids.resize(10)
	_end_ids.fill("")
	for card in old_rows.get_children():
		if card is RBMOnlineBossCard and (card as Control).visible:
			var slot: int = card.shelf_slot()
			_start_cells[slot] = slot
			_end_ids[slot] = card.boss_id
			card.hide_selection = true
	_shelf = SubViewport.new()
	_shelf.size = Vector2i(630, 268 if neighbours.is_empty() else 536) * int(K)
	_shelf.transparent_bg = true
	_shelf.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_shelf.render_target_update_mode = SubViewport.UPDATE_ONCE
	_shelf.gui_disable_input = true
	old_rows.get_parent().remove_child(old_rows)
	old_rows.set_anchors_preset(Control.PRESET_TOP_LEFT)
	old_rows.position = -Vector2(5, 80) * K
	_shelf.add_child(old_rows)
	if neighbours.is_empty():
		_end_cells = _start_cells.duplicate()
	else:
		_end_cells.resize(10)
		_end_cells.fill(-1)
		_end_ids.fill("")
		for n in neighbours:
			var card := RBMOnlineBossCard.new()
			card.setup(n[1], n[2], n[3])
			card.position = Vector2(STEP * (n[0] % 5), 268 + 134 * (n[0] / 5)) * K
			_shelf.add_child(card)
			_end_cells[n[0]] = 10 + int(n[0])
			_end_ids[n[0]] = card.boss_id
	_pool = _end_cells.filter(func(c: int) -> bool: return c >= 0)
	for s in [3, 7, 1]:
		_pass_step = s
		if _gcd(s, maxi(1, _pool.size())) == 1:
			break
	add_child(_shelf)

static func _gcd(a: int, b: int) -> int:
	return a if b == 0 else _gcd(b, a % b)

## 選ばれた1本が棚（上の段の真ん中）に置かれた。何も無ければ（取れなかった時）ここで終わり
func arrive(cards: Array) -> void:
	if not is_playing() or _brake >= 0.0:
		return
	if cards.is_empty():
		stop()
		return
	_chosen = cards[0]
	_chosen.hide_selection = true
	# 同じボスが、となりにもう1本並ばないようにする
	for slot in 10:
		if slot != CHOSEN and _end_ids[slot] == _chosen.boss_id:
			_end_cells[slot] = _end_cells[CHOSEN]
	# 決まった時（同じ速さの所の終わり）か、届いた時の、どちらか遅い方から止まり始める。止まる所が棚の升目に合うまで待つ
	var steady := START + RUN_TIME * STEADY
	var speed := _unit() / RUN_TIME
	var extra := maxi(0, ceili((frame + 1.0 - steady) * speed / STEP))
	_run = RUN + extra
	_brake = steady + extra * STEP / speed
	_stop = _brake + RUN_TIME * (1.0 - STEADY)
	add_cue(_stop, "desk_spin_stop")
	fade(_detail, 0.0)

static func _unit() -> float:
	return RUN * STEP / (STEADY - SPEED_UP * 0.5 + (1.0 - STEADY) / 3.0)

## 進んだ長さ（ドット）。動画と同じ: 速くなる → 同じ速さ → 遅くなる
func _off(f: float) -> float:
	var unit := _unit()
	var k := maxf(0.0, f - START) / RUN_TIME
	if k < SPEED_UP:
		return k * k / (2.0 * SPEED_UP) * unit
	if _brake < 0.0 or f < _brake:
		return (k - SPEED_UP * 0.5) * unit
	var q := minf(1.0, (f - _brake) / (RUN_TIME * (1.0 - STEADY)))
	var before := ((_brake - START) / RUN_TIME - SPEED_UP * 0.5) * unit
	return before + (1.0 - STEADY) * (q - q * q + q * q * q / 3.0) * unit

func _step(f: float) -> void:
	for node in _quiet:
		fade(node, 0.0)
	# 棚板1枚ごとの小さなカチカチ
	var board := int(_off(f) / STEP)
	if board != _last_board and f < _stop:
		_last_board = board
		if f - _last_tick >= TICK_GAP:
			_last_tick = f
			sound("desk_tick%d" % (board % 6))
	if _chosen == null or not is_instance_valid(_chosen):
		return
	# 選ばれた1本は本物の札。段と一緒に流れてきて、真ん中で止まる
	if f < _stop:
		shift(_chosen, Vector2(_run * STEP - _off(f), 0.0))
	else:
		shift(_chosen, Vector2(0.0, -sin(p(f, _stop, _stop + PICK_WAIT) * PI) * 9.0))
		_chosen.hide_selection = f < _stop + 1.0
		if not _picked:
			_picked = true
			length = _stop + PICK_WAIT + RBMPickUpFx.TAIL + 1.0
			fade(_detail, 1.0)
			_marks = _Marks.new()
			_marks.start = _stop
			add_child(_marks)
			var pick := _view.call("_play_pick_up", _chosen.boss_id, PICK_WAIT, 1.0, 8.0) as RBMDeskFx
			if pick != null:
				pick.finished.connect(stop)
	if is_instance_valid(_marks):
		_marks.frame = f

func _paint(f: float) -> void:
	if f < _stop:
		var speed := _off(f + 0.5) - _off(f - 0.5)
		var dark := darkness(f, speed)
		var tone := Color.WHITE.darkened(dark)
		if dark > 0.0:
			var top := (RBMOnlineBossListView.SHELF_Y - 8) * K
			draw_rect(Rect2(0, top, 640 * K, 360 * K - top), Color(0, 0, 0, dark))
		if speed > 34.0:
			for i in BLUR:
				for r in 2: _row(f + (i + 0.5) / BLUR - 0.5, r, Color(tone, 1.0 / (i + 1)))
		else:
			for r in 2: _row(f, r, tone)
		if _brake < 0.0 and f >= NOTICE_FROM:
			notice(self, tr("読み込み中..."))
		return
	# 止まった後: 選ばれなかったカセットは、棚が暗くなってから消える
	var left := 1.0 - p(f, _stop + PICK_WAIT + 19.0, _stop + PICK_WAIT + 26.0)
	for slot in 10:
		if slot != CHOSEN:
			_card(_end_cells[slot], 5 + STEP * (slot % 5), slot / 5, Color(1, 1, 1, left))

## 棚の暗さ（0 = そのまま）。回り始めは少しずつ暗くし、遅くなるにつれて明るさを戻す（止まった時は 0）。
static func darkness(f: float, speed: float) -> float:
	return DARK * smoothstep(DARK_FROM, DARK_FULL, speed) * smoothstep(START, START + 9.0, f)

## j = 並びの番号（回す前に見えている5本が 0〜4）
func _cell(r: int, j: int) -> int:
	if j >= 0 and j < 5:
		return _start_cells[r * 5 + j]
	var e := j - _run if r == 0 else j + _run
	if _brake >= 0.0 and e >= 0 and e < 5:
		return -1 if r == 0 and e == CHOSEN else _end_cells[r * 5 + e]
	return -1 if _pool.is_empty() else _pool[posmod(j * _pass_step + r * 2, _pool.size())]

func _row(f: float, r: int, m: Color) -> void:
	var o := _off(f) * (1.0 if r == 0 else -1.0)
	for j in range(ceili((o - 135.0) / STEP), floori((o + 640.0) / STEP) + 1):
		_card(_cell(r, j), 5.0 + j * STEP - o, r, m)

func _card(cell: int, x: float, r: int, m: Color) -> void:
	if cell >= 0 and m.a > 0.0:
		draw_texture_rect_region(_shelf.get_texture(), Rect2(roundf(x) * K, (80 + 134 * r) * K, STEP * K, 134 * K), Rect2(cell % 5 * STEP * K, cell / 5 * 134 * K, STEP * K, 134 * K), m)

func _end() -> void:
	if is_instance_valid(_chosen):
		_chosen.hide_selection = false

## 選ばれた時の、まわりへ広がる黄色の点
class _Marks:
	extends Control
	var start := 0.0
	var frame := 0.0:
		set(v):
			frame = v
			queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var t := frame - start
		if t <= 0.0 or t >= PICK_WAIT:
			return
		for i in 12:
			var g := TAU * i / 12.0
			var r := 56.0 + t * 3.0
			RBMDeskFx.box(self, 319 + cos(g) * r * 1.15, 134 + sin(g) * r, 3, 3, Color("ffe38a"))
