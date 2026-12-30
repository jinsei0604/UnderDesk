class_name RBMBossStickerFx
extends RBMDeskFx
## ボスを完成させて保存し、図鑑のシールが1枚増えた時（2026-12-30 ユーザーの依頼「シールがとれる演出とはる演出」）:
## 台紙が出てきて、大きなシールがすみからはがれ、裏返りながら飛んで、開いたシール帳の枠へ左から右へ「ぺたっ」と貼られる（約2.7秒）。
## シールが増えたことは、保存した時にもう記録してある。ここは見せるだけ。クリック・決定・戻るで、すぐ終わる。

const PEEL := preload("res://src/bossmaker/desktop/fx/rbm_sticker_peel.gdshader")
const ZOOM := 2.0
## 台紙の真ん中と大きさ、はがす向き
const CARD_AT := Vector2(236, 196)
const CARD := Vector2(192, 188)
const DIRECTION := Vector2(0.94, -0.34)
## はがし始め・はがれた・貼り始め・貼り終わり・しまい始め（コマ）
const START := 26.0
const PEELED := 46.0
const HIT := 74.0
const FLAT := HIT + 9.0
const LEAVE := 146.0
const SPARK := Color("ffe38a")

var id := ""
var _shade := 0.0
var _album: Control
var _list: RBMBossBookArt.ListView
var _card: Control
var _peel: ColorRect
var _seal: RBMDotSprite
var _white: RBMDotSprite
var _art: SubViewport
var _ink: Control
var _slot := Vector2.ZERO

static func play(host: Control, appearance_id: String) -> RBMBossStickerFx:
	var fx := RBMBossStickerFx.new()
	fx.id = appearance_id
	fx.length = LEAVE + 16.0
	fx.cues = [[2.0, "desk_card_up"], [START, "desk_peel"], [PEELED - 4.0, "desk_shelf_up"], [HIT, "desk_stick"], [FLAT + 1.0, "desk_shine"], [LEAVE, "desk_paper_slide", -4.0]]
	fx.start(host)
	return fx

## 保存の画面を開いた時に、使うシェーダーを先に用意する
static func warm(host: Node) -> void:
	RBMDeskFx.warm_shaders(host, [PEEL, RBMDotSprite.SHADER])

func _begin() -> void:
	var all := RBMBossBookRecord.bosses()
	_slot = RBMBossBookArt.slot(all.find(id), all.size())
	_album = Control.new()
	_album.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_album.add_child(RBMBossBookArt.Album.new())
	_list = RBMBossBookArt.ListView.new()
	_list.waiting = id
	_list.setup(RBMBossBookRecord.opened())
	for s: Button in _list.stickers.values():
		s.focus_mode = Control.FOCUS_NONE
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_album.add_child(_list)
	add_child(_album)
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.draw.connect(_draw_card)
	add_child(_card)
	_art = SubViewport.new()
	_art.size = Vector2i(RBMBossBookArt.STICKER * K)
	_art.transparent_bg = true
	_art.disable_3d = true
	_art.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_art.render_target_update_mode = SubViewport.UPDATE_ONCE
	var face := Control.new()
	face.draw.connect(func(): RBMBossBookArt.draw_sticker(face, id, 0, 0, false))
	_art.add_child(face)
	add_child(_art)
	_peel = ColorRect.new()
	_peel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peel.size = Vector2(640, 360) * K
	var m := ShaderMaterial.new()
	m.shader = PEEL
	m.set_shader_parameter("art", _art.get_texture())
	m.set_shader_parameter("area", Vector2(640, 360))
	m.set_shader_parameter("size", RBMBossBookArt.STICKER * ZOOM)
	m.set_shader_parameter("n", DIRECTION.normalized())
	_peel.material = m
	add_child(_peel)
	_white = RBMDotSprite.new(_back_texture(), 1.0)
	_seal = RBMDotSprite.new(_art.get_texture(), K)
	add_child(_white)
	add_child(_seal)
	_ink = Control.new()
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.draw.connect(_draw_ink)
	add_child(_ink)

static func _back_texture() -> Texture2D:
	var p := RBMDesktop.Pix.new(int(RBMBossBookArt.STICKER.x), int(RBMBossBookArt.STICKER.y))
	p.rb(0, 0, int(RBMBossBookArt.STICKER.x), int(RBMBossBookArt.STICKER.y), Color(0.985, 0.975, 0.95), 2)
	return ImageTexture.create_from_image(p.img)

## 台紙の上のシールの左上（拡大した大きさ）
func _seal_corner(lift: float) -> Vector2:
	return (CARD_AT - RBMBossBookArt.STICKER * ZOOM / 2.0 + Vector2(0, 8.0 + lift)).round()

func _step(f: float) -> void:
	_shade = minf(p(f, 0.0, 10.0), 1.0 - p(f, LEAVE + 2.0, LEAVE + 15.0))
	# 台紙: 下から出てきて、シールがはがれたら下へ落ちる
	var rise := (1.0 - ou4(p(f, 2.0, 18.0))) * 300.0
	var drop := iq(p(f, PEELED, PEELED + 16.0)) * 320.0
	_card.position = Vector2(0, roundf(rise + drop) * K)
	_card.visible = f < PEELED + 16.0
	# 帳面: 下から出てきて、最後に下へしまわれる
	var up := (1.0 - ou4(p(f, PEELED - 6.0, PEELED + 14.0))) * 330.0
	var bounce_y: float = [0.0, 2.0, 3.0, 2.0, 1.0, 0.0][clampi(int(f - FLAT), 0, 5)] if f >= FLAT else 0.0
	_album.visible = f >= PEELED - 6.0
	_album.position = Vector2(0, roundf(up + bounce_y + iq(p(f, LEAVE, LEAVE + 14.0)) * 340.0) * K)
	if f >= FLAT and _list.waiting != "":
		_list.waiting = ""
	# はがす
	var n := DIRECTION.normalized()
	var corner := _seal_corner(rise)
	var whole := RBMBossBookArt.STICKER * ZOOM
	var near := (corner + Vector2(0, whole.y)).dot(n)
	var far := (corner + Vector2(whole.x, 0)).dot(n)
	_peel.visible = f < PEELED
	if _peel.visible:
		var k := p(f, START, PEELED)
		# すみが少しめくれて止まり、そこから一気に
		var d := lerpf(near - 2.0, far, lerpf(0.0, 0.16, ou(p(k, 0.0, 0.3))) if k < 0.4 else lerpf(0.16, 1.0, iq(p(k, 0.4, 1.0))))
		(_peel.material as ShaderMaterial).set_shader_parameter("at", corner)
		(_peel.material as ShaderMaterial).set_shader_parameter("d", d if f >= START else -9999.0)
	# 飛ぶ: 白い裏から表へ返りながら、枠の上へ
	var k := p(f, PEELED, HIT)
	var middle := corner + whole / 2.0
	var from := middle + 2.0 * (far - middle.dot(n)) * n
	var to := _slot + RBMBossBookArt.STICKER / 2.0 + Vector2(-1, -5)
	var turn := cos(sm(p(k, 0.08, 0.62)) * PI)
	var flying := f >= PEELED and f < HIT
	_white.visible = flying and turn > 0.0
	_seal.visible = flying and turn <= 0.0
	if flying:
		var at := from.lerp(to, io(k)) - Vector2(0, sin(k * PI) * 26.0)
		var zoom := lerpf(ZOOM, 1.12, sm(p(k, 0.1, 0.9))) - 0.12 * iq(p(k, 0.9, 1.0))
		var angle := lerpf(2.0 * n.angle(), 0.0, ou(p(k, 0.0, 0.75)))
		var h := 4.0 + sin(k * PI) * 18.0
		var one := _white if _white.visible else _seal
		one.shadow_offset = Vector2(h * 0.6, h)
		one.shadow_alpha = 0.26
		one.place(at, angle, Vector2(maxf(0.06, absf(turn)) * zoom, zoom))
	_ink.queue_redraw()

func _paint(_f: float) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(8 / 255.0, 18 / 255.0, 15 / 255.0, 0.86 * _shade))

func _draw_card() -> void:
	var o := (CARD_AT - CARD / 2.0).round()
	RBMDesktop.round_rect(_card, o.x + 4, o.y + 6, CARD.x, CARD.y, Color(0, 0, 0, 0.35), 2)
	RBMDesktop.round_rect(_card, o.x, o.y, CARD.x, CARD.y, Color("dfe8ec"), 2)
	for i in range(0, int(CARD.y), 8):
		RBMDesktop.rect(_card, o.x + 2, o.y + i, CARD.x - 4, 3, Color("d3dfe5"))
	RBMDesktop.rect(_card, o.x + 2, o.y + 1, CARD.x - 4, 1, Color.WHITE)
	RBMDesktop.rect(_card, o.x + 6, o.y + 8, CARD.x - 12, 18, Color("3f7d5a"))
	RBMDesktop.draw_text(_card, o.x + 6, o.y + 11, tr("ボス図鑑"), 12, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, CARD.x - 12)
	# はがした跡
	var at := _seal_corner(0.0)
	var whole := RBMBossBookArt.STICKER * ZOOM
	RBMDesktop.round_rect(_card, at.x - 1, at.y - 1, whole.x + 2, whole.y + 2, Color("b9c8d0"), 3)
	RBMDesktop.round_rect(_card, at.x, at.y, whole.x, whole.y, Color("eef3f5"), 3)

func _draw_ink() -> void:
	var f := frame
	if f < HIT:
		return
	var area := RBMBossBookArt.STICKER
	if f < FLAT:
		var front := lerpf(-16.0, area.x + 14.0, sm(p(f, HIT - 1.0, FLAT)))
		_strips(_slot, front, true)
		_strips(_slot, front, false)
		for x in 6:
			if front - x > 0.0 and front - x < area.x:
				box(_ink, _slot.x + front - x, _slot.y, 1, area.y, Color(1, 1, 1, 0.34 * (1.0 - x / 6.0)))
		return
	var at := _slot + _album.position / K
	if f < FLAT + 18.0:
		shine(_ink, Rect2(at, area), p(f, FLAT + 1.0, FLAT + 17.0))
	if f < FLAT + 10.0:
		var q := floorf(f - FLAT)
		var m := at + area / 2.0
		var z := 3.0 if q < 5.0 else 2.0
		for i in 14:
			var g := TAU * (i + 0.3) / 14.0
			var r := 48.0 + q * 3.0
			box(_ink, m.x + cos(g) * r, m.y + sin(g) * r * 0.94, z, z, SPARK)
	var words := tr("図鑑に「%s」のシールが貼られました") % RBMCreatorAppearanceCatalog.display_name(id)
	var a := p(f, FLAT + 4.0, FLAT + 12.0) * (1.0 - p(f, LEAVE, LEAVE + 6.0))
	if a > 0.0:
		RBMDesktop.draw_text(_ink, 0, 337, words, 12, Color(1, 1, 1, a), true, HORIZONTAL_ALIGNMENT_CENTER, 640.0, Color(0, 0, 0, 0), 1, Color(0.08, 0.14, 0.11, a))

## 縦の細い帯ごとに浮かせて描く（front より右は、まだ浮いている）
func _strips(o: Vector2, front: float, shadow: bool) -> void:
	var t := _art.get_texture()
	var h := RBMBossBookArt.STICKER.y
	for x in int(RBMBossBookArt.STICKER.x):
		var k := clampf((x - front) / 40.0, 0.0, 1.6)
		var up := 9.0 * k * k
		if shadow:
			if up > 0.5:
				box(_ink, o.x + x + up * 0.5, o.y + up * 0.75 + 2, 1, h, Color(0, 0, 0, 0.24))
		else:
			var lit := 1.0 + clampf(up * 0.02, 0.0, 0.3)
			_ink.draw_texture_rect_region(t, Rect2(roundf(o.x + x - up * 0.25) * K, roundf(o.y - up * 0.55) * K, K, h * K), Rect2(x * K, 0, K, h * K), Color(lit, lit, lit))
