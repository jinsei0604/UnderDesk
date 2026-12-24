class_name RBMWorldArrivalFx
extends RBMDeskFx
## ホームの「挑戦」を押した時（2026-12-24 ユーザーが動画で決めた「1_挑戦を押した時」）: 夜空と大きな地球が上がり、世界のあちこちから
## 光が飛んできて、カセットが下から1段ずつ組み上がる。10本そろうと店の明かりがついて、いつもの棚になる（通信が速ければ約1.4秒）。
## 音はタイトルの起動のゲージと同じ: 低い「ブーン」の上で、カセット1本ごとにゲージ1つ、最後に「満タン」。
## - 棚の画面と一覧の取得は、押した時に今までどおり始まっている。届いたら arrive()（本当の1ページ目のカセットが飛んでくる）。
##   まだ届かない間は、街の明かりがまたたいて待つ。長く待つ時は「読み込み中...」を出し、低い音を消して棚の曲を先に始める。
##   取れなかった・1本も無い時は、カセット無しで明かりがつく。
## - クリック・決定・戻るで、すぐ棚へ進む。

## 棚の曲を始めてよい時（明かりがつく少し後。一覧がなかなか届かない時は「読み込み中...」の札と一緒に）
signal music_ready

const Transfer := preload("res://src/bossmaker/desktop/rbm_publish_transfer_fx.gd")
const GLOBE := preload("res://src/bossmaker/desktop/fx/rbm_arrival_globe.gdshader")
const OUTLINE := preload("res://src/bossmaker/desktop/fx/rbm_light_outline.gdshader")
const SKY := Color("0b1022")
const COLS := [Color("ffe38a"), Color("7fd8ff"), Color("8fe07a"), Color("ffffff"), Color("f39a6b")]
## 空が降りてくる・1つ目の光が飛ぶコマ（押してから 2 コマ後に始まる）
const T := 2.0
const G := T + 9.0
const STEP := 3.2
const FLY := 15.0
const BUILD := 10.0
## 最後の光が飛んでから明かりがつくまで
const LAST := 27.0
const TAIL := 16.0
const MUSIC := 14.0
## 待っている時間がこれより長くなったら「読み込み中...」の札を出す
const NOTICE := 96.0
const R := 230.0
const GLOBE_BOX := 488.0
## 地球の見えている所の高さ（上がりきった時でも、画面に入るのは上の 134 ドット）
const GLOBE_VIEW := 140
## 光が飛び立つ街（地球の中心からのドット）と、棚の場所ごとの飛ぶ順番
const CITY := [Vector2(-150, -160), Vector2(-86, -196), Vector2(-14, -205), Vector2(64, -188), Vector2(132, -172), Vector2(-118, -148), Vector2(-58, -168), Vector2(22, -160), Vector2(92, -150), Vector2(168, -138)]
const ORDER := [2, 0, 4, 7, 1, 3, 5, 9, 6, 8]
const HUM_DB := -9.0
const BAR := 18.0

var _rows: Control
var _shot: RBMScreenShot
## 飛んでくる物 [棚の場所, 絵の番号]（飛ぶ順）
var _flights: Array = []
var _arrived := false
var _wait := 0.0
var _clock := 0.0
var _lit := INF
var _music_sent := false
var _globe_view: SubViewport
var _globe_mat: ShaderMaterial
var _globe: TextureRect
var _front: Control
var _carts: Carts
var _hum: AudioStreamPlayer

## view = 棚の画面、rows = 棚に並んだカセットの入れ物、shot = 押した時のホームの写し
static func play(view: Control, rows: Control, shot: RBMScreenShot) -> RBMWorldArrivalFx:
	var fx := RBMWorldArrivalFx.new()
	fx._rows = rows
	fx._shot = shot
	fx.length = INF
	fx.start(view)
	return fx

static func shaders() -> Array:
	return [GLOBE, OUTLINE]

## 一覧が届いた（cards = 1ページ目に並んだカセット。空なら、何も飛んでこないで明かりがつく）。
func arrive(cards: Array) -> void:
	if _arrived or not _playing:
		return
	_arrived = true
	_wait = maxf(0.0, frame - G)
	var by_slot := {}
	for i in mini(cards.size(), 10):
		by_slot[(cards[i] as RBMOnlineBossCard).shelf_slot()] = i
	for s: int in ORDER:
		if by_slot.has(s):
			_flights.append([s, by_slot[s]])
	_lit = G + (floorf((_flights.size() - 1) * STEP) + LAST if not _flights.is_empty() else 4.0)
	for j in _flights.size():
		add_cue(_wait + _start(j) + FLY + 2.0, "desk_gauge_step%d" % (int(_flights[j][0]) % 5))
	add_cue(_wait + _lit, "desk_gauge_complete")
	length = _wait + _lit + TAIL
	if not _flights.is_empty():
		_carts = Carts.new().build(cards.slice(0, 10).map(func(c: RBMOnlineBossCard) -> Array: return c.cassette_label()))
		add_child(_carts)

func _start(j: int) -> float:
	return G + floorf(j * STEP)

func _begin() -> void:
	_globe_view = SubViewport.new()
	_globe_view.size = Vector2i(int(GLOBE_BOX), GLOBE_VIEW)
	_globe_view.transparent_bg = true
	_globe_view.disable_3d = true
	_globe_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var r := ColorRect.new()
	r.size = Vector2(GLOBE_BOX, GLOBE_BOX)
	_globe_mat = ShaderMaterial.new()
	_globe_mat.shader = GLOBE
	_globe_mat.set_shader_parameter("gn", Transfer._globe_noise())
	r.material = _globe_mat
	_globe_view.add_child(r)
	add_child(_globe_view)
	_globe = TextureRect.new()
	_globe.texture = _globe_view.get_texture()
	_globe.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_globe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_globe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_globe.size = Vector2(_globe_view.size) * K
	add_child(_globe)
	_front = Control.new()
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	add_child(_front)
	_hum = AudioStreamPlayer.new()
	if AudioServer.get_bus_index(RBMGameSettings.SE_BUS) >= 0:
		_hum.bus = RBMGameSettings.SE_BUS
	var loop := (load(AudioNode.Catalog.FILES["desk_gauge_hum"]) as AudioStreamWAV).duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_begin = 0
	loop.loop_end = 9600
	_hum.stream = loop
	_hum.volume_db = -80.0
	add_child(_hum)

func _step(f: float) -> void:
	if not _arrived:
		_wait = maxf(0.0, f - G)
	_clock = f - _wait
	var shown := _clock >= _lit + 6.0
	fade(_rows, 1.0 if shown else 0.0)
	# 明かりがついた後は、値札の付いた本物が地球より手前
	if is_instance_valid(_rows):
		_rows.z_index = 1 if shown else 0
	_globe_mat.set_shader_parameter("rot", 1.103 + _turn() * 0.0035)
	var m := center(_clock)
	_globe.visible = f >= T and m.y - R < 370.0
	_globe.position = (m - Vector2.ONE * GLOBE_BOX / 2.0).round() * K
	_front.queue_redraw()
	if f >= T:
		if not _hum.playing:
			_hum.play()
		var level := p(f, T, T + 27.0) * (1.0 - p(_clock, _lit, _lit + 15.0))
		# 長く待つ間は消えていて、一覧が届くと戻る
		level *= 1.0 - p(_wait, NOTICE, NOTICE + 30.0) * (1.0 - p(_clock, G, G + 10.0))
		_hum.volume_db = HUM_DB + linear_to_db(maxf(level, 0.0001))
	if not _music_sent and (_clock >= _lit + MUSIC or _wait > NOTICE):
		_music_sent = true
		music_ready.emit()

func _restore() -> void:
	super()
	if is_instance_valid(_rows):
		_rows.z_index = 0

## 途中で終わった時は、低い音をぷつっと切らずに消す
func _end() -> void:
	if is_instance_valid(_hum) and _hum.playing:
		remove_child(_hum)
		get_parent().add_child(_hum)
		var t := _hum.create_tween()
		t.tween_property(_hum, "volume_db", -60.0, 0.08)
		t.tween_callback(_hum.queue_free)

## 地球の中心（ドット）。上がってきて、明かりがつくと沈む
func center(t: float) -> Vector2:
	var up := ou(p(t, T - 1.0, T + 13.0))
	var down := ii(p(t, _lit - 3.0, _lit + 13.0)) if _arrived else 0.0
	return Vector2(320.0, 620.0 - 150.0 * up + 170.0 * down)

## 地球の回り（通信を待っている間は、ゆっくり回って止まる）
func _turn() -> float:
	return _clock + minf(_wait * 0.25, 40.0)

func city(i: int, t: float) -> Vector2:
	return center(t) + CITY[i] + Vector2(-(_turn() - T - 30.0) * 0.45, 0.0)

func _paint(f: float) -> void:
	if f < T + 8.0:
		_shot.draw_part(self, Rect2(0, 0, 640, 360), 0, 0)
		if f >= T:
			draw_texture_rect(veil(int((floorf(f - T) + 1.0) * 2.0)), Rect2(0, 0, 640 * K, 360 * K), true, SKY)
		return
	# 店の明かりがつくまでは夜空。つき始めると、奥の棚が暗い所から見えてくる
	var on := p(_clock, _lit, _lit + 12.0)
	var a := minf(1.0, on * 2.2)
	var cover := 1.0 - on * a
	var top := 0.0 if _clock < _lit else BAR
	if cover > 0.0:
		var c := SKY * ((1.0 - a) / cover)
		box(self, 0, top, 640, 360 - top, Color(c.r, c.g, c.b, cover))
	if a < 1.0:
		for i in 70:
			var x := floorf(rnd(i, 1) * 640.0)
			var y := 20.0 + floorf(rnd(i, 2) * 300.0)
			var twinkle := 0.35 + 0.65 * absf(sin(f * 0.10 + i * 1.7))
			box(self, x, y, 1, 1, Color(0.8, 0.88, 1.0, twinkle * (0.9 if i % 5 == 0 else 0.5) * (1.0 - a)))

func _draw_front() -> void:
	if not _playing:
		return
	var c := _front
	var t := _clock
	if frame >= T + 8.0 and t < _lit + TAIL:
		_draw_cities(c, t)
	if _arrived and _carts != null and t < _lit + TAIL:
		for j in _flights.size():
			_draw_flight(c, j, t)
	# 上の帯は、明かりがつくまでホームのまま
	if t < _lit and frame >= T + 8.0:
		_shot.draw_part(c, Rect2(0, 0, 640, BAR), 0, 0)
	if not _arrived and _wait > NOTICE:
		notice(c, tr("読み込み中..."))

func _draw_cities(c: Control, t: float) -> void:
	# 棚に無い場所の街は、光らせたままにして飛ばさない
	var starts := {}
	for j in _flights.size():
		starts[_flights[j][0]] = _start(j)
	var beat := int(frame / 3.0)
	for i in 10:
		if t < T + 5.0 + i % 4:
			continue
		var s: float = starts.get(i, INF)
		var a := city(i, t)
		var blink := t < s and (beat + i) % 2 == 0
		box(c, a.x - 3, a.y, 7, 1, Color(1, 0.85, 0.45, 0.55))
		box(c, a.x, a.y - 3, 1, 7, Color(1, 0.85, 0.45, 0.55))
		box(c, a.x - 1, a.y - 1, 3, 3, Color("ffc94a") if blink else Color("fff3c4"))
		if t >= s - 3.0 and t < s + 9.0:
			var q := t - s + 3.0
			var ring := 3.0 + q * 1.3
			for e in 14:
				var g := TAU * e / 14.0
				box(c, a.x + cos(g) * ring * 1.3, a.y + sin(g) * ring * 0.62, 1, 1, Color(1, 0.95, 0.75, 1.0 - q / 12.0))

func _draw_flight(c: Control, j: int, clock: float) -> void:
	var i: int = _flights[j][0]
	var t := clock - _start(j)
	if t < 0.0:
		return
	var at := Vector2(10 + 126 * (i % 5), 86 + 134 * (i / 5))
	var target := at + Vector2(57, 52)
	var col: Color = COLS[i % 5]
	var a := city(i, clock)
	var b := Vector2(lerpf(a.x, target.x, 0.32), minf(a.y, target.y) - 60.0)
	# 通り道の細い光と、尾を引くデータの粒（公開の演出と同じ5色）
	for k in 30:
		var u := k / 30.0
		if u > t / FLY or u < (t - 17.0) / FLY:
			continue
		var q := a.lerp(b, u).lerp(b.lerp(target, u), u)
		box(c, q.x, q.y, 1, 1, Color(col, 0.45))
	for k in 20:
		var u := (t - k * 0.48) / FLY
		if u < 0.0 or u > 1.0:
			continue
		var q := a.lerp(b, u).lerp(b.lerp(target, u), u)
		var w := (rnd(i * 41 + k, 3) - 0.5) * 9.0 * sin(PI * u)
		var z := 4.0 if k == 0 else (3.0 if k % 3 != 0 else 2.0)
		if k == 0:
			box(c, q.x - 4, q.y - 2, 9, 4, Color(col, 0.40))
			box(c, q.x - 2, q.y - 4, 4, 9, Color(col, 0.40))
		box(c, q.x + w - z / 2.0, q.y - w * 0.4 - z / 2.0, z, z, Color.WHITE if k == 0 else COLS[(k + i) % 5])
	# 線だけの姿 → 下から1段ずつ本物になる
	var e := t - FLY + 1.0
	if e < 0.0:
		return
	var src := _carts.region(int(_flights[j][1]))
	var size_dots := src.size
	var done := clampf(e / BUILD, 0.0, 1.0)
	var cut := roundf(size_dots.y * (1.0 - done))
	if done < 1.0:
		_carts.draw(c, true, Rect2(src.position, Vector2(size_dots.x, cut)), at)
		for k in 10:
			box(c, at.x + rnd(i * 31 + k, int(e)) * size_dots.x, at.y + cut - rnd(i * 17 + k, int(e) + 9) * 12.0, 1, 2, col)
	if clock < _lit + 6.0:
		_carts.draw(c, false, Rect2(src.position + Vector2(0, cut), Vector2(size_dots.x, size_dots.y - cut)), at + Vector2(0, cut))
	if done < 1.0:
		box(c, at.x - 2, at.y + cut - 1, size_dots.x + 4, 2, Color.WHITE)
		box(c, at.x - 2, at.y + cut + 1, size_dots.x + 4, 2, Color(col, 0.55))

# --- 部品 -----------------------------------------------------------------------
## 4×4 の網目（k = 0〜16 で濃くなる）。1ドットは K px
static var _veils := {}
static func veil(k: int) -> Texture2D:
	k = clampi(k, 0, 16)
	if not _veils.has(k):
		const B4 := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
		var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		for i in 16:
			if B4[i] < k:
				im.set_pixel(i % 4, i / 4, Color.WHITE)
		im.resize(4 * int(K), 4 * int(K), Image.INTERPOLATE_NEAREST)
		_veils[k] = ImageTexture.create_from_image(im)
	return _veils[k]

## 飛んでくるカセットの絵（本物の姿と、光の線だけの姿）。棚のカセットと同じ RBMCassette を1回だけ写す。
class Carts:
	extends SubViewport
	const COLUMNS := 5
	var _cell := Vector2.ZERO
	var _plain: SubViewport
	## list = [[ボスの絵の ID, 名前, モード], …]
	func build(list: Array) -> Carts:
		_plain = SubViewport.new()
		for i in list.size():
			var cart := RBMCassette.new().setup(list[i][0], list[i][1], list[i][2], 50)
			cart.show_shadow = false
			if i == 0:
				_cell = cart.cart_texture().get_size()
			cart.position = Vector2(i % COLUMNS, i / COLUMNS) * _cell * RBMDesktop.K
			_plain.add_child(cart)
		var dots := Vector2(_cell.x * mini(COLUMNS, list.size()), _cell.y * ceili(list.size() / float(COLUMNS)))
		for v: SubViewport in [_plain, self]:
			v.size = Vector2i(dots * (RBMDesktop.K if v == _plain else 1.0))
			v.transparent_bg = true
			v.disable_3d = true
			v.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
			v.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(_plain)
		var line := TextureRect.new()
		line.texture = _plain.get_texture()
		line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		line.size = dots
		var m := ShaderMaterial.new()
		m.shader = OUTLINE
		m.set_shader_parameter("dots", dots)
		m.set_shader_parameter("cell", _cell)
		line.material = m
		add_child(line)
		return self
	## i 番目のカセットの四角（ドット）
	func region(i: int) -> Rect2:
		return Rect2(Vector2(i % COLUMNS, i / COLUMNS) * _cell, _cell)
	func draw(c: CanvasItem, light: bool, src: Rect2, at: Vector2) -> void:
		if not src.has_area():
			return
		var k: float = 1.0 if light else RBMDesktop.K
		c.draw_texture_rect_region(get_texture() if light else _plain.get_texture(), Rect2(at.round() * RBMDesktop.K, src.size * RBMDesktop.K), Rect2(src.position * k, src.size * k))
