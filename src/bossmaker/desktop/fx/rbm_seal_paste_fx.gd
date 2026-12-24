class_name RBMSealPasteFx
extends RBMDeskFx
## ボスの外見のシールを選んだ時（承認された動画 04）: シールが台紙からはがれて大きくなりながら飛び、カセットのラベルの左の端から
## 右へ「ぺたっ」と貼られる。貼れたらカセットが少しはずみ、光がラベルを走る（約0.7秒）。
## 外見は、押した時にもう決まっている。貼れるまでの間だけ、前のラベルと右の紙の写しを上に重ねておく。
## 動いている間に次のシールなどを押したら、すぐ貼り終えて、その操作はそのまま届く。

const T := 2.0
const HIT := T + 14.0
const FLAT := HIT + 8.0
const RIM := Vector2(2, 2)
const RIM_COLOR := Color("fbf6ea")
const SPARK := Color("ffe38a")

var _cassette: RBMCassette
var _shot: RBMScreenShot
var _from := Vector2.ZERO
var _covers: Array = []
var _seal: RBMDotSprite
var _art: Art
## 前のラベルの写しより上に描く所（貼られていくシール・光・はじける点）
var _ink: Control
var _scroll: ScrollContainer

## cassette = 左の作っているカセット（もう新しいラベル）、shot = 押す前の画面、sheet = 右の紙（シールの一覧）、from = 押したシールの中心（ドット）
static func play(host: Control, cassette: RBMCassette, shot: RBMScreenShot, sheet: Control, from: Vector2) -> RBMSealPasteFx:
	var fx := RBMSealPasteFx.new()
	fx.blocks_input = false
	fx._cassette = cassette
	fx._shot = shot
	fx._from = from
	fx._covers = [sheet]
	fx.length = FLAT + 17.0
	fx.cues = [[T, "desk_peel"], [HIT, "desk_stick"], [FLAT + 1.0, "desk_shine"]]
	fx.start(host)
	return fx

func _begin() -> void:
	var sheet: Control = _covers[0]
	var paper := sheet.get_global_rect()
	_covers = [_shot.piece(Rect2(paper.position / K, paper.size / K)), _shot.piece(Rect2(_label_at(), _label_size()))]
	for cover in _covers:
		add_child(cover)
		cover.move(Vector2.ZERO)
	_art = Art.new().build(_cassette)
	add_child(_art)
	_seal = RBMDotSprite.new(_art.get_texture(), K)
	add_child(_seal)
	_ink = Control.new()
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.draw.connect(_draw_ink)
	add_child(_ink)
	_scroll = _cassette.get_parent().get_parent() as ScrollContainer
	if _scroll != null:
		_scroll.clip_contents = false  # はずむカセットの上が切れないように

## ラベルの左上と大きさ（ドット）
func _label_at() -> Vector2:
	var r: Array = RBMCassette.LABEL_RECTS[75]
	return _cassette.get_global_rect().position / K + Vector2(r[0], r[1])
func _label_size() -> Vector2:
	var r: Array = RBMCassette.LABEL_RECTS[75]
	return Vector2(r[2], r[3])

func _step(f: float) -> void:
	if not is_instance_valid(_cassette) or not _cassette.is_visible_in_tree():
		stop()
		return
	_ink.queue_redraw()
	for cover in _covers:
		cover.visible = f < FLAT
	_seal.visible = f >= T and f < HIT
	if _seal.visible:
		var k := p(f, T, HIT)
		var to := _label_at() + _label_size() / 2.0 + Vector2(-2, -3)
		var at := _from.lerp(to, io(k)) - Vector2(0, sin(k * PI) * 34.0)
		var zoom := lerpf(0.36, 1.10, ou(k)) if k < 0.7 else lerpf(1.10, 1.0, sm(p(k, 0.7, 1.0)))
		var h := 5.0 + sin(k * PI) * 16.0
		_seal.shadow_offset = Vector2(h * 0.7, h)
		_seal.shadow_alpha = 0.26
		_seal.place(at, deg_to_rad(sin(k * PI) * 13.0), Vector2.ONE * zoom)
	if f >= FLAT:
		shift(_cassette, Vector2(0, -[2.0, 3.0, 2.0, 1.0, 0.0][clampi(int(f - FLAT), 0, 4)]))

func _restore() -> void:
	super()
	if is_instance_valid(_scroll):
		_scroll.clip_contents = true

func _draw_ink() -> void:
	var f := frame
	if f < HIT or not is_instance_valid(_cassette):
		return
	var at := _label_at()
	var area := _label_size()
	if f < FLAT:
		var front := lerpf(-20.0, 128.0, sm(p(f, HIT - 1.0, FLAT)))
		_strips(at - RIM, front, true)
		_strips(at - RIM, front, false)
		# 押さえている指の跡（光の帯）
		if front > 0.0:
			for x in 7:
				box(_ink, at.x - RIM.x + front - x, at.y, 1, area.y, Color(1, 1, 1, 0.30 * (1.0 - x / 7.0)))
		return
	if f >= FLAT + 1.0:
		shine(_ink, Rect2(at, area), p(f, FLAT + 1.0, FLAT + 16.0))
	if f < FLAT + 8.0:
		var q := floorf(f - FLAT)
		var m := at + area / 2.0
		var z := 3.0 if q < 4.0 else 2.0
		for i in 14:
			var g := TAU * (i + 0.3) / 14.0
			var r := 80.0 + q * 3.4
			box(_ink, m.x + cos(g) * r * 1.10, m.y + sin(g) * r * 0.98, z, z, SPARK)

## 縦の細い帯ごとに浮かせて描く（front より右は、まだ浮いている）
func _strips(o: Vector2, front: float, shadow: bool) -> void:
	const HIGH := 11.0
	var t := _art.get_texture()
	var h := _label_size().y + RIM.y * 2.0
	for x in int(_label_size().x + RIM.x * 2.0):
		var k := clampf((x - front) / 60.0, 0.0, 1.6)
		var up := HIGH * k * k
		if shadow:
			var next := clampf((x + 1 - front) / 60.0, 0.0, 1.6)
			var a := roundf(x + up * 0.55)
			var b := roundf(x + 1 + HIGH * next * next * 0.55)
			if up > 0.5 and b > a:
				box(_ink, o.x + a, o.y + up * 0.75 + 2, b - a, h, Color(0, 0, 0, 0.26))
		else:
			var lit := 1.0 + clampf(up * 0.018, 0.0, 0.30)
			_ink.draw_texture_rect_region(t, Rect2(roundf(o.x + x - up * 0.25) * K, roundf(o.y - up * 0.55) * K, K, h * K), Rect2(x * K, 0, K, h * K), Color(lit, lit, lit))

## シールの絵（新しいラベルに、白いふちを付けた物）
class Art:
	extends SubViewport
	func build(cassette: RBMCassette) -> Art:
		var r: Array = RBMCassette.LABEL_RECTS[75]
		var label := Vector2(r[2], r[3])
		var whole := label + RIM * 2.0
		size = Vector2i(whole * RBMDesktop.K)
		transparent_bg = true
		disable_3d = true
		canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		render_target_update_mode = SubViewport.UPDATE_ONCE
		var rim := Control.new()
		rim.draw.connect(func(): RBMDesktop.round_rect(rim, 0, 0, whole.x, whole.y, RIM_COLOR, 2))
		add_child(rim)
		var clip := Control.new()
		clip.clip_contents = true
		clip.position = RIM * RBMDesktop.K
		clip.size = label * RBMDesktop.K
		add_child(clip)
		var cart := RBMCassette.new().setup(cassette.boss_id, cassette.boss_name, cassette.mode, 75)
		cart.awakened = cassette.awakened
		cart.show_shadow = false
		cart.position = -Vector2(r[0], r[1]) * RBMDesktop.K
		clip.add_child(cart)
		return self
