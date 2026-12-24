class_name RBMWorkbenchFx
extends RBMDeskFx
## ホームの「ボス作成」を押した時（2026-12-24 ユーザーが動画で決めた「2_ボス作成を押した時」）: 竜のシールがはがれて飛んでいき、
## まっさらになったカセットが浮いて部品に開く。その間にホームの窓がどき、下のマットが「新しいボス戦を作る」の札へすべる。
## カセットは閉じて札に着き、最後に鉛筆が落ちてくる（約1.3秒）。
## - 作成の入口の画面は、押した時に今までどおり開いている。ここではその札の見た目の場所を動かし、ホームの写しの窓を手前と奥に重ねるだけ。
## - 音は、最後の鉛筆がごく小さく鳴るだけ（はがす音は無し。2026-12-24 ユーザー決定）。
## - クリック・決定・戻るで、すぐ入口の画面へ進む。

## ボス作成の曲を始めてよい時
signal music_ready

const PEEL := preload("res://src/bossmaker/desktop/fx/rbm_sticker_peel.gdshader")
const DRAGON := "res://assets_bossmaker/ui/cassette/boss/boss_dragon.png"
## 開いて閉じるカセット（立体の道具で1コマずつ焼いた 44 コマ）。HEART = 1コマの中の、カセットの中心
const SHEET := "res://assets_bossmaker/ui/desk/open_cart.png"
const CELL := Vector2(292, 224)
const COLUMNS := 7
const FRAMES := 44
const HEART := Vector2(142, 112)
## 窓がどき始める・カセットが浮いて開く・基板がはまる・閉じる・札に着くコマ（押してから 2 コマ後に始まる）
const T := 3.0
const OPEN := 10.0
const BOARD := OPEN + 23.0
const SHUT := OPEN + 30.0
const LAND := OPEN + 41.0
const PEELED := 13.0
const GONE := 38.0
const MUSIC := 31.0
## シールの四角（ドット）と、その中のシールの左上・はがす向き
const AREA := Vector2(300, 230)
const STICKER := Vector2(40, 130)
const DIRECTION := Vector2(0.86, -0.51)
## ホームの絵の中のシール・鉛筆が着く所（入口の札の絵の鉛筆と同じ）
const SEAL := Vector2(58, 57)
const PEN := Vector2(152, 104)
const HALF := Vector2(86, 78)   # 平らなカセット（75）の半分
const SPARK := Color("fff3c4")

var _top: RBMCreatorTopChoice
var _back: Control
var _shot: RBMScreenShot
var _under: Control
var _pieces := {}
var _pic: Control
var _mat: Control
var _bench: Control
var _marks: Control
var _inside: RBMCassette
var _cart: Control
var _flat: RBMCassette
var _seal: ColorRect
var _pen: Control
var _pen_shadow: Control
var _front: Control
var _music_sent := false

## panel = 入口の画面（地の部品 ground の上に、ホームの窓を重ねる）
static func play(panel: Control, ground: Control, top: RBMCreatorTopChoice, back_button: Control, shot: RBMScreenShot) -> RBMWorkbenchFx:
	var fx := RBMWorkbenchFx.new()
	fx._top = top
	fx._back = back_button
	fx._shot = shot
	fx.length = LAND + 26.0
	fx.cues = [[LAND + 9.0, "desk_pencil", -14.0]]
	fx._build_under(panel, ground)
	fx.start(panel)
	return fx

static func shaders() -> Array:
	return [PEEL, RBMScreenShot.CUT]

static var _sheet: Texture2D
## ホームを出している間に、裏で読んでおく（押した時に止まらないように）
static func warm() -> void:
	if RBMDeskFx.enabled() and _sheet == null and ResourceLoader.load_threaded_get_status(SHEET) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(SHEET)

static func sheet() -> Texture2D:
	if _sheet == null:
		_sheet = ResourceLoader.load_threaded_get(SHEET) if ResourceLoader.load_threaded_get_status(SHEET) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(SHEET)
	return _sheet

## 奥（入口の札より下）: ホームの窓とアイコン
func _build_under(panel: Control, ground: Control) -> void:
	_under = Control.new()
	_under.name = "LeavingHome"
	_under.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_under.set_meta("world_skip", true)
	for e: Array in [["news", Rect2(14, 300, 276, 54), Rect2(0, 0, 272, 50)], ["cont", Rect2(298, 300, 276, 54), Rect2(0, 0, 272, 50)],
			["icons", Rect2(574, 30, 66, 326), Rect2()], ["challenge", Rect2(14, 30, 276, 262), Rect2(0, 0, 272, 258)], ["create", Rect2(298, 30, 276, 262), Rect2(0, 0, 272, 258)]]:
		var piece := _shot.piece(e[1], true, e[2])
		_pieces[e[0]] = piece
		_under.add_child(piece)
	# 絵が抜けた跡
	var hollow := Control.new()
	hollow.material = null
	hollow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hollow.draw.connect(func(): _hollow(hollow, 10, 22, 252, 164, Color("a39b8c"), Color("8d8577")))
	_pieces["create"].add_child(hollow)
	panel.add_child(_under)
	panel.move_child(_under, ground.get_index() + 1)

func _begin() -> void:
	_pic = _node(self)
	_pic.clip_contents = true
	_mat = _node(_pic)
	_mat.draw.connect(_draw_mat)
	_bench = RBMCreatorTopChoice.NewArt.new()
	for child in _bench.get_children():
		child.queue_free()
	_bench.size = RBMCreatorTopChoice.ART_RECT.size
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.add_child(_bench)
	_marks = _node(_pic)
	_marks.draw.connect(_draw_marks)
	_inside = _blank_cassette(_pic)
	_cart = _node(self)
	_cart.draw.connect(_draw_cart)
	_flat = _blank_cassette(self)
	_seal = ColorRect.new()
	_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal.size = AREA * K
	var m := ShaderMaterial.new()
	m.shader = PEEL
	m.set_shader_parameter("art", load(DRAGON))
	m.set_shader_parameter("area", AREA)
	m.set_shader_parameter("at", STICKER)
	m.set_shader_parameter("size", Vector2(88, 60))
	m.set_shader_parameter("n", DIRECTION.normalized())
	_seal.material = m
	add_child(_seal)
	_pen_shadow = RBMCreatorTopChoice.PenMark.new()
	_pen = RBMCreatorTopChoice.PenMark.new()
	add_child(_pen_shadow)
	add_child(_pen)
	_front = _node(self)
	_front.draw.connect(_draw_front)
	sheet()

func _node(parent: Node) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(c)
	return c

func _blank_cassette(parent: Node) -> RBMCassette:
	var c := RBMCassette.new().setup("", "", "SIMPLE", 75)
	c.show_shadow = false
	parent.add_child(c)
	return c

# --- 動き -----------------------------------------------------------------------
func _slide(f: float) -> float:
	return io(p(f, T + 4.0, T + 27.0))

## 札が下から上がってくる（着く所で 2 ドットだけ沈む）
func _rise(f: float, a: float, b: float) -> float:
	return (1.0 - ou4(p(f, a, b))) * 330.0 + (sin(p(f, b - 4.0, b + 7.0) * PI) * 2.0 if f > b - 4.0 else 0.0)

## 動いているマットの左上
func _mat_at(f: float) -> Vector2:
	var k := _slide(f)
	return Vector2(lerpf(308, 30, k), lerpf(52, 44, k)) + Vector2(0, -sin(k * PI) * 6.0 + (_rise(f, T + 8.0, T + 28.0) if f >= T + 28.0 else 0.0))

func _cart_in_mat(f: float) -> Vector2:
	var k := _slide(f)
	return Vector2(lerpf(16, 50, k), lerpf(12, 4, k))

## 浮いているカセットの中心
func _heart(f: float) -> Vector2:
	var k0 := _slide(OPEN)
	var a := Vector2(lerpf(308, 30, k0), lerpf(52, 44, k0)) + _cart_in_mat(OPEN) + HALF
	var up := io(p(f, OPEN, OPEN + 15.0))
	var down := io(p(f, SHUT - 3.0, LAND))
	return a.lerp(Vector2(330, 178), up).lerp(Vector2(80, 48) + HALF, down) + Vector2(-6.0 * p(f, OPEN + 10.0, SHUT), 0)

func _step(f: float) -> void:
	var g := maxf(0.0, f - T)
	var fall := g * g * 1.35
	_pieces["news"].move(Vector2(0, fall * 0.9))
	_pieces["cont"].move(Vector2(0, fall))
	_pieces["icons"].move(Vector2(iq(p(f, T, T + 14.0)) * 80.0, 0))
	_pieces["challenge"].move(Vector2(-io(p(f, T + 1.0, T + 22.0)) * 300.0, 0))
	_pieces["create"].move(Vector2(0, iq(maxf(0.0, g - 3.0)) * 1.25))
	shift(_top.new_card, Vector2(0, _rise(f, T + 8.0, T + 28.0)))
	shift(_top.edit_card, Vector2(0, _rise(f, T + 13.0, T + 33.0)))
	shift(_back, Vector2(0, (1.0 - ou(p(f, T + 32.0, T + 44.0))) * 40.0))
	fade(_top.new_card.art, 0.0)
	# マットが、そのまま札の絵になる
	var k := _slide(f)
	_pic.position = _mat_at(f).round() * K
	_pic.size = Vector2(roundf(lerpf(252, 270, k)), 164) * K
	_bench.modulate.a = floorf(p(k, 0.12, 0.92) * 8.0) / 8.0
	_mat.queue_redraw()
	_marks.queue_redraw()
	_inside.visible = f < OPEN
	_inside.position = _cart_in_mat(f).round() * K
	# 浮いているカセット（平らな絵と立体の絵を、始めと終わりで入れ替える）
	var hop := 0.0
	if f >= LAND:
		hop = [0.0, -1.0, -1.0, 0.0][clampi(int(f - LAND), 0, 3)]
	_flat.position = ((_heart(f) - HALF).round() + Vector2(0, hop)) * K
	_flat.modulate.a = 1.0 if f >= LAND else (1.0 - p(f, OPEN, OPEN + 3.0) if f < OPEN + 3.0 else p(f, LAND - 5.0, LAND - 1.0))
	_flat.visible = f >= OPEN
	_cart.queue_redraw()
	# はがれるシール
	_seal.visible = f <= GONE
	if _seal.visible:
		var n := DIRECTION.normalized()
		var from := (STICKER + Vector2(0, 60)).dot(n) - 4.0
		var to := (STICKER + Vector2(88, 0)).dot(n) + 4.0
		var e := p(f, 0.0, PEELED)
		(_seal.material as ShaderMaterial).set_shader_parameter("d", lerpf(from, to, e * (0.35 + 0.65 * e)))
		var q := maxf(0.0, f - PEELED)
		var at := minf(f, PEELED)
		_seal.position = (_mat_at(at) + SEAL + _cart_in_mat(at) - Vector2(16, 12) - STICKER + n * (q * 7.0 + q * q * 1.5) + Vector2(0, sin(q * 0.5) * 3.0)).round() * K
	# 鉛筆が上から落ちてきて、ラベルの上で小さく跳ねる
	var h := bounce(p(f, LAND - 2.0, LAND + 18.0)) * 150.0
	_pen.visible = f >= LAND - 2.0
	_pen.position = (PEN - Vector2(0, h)).round() * K
	_pen_shadow.visible = _pen.visible and h > 1.0 and h < 90.0
	_pen_shadow.position = (PEN + Vector2(2, 2 + h * 0.06)).round() * K
	_pen_shadow.modulate = Color(0, 0, 0, 0.20 * (1.0 - h / 90.0))
	_front.queue_redraw()
	if not _music_sent and f >= MUSIC:
		_music_sent = true
		music_ready.emit()

func _restore() -> void:
	super()
	if is_instance_valid(_under):
		_under.queue_free()

# --- 絵 -------------------------------------------------------------------------
func _paint(f: float) -> void:
	# 札の、まだ絵が無い所
	_hollow(self, 30, 44 + _rise(f, T + 8.0, T + 28.0), 270, 164, Color("e0d4b8"), Color("cdbf9f"))
	var lift := sin(_slide(f) * PI)
	if lift > 0.02:
		var at := _mat_at(f)
		box(self, at.x + 1 + lift * 4, at.y + 1 + lift * 7, _pic.size.x / K, 164, Color(0, 0, 0, 0.30))

static func _hollow(c: CanvasItem, x: float, y: float, w: float, h: float, fill: Color, dark: Color) -> void:
	box(c, x, y, w, h, fill)
	box(c, x, y, w, 2, dark)
	box(c, x, y, 2, h, dark)

func _draw_mat() -> void:
	var k := _slide(frame)
	var w := _pic.size.x / K
	box(_mat, 0, 0, w, 164, Color("2f6b57"))
	var x := roundf(lerpf(10, 14, k))
	while x < w:
		box(_mat, x, 0, 1, 164, Color("3d7a65"))
		x += 14.0
	var y := roundf(lerpf(8, 14, k))
	while y < 164.0:
		box(_mat, 0, y, w, 1, Color("3d7a65"))
		y += 14.0

## 属性の印とチップ（絵が動き出すと右へはらわれる）と、まだ浮いていないカセットの影
func _draw_marks() -> void:
	var sweep := iq(p(frame, T + 1.0, T + 16.0)) * 110.0
	var colors := {"炎": Color("e2542c"), "氷": Color("4aa6dc"), "雷": Color("e8b52a")}
	var n := 0
	for e: String in colors:
		var x := 204.0 + n * 17 + sweep * (1.0 + n * 0.15)
		var y := 32.0 + n * 12
		RBMDesktop.disc(_marks, x, y, 12, Color.WHITE)
		RBMDesktop.disc(_marks, x, y, 10, colors[e])
		RBMDesktop.element_icon(_marks, e, x - 4, y - 4, Color.WHITE)
		n += 1
	for i in 3:
		var x := 196.0 + sweep * (0.9 + i * 0.12)
		var y := 112.0 + i * 15
		RBMDesktop.round_rect(_marks, x, y, 50, 11, Color("1f2026"), 1)
		for q in 5:
			RBMDesktop.rect(_marks, x + 4 + q * 9, y - 2, 3, 2, Color("c9ced6"))
			RBMDesktop.rect(_marks, x + 4 + q * 9, y + 11, 3, 2, Color("9aa0aa"))
	if frame < OPEN:
		var at := _cart_in_mat(frame)
		box(_marks, at.x + 4, at.y + 6, 170, 152, Color(0, 0, 0, 0.3))

func _draw_cart() -> void:
	var f := frame
	if f < OPEN:
		return
	if f >= LAND:
		box(_cart, 84, 54, 170, 152, Color(0, 0, 0, 0.3))
		return
	var i := clampi(int(f - OPEN), 0, FRAMES - 1)
	var src := Rect2(Vector2(i % COLUMNS, i / COLUMNS) * CELL, CELL)
	var at := _heart(f) - HEART
	var h := sm(p(f, OPEN, OPEN + 10.0)) * (1.0 - sm(p(f, SHUT + 1.0, LAND)))
	part(_cart, sheet(), src, at.x + 4 + 9 * h, at.y + 6 + 20 * h, Color(0, 0, 0, 0.30 - 0.08 * h))
	part(_cart, sheet(), src, at.x, at.y)

func _draw_front() -> void:
	if not _playing:
		return
	# 基板がはまった時・閉じた時の小さな火花
	for e: Array in [[BOARD, 6, 30.0, Vector2(62, -14)], [SHUT, 10, 72.0, Vector2.ZERO]]:
		var q := frame - float(e[0])
		if q < 0.0 or q >= 8.0:
			continue
		var at: Vector2 = _heart(frame) + e[3]
		for i in int(e[1]):
			var a := TAU * (i + 0.5) / int(e[1])
			var r := float(e[2]) + q * 6.0
			var z := 2.0 if q < 4.0 else 1.0
			box(_front, at.x + cos(a) * r * 1.25, at.y + sin(a) * r * 0.9, z, z, SPARK)
	# 上の帯は、窓がどくまでホームのまま
	if frame < T + 16.0:
		_shot.draw_part(_front, Rect2(0, 0, 640, 18), 0, 0)
