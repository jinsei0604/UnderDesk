class_name RBMPublishTransferFx
extends Control
## オンライン公開の演出（2026-12-21 ユーザー承認の 17c「世界にカセットのデータを転送する」、試作 pages/p15.js）。
## 画面を暗くして「オンラインに公開」の窓を開き、左のカセットから右の地球へデータの粒が飛ぶ。下に進み具合。
## 送り終わったら（finish(true)）緑の「公開しました！」・地球に明かり・輪 → 窓を閉じて finished(true)。
## 失敗（finish(false)）は窓の中に理由と「閉じる」→ 閉じて finished(false)。
## 通信の時間は分からないので、進み具合は試作の速さ（84コマで100%）で 90% まで進み、返事を待つ間は 98% へゆっくり近づく。
## 表示だけ。公開そのもの（RBMBossPublisher）は呼び出し側が行う。
## 出ている間のキーは全部ここで受ける（後ろの画面のボタンを押したり、Tab で動いたりしない）。終わったら return_focus へ返す。

signal finished(ok: bool)

const FPS := 60.0
## 試作の時刻（窓が開いてからのコマ）: 開き終わる・送り始め・試作で100%になる
const OPEN_FRAMES := 8
const START := 8
const RUN := 84
## 届いてから閉じ始めるまで・閉じる長さ
const DONE_HOLD := 71
const CLOSE_FRAMES := 8
const WIN := Rect2(110, 62, 420, 236)
const P0 := Vector2(262, 116)
const P1 := Vector2(336, 74)
const P2 := Vector2(404, 140)
const GLOBE := Vector2(452, 146)
const GLOBE_R := 44.0
const LIGHTS := [[0.4, -0.3], [1.1, 0.15], [1.9, -0.45], [2.6, 0.3], [3.3, -0.1], [4.0, 0.4], [4.7, -0.35], [5.4, 0.1], [0.9, 0.55],
	[2.2, -0.15], [3.8, -0.5], [5.9, -0.2], [1.5, 0.35], [4.4, 0.05]]
const PARTICLE_COLORS := [Color("ffe38a"), Color("7fd8ff"), Color("8fe07a"), Color("ffffff"), Color("f39a6b")]
const SCALE := [0, 2, 4, 7, 9, 12, 14, 16]
const Audio := preload("res://src/bossmaker/rbm_audio.gd")
const GlobeShader := preload("res://src/bossmaker/desktop/rbm_publish_globe.gdshader")

static var _blips: Dictionary = {}

var boss_name := ""
## カセットの下に出す名前（長ければ「…」）と、その幅（試作のドット）
var _shown_name := ""
const NAME_WIDTH := 115.0
const ID_LABEL_X := 140.0
## 終わった後にキーの操作を返す部品（初めは、演出の前に操作していた部品）。公開できた時は呼び出し側が安全な部品に変える
## （押したボタンは「公開を取り下げる」に変わるので、そのまま返すと続けて押した Enter で取り下げてしまう）。
var return_focus: Control
## 演出の前に、操作の枠が見えていたか（マウスで押した時は、枠を出さないまま返す）
var _focus_ring := false
var _t := 0.0
var _frame := 0
var _result := ""  # "" = 待っている、"ok"・"fail"
var _done_frame := -1
var _close_frame := -1
var _public_id := ""
var _message := ""
var _last_blip := -1
var _globe: ColorRect
var _cart: RBMCassette
var _scan: Control
var _close_button: Button
var _message_label: Label
var _blip_player: AudioStreamPlayer

func _init() -> void:
	name = "PublishTransferFx"
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_meta("desktop_skip", true)
	set_meta("world_skip", true)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## 演出を始める（boss_id は RBMVisualAssets のボスの ID、mode は "SIMPLE"・"HARDCORE"）。
func start(boss_id: String, p_boss_name: String, mode: String) -> void:
	boss_name = p_boss_name
	_shown_name = RBMDesktop.fit_text(p_boss_name, NAME_WIDTH, 10)
	_cart = RBMCassette.new().setup(boss_id, p_boss_name, mode, 50)
	_cart.show_shadow = false
	_cart.position = Vector2(146, 88) * RBMDesktop.K
	_cart.visible = false
	add_child(_cart)
	_globe = ColorRect.new()
	_globe.name = "Globe"
	_globe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var span := (GLOBE_R + 2.0) * 2.0
	_globe.position = (GLOBE - Vector2(GLOBE_R + 2.0, GLOBE_R + 2.0)) * RBMDesktop.K
	_globe.size = Vector2(span, span) * RBMDesktop.K
	var mat := ShaderMaterial.new()
	mat.shader = GlobeShader
	mat.set_shader_parameter("radius", GLOBE_R)
	mat.set_shader_parameter("gn", _globe_noise())
	_globe.material = mat
	_globe.visible = false
	add_child(_globe)
	_scan = ScanLayer.new()
	_scan.fx = self
	add_child(_scan)
	_blip_player = AudioStreamPlayer.new()
	add_child(_blip_player)
	_t = 0.0
	_frame = 0
	return_focus = get_viewport().gui_get_focus_owner()
	_focus_ring = return_focus != null and return_focus.has_focus(true)
	grab_focus(true)
	_cue("ui_screen", -2.0)
	set_process(true)
	queue_redraw()

## 公開の結果を渡す（ok: 公開できた、public_id: 挑戦する人が検索に使う公開ID、message: 失敗の理由）。
func finish(ok: bool, public_id: String = "", message: String = "") -> void:
	_result = "ok" if ok else "fail"
	_public_id = public_id
	_message = message

func is_running() -> bool:
	return is_processing()

## 試作の GN2（18×9 の値の表、種 11 の LCG）。
static func _globe_noise() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var s := 11
	for i in 162:
		s = (s * 1103515245 + 12345) & 0x7fffffff
		out.append(float(s) / float(0x7fffffff))
	return out

static func _ease(t: float) -> float:
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	return t * t * (3.0 - 2.0 * t)

static func _bez(t: float) -> Vector2:
	return (1.0 - t) * (1.0 - t) * P0 + 2.0 * (1.0 - t) * t * P1 + t * t * P2

func _process(delta: float) -> void:
	_t += delta
	var f := int(_t * FPS)
	if f == _frame:
		return
	_frame = f
	if _done_frame < 0 and _result == "ok" and f >= START + RUN:
		_done_frame = f
		_cue("ui_clear_check_success", 0.0)
	if _result == "fail" and _close_button == null and f >= START:
		_show_failure()
	if _done_frame >= 0 and _close_frame < 0 and f >= _done_frame + DONE_HOLD:
		_close()
	if _close_frame >= 0 and f >= _close_frame + CLOSE_FRAMES:
		set_process(false)
		finished.emit(_result == "ok")
		_give_focus_back()
		queue_free()
		return
	_play_blip(f)
	var open := _close_frame < 0 and f >= OPEN_FRAMES
	_cart.visible = open
	_globe.visible = open
	if open:
		(_globe.material as ShaderMaterial).set_shader_parameter("rot", f * 0.018)
	queue_redraw()
	_scan.queue_redraw()

func _close() -> void:
	if _close_frame >= 0:
		return
	_close_frame = _frame
	grab_focus(true)  # 「閉じる」が消えても、閉じ終わるまでキーを後ろへ渡さない
	if _close_button != null:
		_close_button.visible = false
	if _message_label != null:
		_message_label.visible = false
	_cue("ui_tab", -4.0)

func _show_failure() -> void:
	var room := (WIN.size.x - 60) * RBMDesktop.K  # 送っている時の棒と同じ幅
	_message_label = Label.new()
	_message_label.name = "PublishFailureLabel"
	_message_label.text = tr("公開できませんでした") + ("\n" + RBMDesktop.break_sentences(_message, room, RBMDesktop.SIZE_SMALL) if _message != "" else "")
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.position = Vector2(WIN.position.x + 30, WIN.position.y + 156) * RBMDesktop.K
	_message_label.size = Vector2(room, 46 * RBMDesktop.K)  # 下は「閉じる」の上まで
	_message_label.add_theme_font_override("font", RBMDesktop.font_small())
	_message_label.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
	_message_label.add_theme_color_override("font_color", Color("9a2b1e"))  # 灰色の窓の上で読める濃さの赤
	add_child(_message_label)
	_close_button = Button.new()
	_close_button.name = "PublishFailureCloseButton"
	_close_button.text = tr("閉じる")
	RBMDesktop.style_button(_close_button, "sub")
	_close_button.position = Vector2(WIN.end.x - 100, WIN.end.y - 34) * RBMDesktop.K
	_close_button.size = Vector2(84, 24) * RBMDesktop.K
	# 中国語の小さな字は行が高いので、行が多い時は「閉じる」に重ならない所まで上げる（2027-01-02）
	_message_label.position.y = minf(_message_label.position.y, _close_button.position.y - _message_label.get_line_count() * _message_label.get_line_height())
	_close_button.pressed.connect(_close)
	# 窓が出ている間、Tab・矢印で後ろの画面のボタンへ動かない
	for side in ["focus_neighbor_left", "focus_neighbor_right", "focus_neighbor_top", "focus_neighbor_bottom", "focus_next", "focus_previous"]:
		_close_button.set(side, NodePath("."))
	add_child(_close_button)
	_close_button.grab_focus(not _focus_ring)

## 呼び出し側（finished を受けた側）が自分で操作する部品を決めていれば、そのまま。
func _give_focus_back() -> void:
	if not is_inside_tree():
		return
	var now := get_viewport().gui_get_focus_owner()
	if now != null and now != self:
		return
	if is_instance_valid(return_focus) and return_focus.is_visible_in_tree() and return_focus.focus_mode != Control.FOCUS_NONE:
		return_focus.grab_focus(not _focus_ring)

## 送っている間のキーはここで止める。失敗の窓は、窓の外を押した後でも Enter・Esc で閉じられる。
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		return
	if _close_button != null and _close_button.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
		_close()
	accept_event()

## 「閉じる」を操作している時の Esc。送っている間の Esc も、後ろの画面（前の STEP へ戻る・一覧を閉じる）へ渡さない。
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _close_button != null and _close_button.visible:
		_close()

## 粒が出るたびの小さな音（試作の pub_audio.mjs: 2つに1つ、進むほど少し高く）。
func _play_blip(f: int) -> void:
	if _close_frame >= 0 or _done_frame >= 0 or _result == "fail":
		return
	var k := floori(float(f - START - 2) / 3.0)
	if k < 0 or k == _last_blip or (f - START - 2) % 3 != 0:
		return
	_last_blip = k
	if k % 2 == 1:
		return
	var p := float(k % 28) / 20.0
	var st: int = SCALE[mini(7, floori(p * 8.0))] + (0 if k % 4 != 0 else 5)
	_blip_player.stream = _blip(st)
	_blip_player.volume_db = -26.0
	_blip_player.play()

static func _blip(semitones: int) -> AudioStreamWAV:
	if _blips.has(semitones):
		return _blips[semitones]
	var hz := 880.0 * pow(2.0, semitones / 12.0)
	var rate := 48000
	var n := int(0.045 * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var e := minf(1.0, t / 0.002) * exp(-t / 0.012)
		var s := sin(TAU * hz * t)
		var v := (tanh(s * 2.2) * 0.7 + 0.3 * sin(TAU * hz * 2.0 * t)) * e
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	_blips[semitones] = wav
	return wav

func _cue(key: String, gain_db: float) -> void:
	var owner_node: Node = get_parent() if get_parent() != null else self
	Audio.for_owner(owner_node).play_sound(key, gain_db)

## 進み具合（0〜1）
func _progress(f: int) -> float:
	if _done_frame >= 0:
		return 1.0
	var p := _ease(clampf(float(f - START) / RUN, 0.0, 1.0))
	if f < START + RUN:
		return minf(p, 0.9) if _result != "ok" else p
	# 返事を待っている間は 90% から 98% へゆっくり
	return 0.9 + 0.08 * (1.0 - exp(-float(f - START - RUN) / 180.0))

func _draw() -> void:
	var f := _frame
	var K := RBMDesktop.K
	RBMDesktop.rect(self, 0, 18, size.x / K, size.y / K - 18, Color(16 / 255.0, 22 / 255.0, 26 / 255.0, 0.55))
	var hh := WIN.size.y
	if f < OPEN_FRAMES:
		hh = roundf(WIN.size.y * minf(1.0, (f + 1) / 8.0))
	if _close_frame >= 0:
		hh = roundf(WIN.size.y * maxf(0.0, 1.0 - (f - _close_frame + 1) / 8.0))
	if hh < WIN.size.y:
		var y := WIN.position.y + floorf((WIN.size.y - hh) / 2.0)
		RBMDesktop.rect(self, WIN.position.x, y, WIN.size.x, hh, RBMDesktop.PX)
		RBMDesktop.rect(self, WIN.position.x + 1, y + 1, WIN.size.x - 2, maxf(0.0, hh - 2), RBMDesktop.PF)
		return
	RBMDesktop.window(self, WIN.position.x, WIN.position.y, WIN.size.x, WIN.size.y, tr("オンラインに公開"))
	# 転送の画面（暗い窓・点の網・星）
	RBMDesktop.inset(self, 120, 82, 400, 132, Color("0f1a2e"))
	var y := 90
	while y < 212:
		var x := 128
		while x < 516:
			RBMDesktop.rect(self, x, y, 1, 1, Color(120 / 255.0, 170 / 255.0, 220 / 255.0, 0.16))
			x += 8
		y += 8
	var s := 5
	for i in 26:
		s = (s * 1103515245 + 12345) & 0x7fffffff
		var sx := 122 + int(float(s) / 0x7fffffff * 394)
		s = (s * 1103515245 + 12345) & 0x7fffffff
		var sy := 84 + int(float(s) / 0x7fffffff * 126)
		RBMDesktop.rect(self, sx, sy, 1, 1, Color(200 / 255.0, 225 / 255.0, 1.0, 0.45) if (i + (f >> 3)) % 7 != 0 else Color(1, 1, 1, 0.9))
	RBMDesktop.draw_text(self, 146, 198, _shown_name, 10, Color("a9c7e8"), false, HORIZONTAL_ALIGNMENT_CENTER, NAME_WIDTH)
	RBMDesktop.draw_text(self, GLOBE.x - 60, 198, tr("世界中のプレイヤー"), 10, Color("a9c7e8"), false, HORIZONTAL_ALIGNMENT_CENTER, 120)
	# 道すじ（点線）
	var t := 0.0
	while t <= 1.0:
		var b := _bez(t)
		RBMDesktop.rect(self, roundf(b.x), roundf(b.y), 1, 1, Color(140 / 255.0, 200 / 255.0, 1.0, 0.35))
		t += 0.045
	_draw_rings(f)
	# データの粒（3コマごとに出て、26コマで届く。返事を待つ間も出し続ける）
	if _done_frame < 0 and _result != "fail":
		var last_k := floori(float(f - START - 2) / 3.0)
		for k in range(maxi(0, last_k - 9), last_k + 1):
			var fe := START + 2 + k * 3
			var age := f - fe
			if age < 0 or age > 26:
				continue
			var tt := _ease(age / 26.0)
			var at := _bez(tt)
			var sz := 4 if age < 20 else 3
			var c: Color = PARTICLE_COLORS[k % 5]
			for bb in [3, 2, 1]:
				var tb := _ease(maxf(0.0, age - bb * 1.5) / 26.0)
				var bp := _bez(tb)
				RBMDesktop.rect(self, roundf(bp.x) - 1, roundf(bp.y) - 1, 2, 2, Color(170 / 255.0, 225 / 255.0, 1.0, 0.55 - 0.15 * bb))
			RBMDesktop.rect(self, roundf(at.x) - 2, roundf(at.y) - 2, sz + 2, sz + 2, Color(1, 1, 1, 0.18))
			RBMDesktop.rect(self, roundf(at.x) - 1, roundf(at.y) - 1, sz, sz, c)
			if age == 26:
				RBMDesktop.rect(self, P2.x - 1, P2.y - 3, 2, 7, Color.WHITE)
				RBMDesktop.rect(self, P2.x - 3, P2.y - 1, 7, 2, Color.WHITE)
	# 下: 進み具合
	if _result == "fail":
		return
	var p := _progress(f)
	var n := floori(p * 20.0)
	RBMDesktop.inset(self, 140, 238, 360, 16)
	for i in 20:
		var x := int(143 + i * 17.8)
		var on := i < n
		RBMDesktop.rect(self, x, 241, 15, 10, (Color("4f9244") if _done_frame >= 0 else Color("3b80c4")) if on else Color("d9d2c2"))
		if on:
			RBMDesktop.rect(self, x, 241, 15, 2, Color(1, 1, 1, 0.35))
	if _done_frame < 0:
		RBMDesktop.draw_text(self, 140, 221, tr("カセットのデータを送っています"), 12, RBMDesktop.PX)
		RBMDesktop.draw_text(self, 440, 221, "%d%%" % roundi(p * 100.0), 12, RBMDesktop.PX, false, HORIZONTAL_ALIGNMENT_RIGHT, 60)
	else:
		var done_text := tr("公開しました！")
		RBMDesktop.draw_text(self, 140, 220, done_text, 12, Color("3c7a34"), true)
		if f >= _done_frame + 10:
			RBMDesktop.draw_text(self, 140 + RBMDesktop.text_width(done_text, true) + 12, 222, tr("世界中の人が挑戦できます"), 10, Color("6b6355"))
			if _public_id != "":
				RBMDesktop.draw_text(self, ID_LABEL_X, 266, tr("公開ID"), 10, Color("6b6355"))
				RBMDesktop.draw_text(self, id_value_x(tr("公開ID")), 264, _public_id, 12, RBMDesktop.PX, true)
		RBMDesktop.draw_text(self, 440, 221, "100%", 12, RBMDesktop.PX, false, HORIZONTAL_ALIGNMENT_RIGHT, 60)

## 公開IDの番号を書く所（試作のドット）。日本語の「公開ID」は 180 のまま。英語の「Public ID」は長くて番号と重なっていたので、字の幅だけ右へずらす（2026-12-24）。
static func id_value_x(label: String) -> float:
	var w := RBMDesktop.font_for(10, false).get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10 * RBMDesktop.K).x / RBMDesktop.K
	return maxf(180.0, ceilf(ID_LABEL_X + w + 8.0))

## 届いた時の輪（地球の外側。地球そのものはシェーダー、光と明かりは ScanLayer）。
func _draw_rings(f: int) -> void:
	if _done_frame < 0:
		return
	var ring_t := f - _done_frame
	for pair in [[0, 0.8], [7, 0.5]]:
		var tt: int = ring_t - int(pair[0])
		if tt < 0 or tt > 22:
			continue
		var rr := GLOBE_R + 3.0 + tt * 1.6
		var al: float = float(pair[1]) * (1.0 - tt / 22.0)
		var q := 0
		while q < 360:
			var th := deg_to_rad(q)
			RBMDesktop.rect(self, roundf(GLOBE.x + rr * cos(th)), roundf(GLOBE.y + rr * sin(th)), 1, 1, Color(170 / 255.0, 230 / 255.0, 1.0, al))
			q += 2

## カセットと地球より手前の層: ラベルを読み取る光の線・地球の光と明かり。
class ScanLayer:
	extends Control
	var fx: RBMPublishTransferFx
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		if fx == null or fx._cart == null or not fx._cart.visible:
			return
		var f := fx._frame
		var tf := f - START
		var running := fx._done_frame < 0 and fx._result != "fail" and f >= START
		if running:
			var lx := 162.0
			var ly := 103.0
			var lw := 82.0
			var lh := 70.0
			var sy := ly + floorf(fmod(tf * 1.7, lh))
			RBMDesktop.rect(self, lx, ly, lw, sy - ly, Color(150 / 255.0, 230 / 255.0, 1.0, 0.10))
			RBMDesktop.rect(self, lx, sy - 2, lw, 2, Color(170 / 255.0, 235 / 255.0, 1.0, 0.30))
			RBMDesktop.rect(self, lx, sy, lw, 1, Color(220 / 255.0, 250 / 255.0, 1.0, 0.95))
		var r := GLOBE_R
		RBMDesktop.rect(self, GLOBE.x - roundf(r * 0.45), GLOBE.y - roundf(r * 0.55), 3, 2, Color(1, 1, 1, 0.55))
		RBMDesktop.rect(self, GLOBE.x - roundf(r * 0.45) + 3, GLOBE.y - roundf(r * 0.55) + 2, 1, 1, Color(1, 1, 1, 0.4))
		# 公開した後に世界のあちこちに灯る明かり
		var rot := f * 0.018
		var lights := 0 if fx._done_frame < 0 else mini(14, floori((f - fx._done_frame) / 2.0) + 1)
		for i in lights:
			var lo: float = LIGHTS[i][0]
			var la: float = LIGHTS[i][1]
			var a := lo - rot
			if cos(a) * cos(la) < 0.15:
				continue
			var px := roundf(GLOBE.x + r * sin(a) * cos(la))
			var py := roundf(GLOBE.y + r * sin(la))
			RBMDesktop.rect(self, px - 1, py, 4, 2, Color(1, 227 / 255.0, 138 / 255.0, 0.35))
			RBMDesktop.rect(self, px, py - 1, 2, 4, Color(1, 227 / 255.0, 138 / 255.0, 0.35))
			RBMDesktop.rect(self, px, py, 2, 2, Color("ffe38a") if i % 3 != 0 else Color("fff6d0"))
