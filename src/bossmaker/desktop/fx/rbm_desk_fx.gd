class_name RBMDeskFx
extends Control
## 押した時の短い演出の土台（2026-12-24 ユーザーが動画で承認した「ほかに演出を付けるとよい所」10か所。試作は claude-mc/home_transition_1224）。
## - 表示と音だけ。画面の切り替え・選んだ物の反映・保存などは、今までどおり押した時に済ませてから、その上に動きを重ねる
##   （演出を出さない環境＝自動テストでも、結果は同じ）。
## - 時刻は始めてからのコマ（1/60秒、小数）。画面の描画の速さが違っても、同じ時間で終わる。
## - 絵は 640×360 のドット（1ドット = RBMDesktop.K px）にそろえる。
## - 動いている間の操作はここで受ける: クリック・決定・戻るは「すぐ終わりまで進める」だけ。後ろの画面のボタンは押されない。
##   始まってすぐ（SKIP_FROM コマまで）の2回目のクリックは、ダブルクリックなので何もしない（受けるだけ）。
##   blocks_input = false の演出は、押したらすぐ終わりまで進め、その操作は後ろの画面にそのまま届く
##   （passes_after_start = true なら、始まってすぐの間だけ受けて、その後は届ける）。
## - 動かした部品は、終わった時・途中で消えた時に必ず元の場所へ戻す（見た目だけの移動 offset_transform を使い、並べ方は変えない）。

signal finished

const K := RBMDesktop.K
const FPS := 60.0
## 画面が一瞬止まっても、動きを飛ばしすぎない（1回に進める上限の秒）
const MAX_STEP := 0.05
const GROUP := "rbm_desk_fx"
const SKIP_FROM := 18.0
const AudioNode := preload("res://src/bossmaker/rbm_audio.gd")
## 音のファイルの始まりが、合わせる瞬間より何コマ前か（風や紙の音は先に鳴り始める。負は後から鳴る）。書き出しの道具 export_game.mjs の値
const LEAD := {
	"desk_pickup": 1, "desk_paper_slide": 2, "desk_spin_start": 1, "desk_spin_stop": 2, "desk_flip10": -2, "desk_card_up": 4, "desk_tabs": -2,
	"desk_peel": 2, "desk_shine": 1, "desk_chip_air": 1, "desk_chip_in": 7, "desk_cart_glow": 1, "desk_stamp": 1, "desk_lock_open": 2, "desk_lock_fall": -5,
	"desk_shelf_up": 4, "desk_slot_in": 1, "desk_window_open": 1, "desk_record_out": 3,
	"desk_env_fly": 1, "desk_env_stop": 2, "desk_wax_fall": -16, "desk_flap": 1, "desk_slide_letter": 2, "desk_turn_page": 2, "desk_look_down": 2, "desk_latch_gold": 2,
	"desk_lid_up": 2, "desk_stamp_seal": -3, "desk_title_card_up": 4, "desk_press_down": 2, "desk_press_hit": 1, "desk_card_move": -2, "desk_plate_set": 2,
	"desk_key_come": 21.6, "desk_key_in1": 6.24, "desk_key_in2": 4.92, "desk_key_try": 5.1, "desk_key_turn": 13.92, "desk_key_pop": 0.24, "desk_key_open": 60,
}

## 出すかどうか: "" = 画面のある環境だけ、"on"・"off" = テストや検証の道具が決める
static var mode := ""

## 全体の長さ（コマ）
var length := 60.0
## 始めてからのコマ
var frame := 0.0
## 鳴らす音 [[合わせる瞬間のコマ, 音の名前, dB], …]。始めた後に足す時は add_cue()
var cues: Array = []
## 動いている間の操作を止めるか
var blocks_input := true
## 始まってすぐ（SKIP_FROM コマまで）の間だけ止める
var passes_after_start := false
## 終わっても片付けない（黒い画面のままゲームを閉じる時。片付けると、閉じる直前に前の画面が1コマ見える）
var stay_after := false
var _time := 0.0
var _playing := false
var _fired: Array[bool] = []
var _moved: Dictionary = {}
var _faded: Dictionary = {}

## 初めて使う時に止まらないよう、画面を開いた時にシェーダーを一度だけ小さく描いておく。
static var _warmed: Dictionary = {}
static func warm_shaders(host: Node, shaders: Array) -> void:
	if not enabled() or not host.is_inside_tree():
		return
	var fresh := shaders.filter(func(s: Shader) -> bool: return not _warmed.has(s))
	if fresh.is_empty():
		return
	var v := SubViewport.new()
	v.size = Vector2i(4, 4)
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	for s in fresh:
		_warmed[s] = true
		var r := ColorRect.new()
		r.size = Vector2(4, 4)
		var m := ShaderMaterial.new()
		m.shader = s
		r.material = m
		v.add_child(r)
	host.add_child(v)
	host.get_tree().create_timer(0.3).timeout.connect(v.queue_free)

static func enabled() -> bool:
	return mode == "on" or (mode != "off" and DisplayServer.get_name() != "headless")

## host（画面いっぱいの部品）の一番上に重ねて始める。
func start(host: Control) -> void:
	host.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fired.resize(cues.size())
	_fired.fill(false)
	_playing = true
	mouse_filter = Control.MOUSE_FILTER_STOP if blocks_input else Control.MOUSE_FILTER_IGNORE
	hush_cursor(self)
	_begin()
	_advance(0.0)

## 画面が替わって選択が移っただけの「ピッ」を、演出の音に重ねない。
static func hush_cursor(node: Node) -> void:
	if node.is_inside_tree():
		node.get_tree().call_group(AudioNode.UI_GROUP, "hush_cursor")

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_meta("desktop_skip", true)
	set_meta("world_skip", true)
	add_to_group(GROUP)

func is_playing() -> bool:
	return _playing

func add_cue(at: float, key: String, gain_db := 0.0) -> void:
	cues.append([at, key, gain_db])
	_fired.append(false)

## すぐ終わりまで進める。
func skip() -> void:
	stop()

## そのコマまで飛ばす（間の音は鳴らさない）。
func jump(to: float) -> void:
	_time = maxf(_time, to / FPS)
	for i in cues.size():
		if to >= float(cues[i][0]) - float(LEAD.get(cues[i][1], 0)):
			_fired[i] = true
	_advance(0.0)

func stop() -> void:
	if not _playing:
		return
	_playing = false
	set_process(false)
	_restore()
	_end()
	finished.emit()
	if not stay_after:
		queue_free()

# --- 演出ごとに書く所 ---------------------------------------------------------
func _begin() -> void:
	pass
## 毎コマの動き（部品を動かす）
func _step(_f: float) -> void:
	pass
## 毎コマの絵
func _paint(_f: float) -> void:
	pass
## 終わった後（部品は元の場所へ戻してある）
func _end() -> void:
	pass

# --- 進める -------------------------------------------------------------------
func _process(delta: float) -> void:
	if not _playing:
		return
	if not is_visible_in_tree():
		stop()
		return
	_advance(minf(delta, MAX_STEP))

func _advance(delta: float) -> void:
	_time += delta
	frame = _time * FPS + 0.001
	for i in cues.size():
		if not _fired[i] and frame >= float(cues[i][0]) - float(LEAD.get(cues[i][1], 0)):
			_fired[i] = true
			sound(cues[i][1], float(cues[i][2]) if cues[i].size() > 2 else 0.0)
	if frame >= length:
		stop()
		return
	if passes_after_start and blocks_input and frame >= SKIP_FROM:
		blocks_input = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step(frame)
	queue_redraw()

func _draw() -> void:
	if _playing:
		_paint(frame)

func sound(key: String, gain_db := 0.0) -> void:
	if get_parent() != null:
		AudioNode.for_owner(get_parent()).play_sound(key, gain_db)

func _input(event: InputEvent) -> void:
	if not _playing:
		return
	if not blocks_input:
		if event.is_pressed() and (event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton):
			skip()
		return
	if event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		if event.pressed and frame >= SKIP_FROM and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			skip()
		return
	for action in ["ui_accept", "ui_cancel", "ui_left", "ui_right", "ui_up", "ui_down", "ui_focus_next", "ui_focus_prev"]:
		if event.is_action(action):
			get_viewport().set_input_as_handled()
			if action in ["ui_accept", "ui_cancel"] and event.is_pressed() and not event.is_echo() and frame >= SKIP_FROM:
				skip()
			return

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE and _playing:
		_playing = false
		_restore()

# --- 部品を動かす ---------------------------------------------------------------
## 部品の見た目だけを動かす（offset はドット）。並べ方・押せる場所は変わらない。
func shift(node: Control, offset: Vector2) -> void:
	if not is_instance_valid(node):
		return
	if not _moved.has(node):
		_moved[node] = true
		node.offset_transform_enabled = true
		node.offset_transform_visual_only = true
	node.offset_transform_position = offset.round() * K

## 部品を縦につぶす（札が裏返る時。k = 1 でそのまま、0 で線。pivot は部品の中のドット）。
func squash(node: Control, k: float, pivot: Vector2) -> void:
	press_flat(node, Vector2(1.0, k), pivot)

## 部品を横・縦につぶす（紙が横に裏返る時は、横だけ）。offset は同時に動かす分（ドット）。
func press_flat(node: Control, k: Vector2, pivot: Vector2, offset := Vector2.ZERO) -> void:
	if not is_instance_valid(node):
		return
	shift(node, offset)
	node.offset_transform_pivot_ratio = Vector2.ZERO
	node.offset_transform_pivot = pivot * K
	node.offset_transform_scale = k

## 部品の濃さ（1 = そのまま、0 = 見えない）。
func fade(node: CanvasItem, alpha: float) -> void:
	tint(node, Color(1, 1, 1, alpha))

## 部品の色と濃さに掛ける（白 = そのまま）。
func tint(node: CanvasItem, by: Color) -> void:
	if not is_instance_valid(node):
		return
	if not _faded.has(node):
		_faded[node] = node.modulate
	node.modulate = (_faded[node] as Color) * by

func _restore() -> void:
	for node in _moved:
		if is_instance_valid(node):
			(node as Control).offset_transform_position = Vector2.ZERO
			(node as Control).offset_transform_scale = Vector2.ONE
			(node as Control).offset_transform_enabled = false
	for node in _faded:
		if is_instance_valid(node):
			(node as CanvasItem).modulate = _faded[node]
	_moved.clear()
	_faded.clear()

# --- 描く（ドット） -------------------------------------------------------------
static func box(c: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	if w > 0.0 and h > 0.0:
		c.draw_rect(Rect2(roundf(x) * K, roundf(y) * K, roundf(w) * K, roundf(h) * K), col)

static func put(c: CanvasItem, t: Texture2D, x: float, y: float, m := Color.WHITE) -> void:
	c.draw_texture_rect(t, Rect2(Vector2(roundf(x), roundf(y)) * K, t.get_size() * K), false, m)

static func part(c: CanvasItem, t: Texture2D, src: Rect2, x: float, y: float, m := Color.WHITE) -> void:
	c.draw_texture_rect_region(t, Rect2(Vector2(roundf(x), roundf(y)) * K, src.size * K), src, m)

static func disc(c: CanvasItem, m: Vector2, r: float, col: Color) -> void:
	for y in range(-int(r), int(r) + 1):
		var x := floorf(sqrt(maxf(0.0, r * r - y * y)))
		box(c, m.x - x, m.y + y, x * 2.0, 1, col)

## 「読み込み中...」の小さな札（通信に時間がかかっている時だけ）。カセットや値札の字と重ならないよう、紙の地を付ける
static func notice(c: CanvasItem, text: String) -> void:
	var w := float(RBMDesktop.text_width(text)) + 24.0
	var x := roundf((640.0 - w) / 2.0)
	box(c, x + 2, 204, w, 22, Color(0, 0, 0, 0.35))
	RBMDesktop.round_rect(c, x - 1, 201, w + 2, 24, RBMDesktop.INK, 1)
	RBMDesktop.round_rect(c, x, 202, w, 22, RBMDesktop.PAPER, 1)
	RBMDesktop.draw_text(c, x, 207, text, 12, RBMDesktop.INK, false, HORIZONTAL_ALIGNMENT_CENTER, w)

## 四角（ドット）の中を、2本の斜めの光が左から右へ走る（k = 0〜1）
static func shine(c: CanvasItem, area: Rect2, k: float, strength := 1.0) -> void:
	var x := lerpf(-30.0, area.size.x + area.size.y * 0.5, k)
	for y in int(area.size.y):
		var x0 := x - y * 0.45
		for w: Array in [[0.0, 10.0, 0.38], [14.0, 4.0, 0.24]]:
			var a := maxf(0.0, x0 + w[0])
			var b := minf(area.size.x, x0 + w[0] + w[1])
			if b > a:
				box(c, area.position.x + a, area.position.y + y, b - a, 1, Color(1, 1, 1, w[2] * strength))

## 太さのある線
static func line(c: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var n := int((b - a).length()) + 1
	for i in n + 1:
		var q := a.lerp(b, i / float(n))
		box(c, q.x - w / 2.0, q.y - w / 2.0, w, w, col)

# --- 動きの曲線（試作と同じ式） ---------------------------------------------------
static func p(f: float, a: float, b: float) -> float:
	# a がまだ決まっていない（INF）時も 0（INF - INF は数にならない）
	return 0.0 if f <= a else clampf((f - a) / maxf(0.0001, b - a), 0.0, 1.0)
static func io(k: float) -> float:
	return k * k * k * (k * (6.0 * k - 15.0) + 10.0)
static func sm(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)
static func ou(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)
static func ou4(k: float) -> float:
	return 1.0 - pow(1.0 - k, 4.5)
static func ii(k: float) -> float:
	return k * k * k
static func iq(k: float) -> float:
	return k * k
static func back(k: float, s := 1.4) -> float:
	var q := k - 1.0
	return q * q * ((s + 1.0) * q + s) + 1.0
## 落ちてきて小さく2回跳ねる（1 = 上、0 = 着いた）
static func bounce(k: float) -> float:
	if k < 0.55:
		return 1.0 - (k / 0.55) * (k / 0.55)
	if k < 0.82:
		var a := (k - 0.685) / 0.135
		return 0.12 * (1.0 - a * a)
	var b := (k - 0.91) / 0.09
	return maxf(0.0, 0.03 * (1.0 - b * b))
static func lr(a: Rect2, b: Rect2, k: float) -> Rect2:
	return Rect2(a.position.lerp(b.position, k), a.size.lerp(b.size, k))
static func rnd(i: int, salt := 0) -> float:
	var x := sin(float(i) * 127.1 + float(salt) * 311.7) * 43758.5453
	return x - floorf(x)
