class_name RBMMetalText
extends Control
## 金の浮き彫りの字（表示専用。2026-12-25 ユーザーが動画で決めた「黒と金の会員証」の名前と称号・会員証の箱の見出し）。
## 字の形は文字の部品（TextServer）から直接もらって1枚の小さな絵にし、金の色は rbm_metal_text.gdshader が1ドットごとに付ける
## （画面を CPU へ読み出さない。画面の無い環境でも大きさは同じ）。

const SHADER := preload("res://src/bossmaker/author/fx/rbm_metal_text.gdshader")
const K := RBMDesktop.K
const GOLD := [Color("24130a"), Color("57330f"), Color("8d5d18"), Color("bf8a28"), Color("e6b944"), Color("f8df82"), Color("fffbe2")]
const SILVER := [Color("0c0f16"), Color("2c3242"), Color("525c73"), Color("8a95aa"), Color("bfc8d6"), Color("e6ecf3"), Color("ffffff")]
const DROP := 1
## まわりのふちどり（ドット）
const RIM := 2

static var _masks: Dictionary = {}

var text := "":
	set(v):
		if v != text:
			text = v
			_refresh()
## 字の大きさ（12 = 太字、10 = 小さい字）と、その何倍で描くか
var px := 12
var times := 2
var _material: ShaderMaterial

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("ramp", PackedColorArray(GOLD))
	_material.set_shader_parameter("drop", DROP)
	material = _material

## 銀の字にする（表の称号）。
func as_silver(on := true) -> RBMMetalText:
	_material.set_shader_parameter("ramp", PackedColorArray(SILVER if on else GOLD))
	_material.set_shader_parameter("line", Color(0.03, 0.04, 0.08) if on else Color(0.10, 0.05, 0.02))
	return self

func setup(p_text: String, p_px := 12, p_times := 2) -> RBMMetalText:
	px = p_px
	times = p_times
	text = p_text
	_refresh()
	return self

## 幅（room、ドット）に入る一番大きい字にする。sizes = [[字の大きさ, 倍], …]（大きい順）。どれでも入らない時は一番小さい字で終わりを「…」に。
func setup_fit(p_text: String, sizes: Array, room: float) -> RBMMetalText:
	for s: Array in sizes:
		if width_of(p_text, s[0], s[1]) <= room:
			return setup(p_text, s[0], s[1])
	var last: Array = sizes[-1]
	var cut := p_text
	while cut.length() > 1 and width_of(cut + "…", last[0], last[1]) > room:
		cut = cut.left(-1)
	return setup(cut + "…", last[0], last[1])

## 絵の大きさ（ふちどりと影を含む、ドット）
func dots() -> Vector2:
	return size / K

static func width_of(p_text: String, p_px: int, p_times: int) -> float:
	return float(mask(p_text, p_px).get_width() * p_times + RIM * 2)

func _refresh() -> void:
	var m := mask(text, px)
	_material.set_shader_parameter("mask", m)
	_material.set_shader_parameter("times", times)
	size = (m.get_size() * times + Vector2(RIM * 2, RIM * 2 + DROP)) * K
	queue_redraw()

func _draw() -> void:
	if not text.is_empty():
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

## 字の形（まわりの空きを切った絵）。同じ字は1回だけ作る。
static func mask(p_text: String, p_px: int) -> ImageTexture:
	var key := "%d|%s" % [p_px, p_text]
	if _masks.has(key):
		return _masks[key]
	if _masks.size() > 64:
		_masks.clear()
	var font: Font = RBMDesktop.font_bold() if p_px == 12 else RBMDesktop.font_small()
	var line := TextLine.new()
	line.add_string(p_text, font, p_px)
	var image := Image.create_empty(maxi(1, int(ceilf(line.get_line_width())) + 4), p_px * 2, false, Image.FORMAT_RGBA8)
	var ts := TextServerManager.get_primary_interface()
	var pen := Vector2(2, p_px + 2)
	for g in ts.shaped_text_get_glyphs(line.get_rid()):
		for i in int(g.get("repeat", 1)):
			_stamp(ts, image, g, pen)
			pen.x += float(g.get("advance", 0.0))
	var used := image.get_used_rect()
	var out := ImageTexture.create_from_image(image.get_region(used) if used.has_area() else Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	_masks[key] = out
	return out

static func _stamp(ts: TextServer, image: Image, g: Dictionary, pen: Vector2) -> void:
	var font: RID = g.get("font_rid", RID())
	var index := int(g.get("index", 0))
	if not font.is_valid() or index == 0:
		return
	var at_size := Vector2i(int(g.get("font_size", 12)), 0)
	var page := ts.font_get_glyph_texture_idx(font, at_size, index)
	if page < 0:
		return
	var sheet := ts.font_get_texture_image(font, at_size, page)
	if sheet == null:
		return
	var cut := sheet.get_region(Rect2i(ts.font_get_glyph_uv_rect(font, at_size, index)))
	if cut.get_width() <= 0 or cut.get_height() <= 0:
		return
	cut.convert(Image.FORMAT_RGBA8)
	var at := pen + (g.get("offset", Vector2.ZERO) as Vector2) + ts.font_get_glyph_offset(font, at_size, index)
	image.blend_rect(cut, Rect2i(Vector2i.ZERO, cut.get_size()), Vector2i(at.round()))
