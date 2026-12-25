class_name RBMLogoIntro
extends Control

## 起動時の HAMAL のロゴ（2026-11-30。ユーザーが承認した動画「ロゴの出だし_ドット絵_HAMAL入り」と同じ絵・音）。
##
## - 画面全体を 320x180 のドットで描き、最近傍で拡大して出す。絵は時刻 t だけで決まる
##   （tools/hamal_logo/render.cjs の frame(t) をそのまま移したもの。データは render.cjs --export が書く JSON）。
## - 時刻は音の再生位置から取る（処理落ちしても音と絵がずれない）。音は効果音（SE）のバスへ出す。
## - どのキー・クリック・パッドのボタンでも飛ばせる（始まって 0.2 秒は受け付けない）。
## - 最後は 5 段で暗転し、finished を出してから黒が 0.3 秒で下の画面へ溶ける。その後で自分を消す。
## - 流すのは書き出したゲーム（製品版・体験版）だけ。エディター・GUT・検証の道具では流さない（should_play）。
signal finished

const DATA_PATH := "res://assets_bossmaker/logo_intro/hamal_logo_intro.json"
const SOUND_PATH := "res://assets_bossmaker/logo_intro/hamal_logo_intro.wav"
## 窓が出て全画面へ切り替わるのを待ってから始める
const START_DELAY := 0.15
const SKIP_IGNORE_SECONDS := 0.2
## 飛ばした時に今の絵を黒へ落とす時間・黒から下の画面へ溶ける時間
const SKIP_FADE_SECONDS := 0.2
const REVEAL_SECONDS := 0.3

## テスト用: -1 = 通常（書き出したゲームだけ）、0 = 流さない、1 = 流す
static var play_override: int = -1

## 起動時に流すか。書き出したゲームだけ（検証版の書き出し mc_export_verify は除く）。
## コマンドラインの「-- --logo-intro」で、エディターから動かした時にも流せる（「-- --no-logo-intro」で止める）。
static func should_play() -> bool:
	if play_override >= 0:
		return play_override == 1
	var args := OS.get_cmdline_user_args()
	if args.has("--no-logo-intro"):
		return false
	if args.has("--logo-intro"):
		return true
	return OS.has_feature("template") and not OS.has_feature("mc_export_verify")

var duration: float = 0.0
var _w := 0
var _h := 0
var _t: Dictionary = {}
var _c: Dictionary = {}
var _cells := PackedInt32Array()  # x, y, kind（1 太い線・2 星座の線・3 星）, id（0 星座の線・1〜2 しずく・3〜4 角・10〜13 星）
var _cell_u := PackedFloat64Array()
var _halo1 := PackedInt32Array()
var _halo2 := PackedInt32Array()
var _dots: Array = []
## 一番大きい星（ハマル）が、_dots の何番目か
var _main_dot := 0
var _stars: Array = []
var _burst: Array = []
var _text_cells := PackedInt32Array()  # x, y, 何文字目, 上から何段目
var _text_h := 1
var _shine_lo := 0.0
var _shine_hi := 0.0
var _fade_times := PackedFloat64Array()
var reference_md5: Dictionary = {}

var _bg_buf := PackedByteArray()
var _buf := PackedByteArray()
var _image: Image
var _texture: ImageTexture
var _stage: Control
var _view: TextureRect
var _player: AudioStreamPlayer

var _wait := 0.0
var _started := false
## ロゴの前に済ませる準備（RBMShaderPrep。最初の起動だけ）。終わって消えるまで、ロゴは始めない。
var _prep: Control
var _last_t := 0.0
var _since_start := 0.0
var _finishing := false
var _finished := false

func _init() -> void:
	_load_data()

func _ready() -> void:
	name = "LogoIntro" if name.is_empty() else name
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 200
	_stage = Control.new()
	_stage.name = "Stage"
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	var back := ColorRect.new()
	back.name = "Back"
	back.color = _color_of("bg")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(back)
	_texture = ImageTexture.create_from_image(_image)
	_view = TextureRect.new()
	_view.name = "Pixels"
	_view.texture = _texture
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_view)
	_player = AudioStreamPlayer.new()
	_player.name = "Sound"
	_player.stream = load(SOUND_PATH) as AudioStream
	_player.bus = RBMGameSettings.SE_BUS if AudioServer.get_bus_index(RBMGameSettings.SE_BUS) >= 0 else &"Master"
	add_child(_player)

## ロゴを始める前に、p が終わる（自分で消える）のを待つ。
func wait_for(p: Control) -> void:
	_prep = p
	add_child(p)

func _process(delta: float) -> void:
	if _finishing or is_instance_valid(_prep):
		return
	# 起動直後の1コマは画面を作る時間を含んで長いので、待ち時間・飛ばせるまでの時間は1コマ 1/30 秒までで数える
	var dt := minf(delta, 1.0 / 30.0)
	if not _started:
		_wait += dt
		if _wait < START_DELAY:
			return
		_started = true
		if _player.stream != null:
			_player.play()
	_since_start += dt
	var t := _last_t + dt
	# 音が実際に鳴り始めたら、音の再生位置を時計にする。録画モード（--write-movie）は実時間より遅く、
	# 音の混ぜた時刻が当てにならないので、コマの時計のまま（録画の絵がガタつかないように）
	if _player.playing and _player.get_playback_position() > 0.0 and Engine.get_write_movie_path().is_empty():
		t = _player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	t = maxf(t, _last_t)
	_last_t = t
	show_time(t)
	if t >= duration:
		_finish(false)

## 時刻 t の絵を出す（暗転は _stage の色で掛ける）
func show_time(t: float) -> void:
	_texture.update(render_frame(t))
	var m := fade_factor(t)
	_stage.modulate = Color(m, m, m, 1.0)

## 消えるまで（飛ばした後の暗転・溶ける間も）入力を受け止め、下のタイトル（START）へ漏らさない
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var pressed := false
	if event is InputEventMouseButton:
		pressed = event.pressed
	elif event is InputEventScreenTouch:
		pressed = event.pressed
	elif event is InputEventKey:
		pressed = event.pressed and not event.echo
	elif event is InputEventJoypadButton:
		pressed = event.pressed
	elif not (event is InputEventJoypadMotion):
		return
	get_viewport().set_input_as_handled()
	if pressed and not _finishing and _started and _since_start >= SKIP_IGNORE_SECONDS:
		skip()

## 飛ばす: 音を短く消し、今の絵を黒へ落としてから終わる
func skip() -> void:
	if _finishing:
		return
	if is_instance_valid(_player) and _player.playing:
		var quiet := create_tween()
		quiet.tween_property(_player, "volume_db", -40.0, SKIP_FADE_SECONDS)
		quiet.tween_callback(_player.stop)
	_finish(true)

func _finish(skipped: bool) -> void:
	if _finishing:
		return
	_finishing = true
	var tween := create_tween()
	if skipped and fade_factor(_last_t) > 0.0:
		tween.tween_property(_stage, "modulate", Color(0, 0, 0, 1), SKIP_FADE_SECONDS)
	else:
		_stage.modulate = Color(0, 0, 0, 1)
	tween.tween_callback(_reveal)
	tween.tween_property(self, "modulate:a", 0.0, REVEAL_SECONDS)
	tween.tween_callback(queue_free)

## 黒から下の画面へ溶け始める時に finished を出す（下のタイトルはここから動き出す）
func _reveal() -> void:
	if _finished:
		return
	_finished = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	finished.emit()

## 暗転の段（1 = 暗転前、0.2 ずつ 5 段で 0 へ）
func fade_factor(t: float) -> float:
	var lv := 0
	for f in _fade_times:
		if t >= f:
			lv += 1
	return maxf(0.0, 1.0 - lv * 0.2)

# ---- 絵（tools/hamal_logo/render.cjs の frame(t) と同じ。暗転は掛けない）

func render_frame(t: float) -> Image:
	_buf = _bg_buf.duplicate()
	var t30 := floorf(t * 30.0) / 30.0
	var col_dim: int = _c["dim"]
	var col_mid: int = _c["mid"]
	var col_bright: int = _c["bright"]
	var white: int = _c["white"]
	var warm: int = _c["warm"]
	var cream: int = _c["cream"]
	var hi: int = _c["hi"]
	var arm: int = _c["arm"]
	var arm_dim: int = _c["armDim"]
	# 背景の星（3 段で灯る・ゆっくり瞬く）
	var bg_steps: Array = _t["bg"]
	for s in _stars:
		if t < float(bg_steps[s[5]]):
			continue
		var tw := sin(t30 * s[4] + s[3])
		var lv: int = s[2]
		if lv == 2 and tw < -0.6:
			lv = 1
		if lv == 1 and tw > 0.85:
			lv = 2
		if lv == 0 and tw < -0.8:
			continue
		_put(s[0], s[1], [col_dim, col_mid, col_bright][lv])
		if lv == 2 and tw > 0.5:
			_put(s[0] + 1, s[1], col_dim)
			_put(s[0] - 1, s[1], col_dim)
			_put(s[0], s[1] + 1, col_dim)
			_put(s[0], s[1] - 1, col_dim)
	# 描き終わりの光の輪（段階で薄れる・外側は市松の網）
	var done: float = _t["done"]
	var ad := t - done
	if ad >= 0.0 and ad < 0.62:
		var c1: int
		var c2 := -1
		if ad < 0.15:
			c1 = _c["glow1"]
			c2 = _c["glow2"]
		elif ad < 0.35:
			c1 = _c["glow3"]
			c2 = _c["glow4"]
		else:
			c1 = _c["glow5"]
		for i in range(0, _halo1.size(), 2):
			if ad < 0.35 or (_halo1[i] + _halo1[i + 1]) % 2 == 0:
				_put(_halo1[i], _halo1[i + 1], c1)
		if c2 >= 0:
			for i in range(0, _halo2.size(), 2):
				if (_halo2[i] + _halo2[i + 1]) % 2 == 0:
					_put(_halo2[i], _halo2[i + 1], c2)
	# 線（星座の線は一定の速さ、しずくと角はなめらかに。描いた先は白→あたたかい色→クリーム色）
	var line0: float = _t["line0"]
	var line1: float = _t["line1"]
	var line_p := [_lin(line0, line1, t), _lin(line0, line1, t - 0.04), _lin(line0, line1, t - 0.1)]
	var drop_p := [_prog("drop0", "drop1", t), _prog("drop0", "drop1", t - 0.05), _prog("drop0", "drop1", t - 0.14)]
	var loop_p := [_prog("loop0", "loop1", t), _prog("loop0", "loop1", t - 0.05), _prog("loop0", "loop1", t - 0.14)]
	var fronts := {}
	var n := _cell_u.size()
	for i in n:
		var kind := _cells[i * 4 + 2]
		if kind == 3:
			continue
		var id := _cells[i * 4 + 3]
		var ps: Array = line_p if kind == 2 else (drop_p if id <= 2 else loop_p)
		var p: float = ps[0]
		var u := _cell_u[i]
		if u > p or p <= 0.0:
			continue
		var col := cream
		if u > ps[1]:
			col = white
		elif u > ps[2]:
			col = warm
		if p < 1.0 and (not fronts.has(id) or u > _cell_u[fronts[id]]):
			fronts[id] = i
		_put(_cells[i * 4], _cells[i * 4 + 1], col)
	# 星（瞬いて灯る）
	for d in _dots:
		var a: float = t - d["t"]
		if a < 0.0:
			continue
		var ci: int = d["ci"]
		var cj: int = d["cj"]
		var dia: int = d["dia"]
		var r_up := int(ceil(dia / 2.0))
		if a < 2.0 / 60.0:
			_put(ci, cj, white)
			continue
		if a < 4.0 / 60.0:
			_put(ci, cj, white)
			_put(ci + 1, cj, white)
			_put(ci - 1, cj, white)
			_put(ci, cj + 1, white)
			_put(ci, cj - 1, white)
			continue
		var body: int = _c["dot"]
		if a < 10.0 / 60.0:
			body = white
		elif a < 18.0 / 60.0:
			body = warm
		var dcells: PackedInt32Array = d["cells"]
		for k in range(0, dcells.size(), 2):
			_put(dcells[k], dcells[k + 1], body)
		var arm_len := 0
		if a < 8.0 / 60.0:
			arm_len = r_up + 3
		elif a < 14.0 / 60.0:
			arm_len = r_up + 2
		elif a < 20.0 / 60.0:
			arm_len = r_up + 1
		var back := 0 if dia % 2 == 1 else 1
		for k in range(r_up, arm_len + 1):
			var col := arm_dim if k >= arm_len - 1 else arm
			_put(ci + k, cj, col)
			_put(ci - k - back, cj, col)
			_put(ci, cj + k, col)
			_put(ci, cj - k - back, col)
		if a >= 6.0 / 60.0 and a < 16.0 / 60.0:
			_put(ci + r_up, cj + r_up, arm_dim)
			_put(ci - r_up - 1, cj + r_up, arm_dim)
			_put(ci + r_up, cj - r_up - 1, arm_dim)
			_put(ci - r_up - 1, cj - r_up - 1, arm_dim)
	# 筆先のきらめき（描いている間、先頭の周りに小さな十字。15 コマ/秒で明滅）
	var blink := int(floorf(t * 15.0)) % 2 == 1
	for id in [0, 1, 2, 3, 4]:
		if not fronts.has(id):
			continue
		var i: int = fronts[id]
		var x := _cells[i * 4]
		var y := _cells[i * 4 + 1]
		_put(x, y, white)
		var a_col := arm if blink else arm_dim
		_put(x + 1, y, a_col)
		_put(x - 1, y, a_col)
		_put(x, y + 1, a_col)
		_put(x, y - 1, a_col)
		if blink:
			_put(x + 2, y, arm_dim)
			_put(x - 2, y, arm_dim)
			_put(x, y + 2, arm_dim)
			_put(x, y - 2, arm_dim)
	# 描き終わり: 線が白→明るい→元へ（段で）
	if ad >= 0.0 and ad < 9.0 / 60.0:
		var flash := white if ad < 3.0 / 60.0 else hi
		for i in n:
			_put(_cells[i * 4], _cells[i * 4 + 1], flash)
	# きらめき（角の先・しずくの先・最初の星・一番大きい星）
	for b in _burst:
		_sparkle(b[0], b[1], t - b[2], b[3], b[4] == 1)
	# 文字: 1 字ずつ、上から下へ現れる（新しい段は白→あたたかい色→クリーム色）
	if _t.has("text0"):
		var text0: float = _t["text0"]
		var step: float = _t["textStep"]
		var wipe: float = _t["textWipe"]
		for k in range(0, _text_cells.size(), 4):
			var reveal_at := text0 + _text_cells[k + 2] * step + wipe * (float(_text_cells[k + 3]) / float(_text_h))
			if t < reveal_at:
				continue
			var age := t - reveal_at
			_put(_text_cells[k], _text_cells[k + 1], white if age < 0.05 else (warm if age < 0.14 else cream))
	# 光の帯（斜め・30 コマ/秒の段）
	var shine0: float = _t["shine0"]
	var shine1: float = _t["shine1"]
	if t >= shine0 and t < shine1:
		var sp := (t30 - shine0) / (shine1 - shine0)
		var s_pos := _shine_lo + (_shine_hi - _shine_lo) * sp
		for i in n:
			_shine_put(_cells[i * 4], _cells[i * 4 + 1], s_pos, white, hi)
		for k in range(0, _text_cells.size(), 4):
			_shine_put(_text_cells[k], _text_cells[k + 1], s_pos, white, hi)
	# 一番大きい星の瞬き
	var main: Dictionary = _dots[_main_dot]
	var at := (t - float(_t["twinkle"])) * 0.8
	_sparkle(main["ci"], main["cj"], at, int(ceil(int(main["dia"]) / 2.0)), int(main["dia"]) % 2 == 0)
	if at >= 0.05 and at < 0.25:
		var body: PackedInt32Array = main["cells"]
		for k in range(0, body.size(), 2):
			_put(body[k], body[k + 1], white)
	_image.set_data(_w, _h, false, Image.FORMAT_RGB8, _buf)
	return _image

func _shine_put(x: int, y: int, s_pos: float, white: int, hi: int) -> void:
	var dist := absf(x + y - s_pos)
	if dist < 1.5:
		_put(x, y, white)
	elif dist < 3.5:
		_put(x, y, hi)

## 十字のきらめき（腕が 1→2→3→2→1 と伸び縮み）。inner: 星の上なら星の外から腕を出す。even: 直径が偶数の星
func _sparkle(x: int, y: int, a: float, inner: int, even: bool) -> void:
	if a < 0.0 or a > 0.34:
		return
	var arm_len: int = [0, 1, 2, 3, 2, 1, 0][mini(6, int(floorf(a / 0.05)))]
	var white: int = _c["white"]
	var arm: int = _c["arm"]
	var arm_dim: int = _c["armDim"]
	if inner == 0:
		_put(x, y, white)
	var lo := 1 if even else 0
	for k in range(1, arm_len + 1):
		var col := arm_dim if k == arm_len else arm
		var r := inner + k
		_put(x + r - lo, y, col)
		_put(x - r, y, col)
		_put(x, y + r - lo, col)
		_put(x, y - r, col)
	if arm_len >= 2 and inner == 0:
		_put(x + 1, y + 1, arm_dim)
		_put(x - 1, y + 1, arm_dim)
		_put(x + 1, y - 1, arm_dim)
		_put(x - 1, y - 1, arm_dim)

func _put(x: int, y: int, col: int) -> void:
	if x < 0 or y < 0 or x >= _w or y >= _h:
		return
	var o := (y * _w + x) * 3
	_buf[o] = (col >> 16) & 255
	_buf[o + 1] = (col >> 8) & 255
	_buf[o + 2] = col & 255

func _lin(t0: float, t1: float, tt: float) -> float:
	return clampf((tt - t0) / (t1 - t0), 0.0, 1.0)

func _prog(k0: String, k1: String, tt: float) -> float:
	var x := clampf((tt - float(_t[k0])) / (float(_t[k1]) - float(_t[k0])), 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func _color_of(key: String) -> Color:
	var v: int = _c[key]
	return Color8((v >> 16) & 255, (v >> 8) & 255, v & 255)

# ---- データ

func _load_data() -> void:
	var text := FileAccess.get_file_as_string(DATA_PATH)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("RBMLogoIntro: データを読めない %s" % DATA_PATH)
		data = {"size": [320, 180], "duration": 0.0, "T": {}, "colors": {"bg": "#000000"}}
	var size: Array = data["size"]
	_w = int(size[0])
	_h = int(size[1])
	duration = float(data.get("duration", 0.0))
	_t = data.get("T", {})
	for key in _t:
		if _t[key] is Array:
			var arr: Array = _t[key]
			_t[key] = arr.map(func(v): return float(v))
	_fade_times = PackedFloat64Array(_t.get("fade", []))
	var colors: Dictionary = data.get("colors", {})
	for key in colors:
		_c[key] = str(colors[key]).trim_prefix("#").hex_to_int()
	_cells = _ints(data.get("cells", []))
	_cell_u = PackedFloat64Array(data.get("cell_u", []))
	_halo1 = _ints(data.get("halo1", []))
	_halo2 = _ints(data.get("halo2", []))
	for d in data.get("dots", []):
		_dots.append({"ci": int(d["ci"]), "cj": int(d["cj"]), "dia": int(d["dia"]), "t": float(d["t"]), "cells": _ints(d["cells"])})
	_main_dot = int(data.get("main_dot", 0))
	for s in data.get("bg_stars", []):
		_stars.append([int(s[0]), int(s[1]), int(s[2]), float(s[3]), float(s[4]), int(s[5])])
	for b in data.get("burst", []):
		_burst.append([int(b[0]), int(b[1]), float(b[2]), int(b[3]), int(b[4])])
	var text_data: Dictionary = data.get("text", {})
	_text_cells = _ints(text_data.get("cells", []))
	_text_h = maxi(1, int(text_data.get("height", 1)))
	var shine: Array = data.get("shine", [0, 0])
	_shine_lo = float(shine[0])
	_shine_hi = float(shine[1])
	reference_md5 = data.get("reference_md5", {})
	_bg_buf.resize(_w * _h * 3)
	var bg: int = _c.get("bg", 0)
	for i in _w * _h:
		_bg_buf[i * 3] = (bg >> 16) & 255
		_bg_buf[i * 3 + 1] = (bg >> 8) & 255
		_bg_buf[i * 3 + 2] = bg & 255
	_image = Image.create_from_data(_w, _h, false, Image.FORMAT_RGB8, _bg_buf)

static func _ints(values: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(values.size())
	for i in values.size():
		out[i] = int(values[i])
	return out
