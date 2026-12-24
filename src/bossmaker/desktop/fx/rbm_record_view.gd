class_name RBMRecordView
extends Control
## BGM を聴くページの絵の欄（承認済みの 9 の後半）: 曲を選ぶと木の台が出て、レコードが置かれ、針が下りてから曲が始まる（約0.8秒）。
## - 絵の欄（帯の下、276×116 ドット）の上に重ねる。座標は試作の欄（277×118）から1ドットずつ引いた物。
## - メニューの曲は音符のラベル。ボスの曲は、ボスの顔のラベルと、横に立てたジャケット（戦闘の背景とボスの絵）。
## - 別の曲を選んだ時は、前のレコードを戻してから次を置く。一時停止は回るのを止めるだけ。
## - 曲を鳴らすのは呼び出し側（music_time で曲を始める）。表示だけの部品。

signal music_time

const K := RBMDesktop.K
const Fx := preload("res://src/bossmaker/desktop/fx/rbm_desk_fx.gd")
const SHADER := preload("res://src/bossmaker/desktop/fx/rbm_record.gdshader")
const DECK := preload("res://assets_bossmaker/ui/desk/record_deck.png")
const SHADOW := preload("res://assets_bossmaker/ui/desk/record_shadow.png")
const AudioNode := preload("res://src/bossmaker/rbm_audio.gd")
## 置き終わる・針が下りる・曲が始まるコマ
const SET := 14.0
const NEEDLE := 34.0
const MUSIC := 48.0
## 前のレコードを戻す長さ
const RETURN := 10.0
## 台（試作の 22,4）と、皿の真ん中（112,60）・腕の根元（226,24）。1ドットずつ引く
const DECK_AT := Vector2(21, 3)
const CENTER := Vector2(111, 59)
const PIVOT := Vector2(225, 23)
const REST := 1.6057 # 92°
const PLAY := 2.3387 # 134°
## ボスの曲: 台を左へ寄せて、右にジャケットを立てる
const BOSS_SHIFT := -55.0
const BOSS_DECK_END := 192.0
const JACKET := Rect2(192, 5, 78, 106)

var active := false
var paused := false
## 音を鳴らす画面（RBMAudio の持ち主）
var audio_owner: Node
var _t := 0.0
var _swap := false
var _started := false
var _spin := 0.0
var _speed := 0.0
var _boss := ""
var _next: Dictionary = {}
var _fired := 0
var _jacket: Control
var _deck: Control
var _shadow: Control
var _record: ColorRect
var _arm: Control
var _label_view: SubViewport
var _label: Control
var _face: Texture2D
var _picture: Dictionary = {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	visible = false
	set_process(false)

func _ready() -> void:
	_label_view = SubViewport.new()
	_label_view.size = Vector2i(42, 42)
	_label_view.disable_3d = true
	_label_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_label_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_label = Control.new()
	_label.size = Vector2(42, 42)
	_label.draw.connect(_draw_label)
	_label_view.add_child(_label)
	add_child(_label_view)
	_deck = _layer(_draw_deck)
	_shadow = _layer(_draw_shadow)
	_record = ColorRect.new()
	_record.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_record.size = Vector2(106, 106) * K
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("label", _label_view.get_texture())
	_record.material = m
	add_child(_record)
	_jacket = _layer(_draw_jacket)
	_arm = _layer(_draw_arm)

func _layer(paint: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(paint)
	add_child(c)
	return c

## 曲を選んだ時。boss = ボスの曲の絵の ID（RBMBgmCatalog の asset。メニューの曲は空）。
func play(boss: String) -> void:
	_swap = active
	_next = {"boss": boss}
	active = true
	paused = false
	visible = true
	_started = false
	_fired = 0
	_t = 0.0
	if not _swap:
		_load(boss)
		_spin = 0.0
		_speed = 0.0
	set_process(true)
	RBMDeskFx.hush_cursor(self)
	_sound("desk_record_out")
	_refresh()

## もう流れている曲の絵を、動きなしで出す（画面を作り直した時）。
func resume(boss: String, is_paused: bool) -> void:
	_swap = false
	active = true
	paused = is_paused
	visible = true
	_started = true
	_fired = 2
	_t = NEEDLE + 60.0
	_speed = 0.0 if is_paused else 1.0
	_load(boss)
	set_process(true)
	_refresh()

## ページを閉じた・止めた時（すぐ片付ける）。
func clear() -> void:
	active = false
	visible = false
	set_process(false)

## 針が下りたか（音の棒を動かし始める合図）
func needle_down() -> bool:
	return active and _clock() >= NEEDLE + 4.0

func _load(boss: String) -> void:
	_boss = boss
	_face = null
	_picture = {}
	if boss != "":
		var base := boss.trim_suffix(RBMAvatar.AWAKENED_SUFFIX)
		_face = RBMAvatar.texture(boss if RBMAvatar.is_known(boss) else base)
		var art := RBMCassette.CART_DIR + "boss/boss_%s%s.png" % [base, "_aw" if boss != base else ""]
		if not ResourceLoader.exists(art):
			art = RBMCassette.CART_DIR + "boss/boss_%s.png" % base
		var bg := RBMBattleBackgrounds.path_for(base, "day")
		_picture = {"id": base, "art": load(art) as Texture2D if ResourceLoader.exists(art) else null,
			"bg": load(bg) as Texture2D if ResourceLoader.exists(bg) else null}
	_label.queue_redraw()
	_label_view.render_target_update_mode = SubViewport.UPDATE_ONCE

## 新しいレコードの時刻（前のレコードを戻す間は負）。
func _clock() -> float:
	return _t - (RETURN if _swap else 0.0)

func _process(delta: float) -> void:
	if not active:
		return
	var step := minf(delta, Fx.MAX_STEP) * Fx.FPS
	var before := _clock()
	_t += step
	var f := _clock()
	if _swap and before < 0.0 and f >= 0.0:
		_load(str(_next.boss))
		_spin = 0.0
		_speed = 0.0
	# 回る速さ: 置かれてから 24 コマかけて上がる。止めている間は落ちる
	var want := 0.0
	if f < 0.0:
		want = _speed
	elif f > SET and not paused:
		want = 1.0
	_speed = move_toward(_speed, want, step / 24.0)
	_spin = fmod(_spin + 0.055 * _speed * step, TAU)
	if _fired < 1 and f >= SET:
		_fired = 1
		_sound("desk_record_set")
	if _fired < 2 and f >= NEEDLE:
		_fired = 2
		_sound("desk_needle")
	if not _started and f >= MUSIC:
		_started = true
		music_time.emit()
	(_record.material as ShaderMaterial).set_shader_parameter("ang", _spin)
	if f < NEEDLE + 16.0 or int(before) / 60 != int(f) / 60:
		_refresh()

func _sound(key: String) -> void:
	if is_instance_valid(audio_owner):
		AudioNode.for_owner(audio_owner).play_sound(key, 0.0)

func _dx() -> float:
	return BOSS_SHIFT if _boss != "" else 0.0

## 台が下から上がってくる間のずれ（ドット）
func _rise() -> float:
	return 0.0 if _swap else roundf((1.0 - Fx.ou(Fx.p(_t, 0.0, 8.0))) * 120.0)

## レコードの場所と高さ {at, h}。まだ無ければ空
func _record_at() -> Dictionary:
	var f := _clock()
	var c := CENTER + Vector2(_dx(), _rise())
	var away := 329.0 + _dx()
	if f < 0.0:
		var k := Fx.p(_t, 3.0, RETURN)
		return {"at": Vector2(lerpf(c.x, away, k * k), c.y - 26.0 * Fx.ou(k)), "h": 26.0 * Fx.ou(k)}
	if f < 2.0:
		return {}
	var k := Fx.p(f, 2.0, SET)
	var h := 26.0 * (1.0 - k * k)
	return {"at": Vector2(lerpf(away, c.x, Fx.ou(k)), c.y - h), "h": h}

func _refresh() -> void:
	var r := _record_at()
	_record.visible = not r.is_empty()
	if not r.is_empty():
		_record.position = ((r.at as Vector2) - Vector2(53, 53)).round() * K
	for c: Control in [_deck, _shadow, _jacket, _arm]:
		c.queue_redraw()

func _draw_deck() -> void:
	var y := _rise()
	var w := DECK.get_width()
	if _boss == "":
		Fx.put(_deck, DECK, DECK_AT.x, DECK_AT.y + y)
		return
	var x := DECK_AT.x + BOSS_SHIFT
	Fx.part(_deck, DECK, Rect2(0, 0, BOSS_DECK_END - x, DECK.get_height()), x, DECK_AT.y + y)
	Fx.part(_deck, DECK, Rect2(w - 2, 0, 2, DECK.get_height()), BOSS_DECK_END - 2.0, DECK_AT.y + y)

func _draw_shadow() -> void:
	var r := _record_at()
	if r.is_empty() or r.h <= 0.5:
		return
	var c := CENTER + Vector2(_dx(), _rise())
	Fx.put(_shadow, SHADOW, (r.at as Vector2).x + 6.0 + r.h * 0.3 - 52.0, c.y + 5.0 - 52.0, Color(0, 0, 0, 0.34))

## ジャケット: 台の後ろに立っている（左は台に隠れる）。戻す・出すレコードはこの中を通る。
func _draw_jacket() -> void:
	if _boss == "" or _picture.is_empty():
		return
	var c := _jacket
	var r := JACKET
	r.position.y += _rise()
	Fx.box(c, r.position.x, r.position.y + 3, r.size.x + 3, r.size.y, Color(0, 0, 0, 0.28))
	Fx.box(c, r.position.x, r.position.y, r.size.x, r.size.y, Color("efe5cc"))
	Fx.box(c, r.position.x, r.position.y, r.size.x, 1, Color("fffaf0"))
	Fx.box(c, r.end.x - 1, r.position.y, 1, r.size.y, Color("b7a884"))
	Fx.box(c, r.position.x, r.end.y - 1, r.size.x, 1, Color("b7a884"))
	var v := Rect2(r.position.x, r.position.y + 4, r.size.x - 4, r.size.y - 8)
	var bg: Texture2D = _picture.bg
	if bg != null:
		var s := bg.get_width() / 640.0
		c.draw_texture_rect_region(bg, Rect2(v.position * K, v.size * K), Rect2(Vector2(282, 84) * s, v.size * s))
	else:
		Fx.box(c, v.position.x, v.position.y, v.size.x, v.size.y, Color("3a3f6a"))
	var art: Texture2D = _picture.art
	if art != null:
		var k := 0.5 if _picture.id == "plush" else 1.0
		var size_dots := art.get_size() * k
		Fx.box(c, v.position.x + 12, v.end.y - 10, v.size.x - 24, 4, Color(0, 0, 0, 0.30))
		var dest := Rect2(v.position.x + (v.size.x - size_dots.x) / 2.0, v.end.y - 7 - size_dots.y, size_dots.x, size_dots.y)
		dest.position = dest.position.round()
		var cut := dest.intersection(v)
		if cut.size.x > 0.0 and cut.size.y > 0.0:
			c.draw_texture_rect_region(art, Rect2(cut.position * K, cut.size * K), Rect2((cut.position - dest.position) / k, cut.size / k))
	# 台の影
	Fx.box(c, r.position.x, r.position.y, 3, r.size.y, Color(0, 0, 0, 0.35))

func _draw_arm() -> void:
	var f := _clock()
	var piv := PIVOT + Vector2(_dx(), _rise())
	var ang := REST
	var lift := 0.0
	if f < 0.0:
		var k := Fx.sm(Fx.p(_t, 1.0, 9.0))
		ang = lerpf(PLAY, REST, k)
		lift = 7.0 * Fx.p(_t, 0.0, 3.0) * (1.0 - Fx.p(_t, 8.0, RETURN))
	else:
		ang = lerpf(REST, PLAY, Fx.io(Fx.p(f, 16.0, NEEDLE - 5.0))) + minf(maxf(0.0, f - NEEDLE) * 0.00035, 0.16)
		if f >= 16.0:
			lift = 7.0 * (f - 16.0) / 3.0 if f < 19.0 else 7.0 * (1.0 - Fx.iq(Fx.p(f, NEEDLE - 5.0, NEEDLE)))
	var tip := piv + Vector2(cos(ang), sin(ang)) * 82.0
	var mid := piv + Vector2(cos(ang - 0.10), sin(ang - 0.10)) * 56.0
	var s := Vector2(2 + lift * 0.6, 3 + lift)
	var c := _arm
	Fx.line(c, piv + s, mid + s, 3, Color(0, 0, 0, 0.35))
	Fx.line(c, mid + s, tip + s, 3, Color(0, 0, 0, 0.35))
	Fx.disc(c, piv + Vector2(1, 2), 12, Color(0, 0, 0, 0.4))
	Fx.disc(c, piv, 11, Color("3a3d45"))
	Fx.disc(c, piv, 9, Color("8d929c"))
	Fx.disc(c, piv - Vector2(1, 1), 5, Color("d7dbe1"))
	var u := Vector2(0, -lift * 0.35)
	Fx.line(c, piv + u, mid + u, 4, Color("23252b"))
	Fx.line(c, mid + u, tip + u, 4, Color("23252b"))
	Fx.line(c, piv + u, mid + u, 2, Color("e3e6ea"))
	Fx.line(c, mid + u, tip + u, 2, Color("c4c9d1"))
	var d := (tip - mid).normalized()
	Fx.line(c, tip + u - d * 4.0, tip + u + d * 6.0, 8, Color("1b1c20"))
	Fx.line(c, tip + u - d * 3.0, tip + u + d * 5.0, 6, Color("c8413a"))
	if f >= NEEDLE and f < NEEDLE + 14.0:
		var q := f - NEEDLE
		for i in 20:
			var g := TAU * i / 20.0
			Fx.box(c, tip.x + cos(g) * (4 + q * 1.3), tip.y + sin(g) * (4 + q * 1.3), 1, 1, Color(1, 0.92, 0.6, 1.0 - q / 14.0))

## 真ん中のラベル（42×42）: メニューの曲は赤い紙に音符、ボスの曲は顔。
func _draw_label() -> void:
	var c := _label
	if _face != null:
		c.draw_rect(Rect2(0, 0, 42, 42), Color("2b2724"))
		RBMAccountPage.draw_face(c, _face, Rect2(0, 0, 42, 42))
		return
	c.draw_rect(Rect2(0, 0, 42, 42), Color("b7362c"))
	c.draw_rect(Rect2(0, 20, 42, 2), Color("d9604f"))
	for q: Array in [[14, 8, 2, 13], [25, 6, 2, 13], [14, 8, 13, 3]]:
		c.draw_rect(Rect2(q[0], q[1], q[2], q[3]), Color("fff3d8"))
	for q: Array in [[12, 20], [23, 18]]:
		c.draw_rect(Rect2(q[0] - 1, q[1], 5, 4), Color("fff3d8"))
		c.draw_rect(Rect2(q[0], q[1] - 1, 4, 5), Color("fff3d8"))
	for i in 5:
		c.draw_rect(Rect2(9 + i * 5, 31, 3, 1), Color("f3c9b8"))
