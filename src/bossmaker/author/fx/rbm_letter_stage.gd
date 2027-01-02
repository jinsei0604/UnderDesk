class_name RBMLetterStage
extends TextureRect
## HAMALからの挑戦状の演出の絵を描く、640×360 ドットの小さな画面（画面いっぱいに出す。表示専用）。
## 封筒・手紙・黒い箱のふたのように、回したりつぶしたりする物も1ドットの大きさがそろう（ユーザーが動画で決めた試作 author_fx_1225 と同じ描き方）。
## 使う方: RBMLetterStage.create(描く関数) を演出の子に置き、毎コマ refresh()。描く関数は canvas へ、ドットの座標のまま描く。

const Fx := preload("res://src/bossmaker/desktop/fx/rbm_desk_fx.gd")
const ART := "res://assets_bossmaker/ui/author/"
const SIZE := Vector2(640, 360)
const GOLD_TEXT := Color(0.98, 0.90, 0.68)

static var _textures: Dictionary = {}

var view := SubViewport.new()
var canvas := Control.new()

static func create(paint: Callable) -> RBMLetterStage:
	var out := RBMLetterStage.new()
	out.canvas.draw.connect(paint)
	return out

func _init() -> void:
	name = "LetterStage"
	view.size = Vector2i(SIZE)
	view.disable_3d = true
	view.transparent_bg = true
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	canvas.size = SIZE
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.add_child(canvas)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE * RBMDesktop.K
	var clear := CanvasItemMaterial.new()
	clear.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = clear
	texture = view.get_texture()

func refresh() -> void:
	canvas.queue_redraw()

## 絵（assets_bossmaker/ui/author/<name>.png）。
static func art(name_of: String) -> Texture2D:
	if not _textures.has(name_of):
		_textures[name_of] = load(ART + name_of + ".png")
	return _textures[name_of]

## 押した時に止まらないよう、画面を開いた時に絵を読んでおく（裏で読む）。
static func warm(names: Array) -> void:
	for n: String in names:
		if not _textures.has(n):
			ResourceLoader.load_threaded_request(ART + n + ".png")

## 言葉の入った絵の名前（日本語の画面 = _ja、ほかは _en）。
static func worded(name_of: String) -> String:
	var l := TranslationServer.get_locale().left(2)
	if l == "zh" and ResourceLoader.exists(ART + name_of + "_zh.png"):
		return name_of + "_zh"
	return name_of + ("_ja" if l == "ja" else "_en")

# --- 描く（1 = 1ドット） ----------------------------------------------------------
static func box(c: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	if w > 0.0 and h > 0.0:
		c.draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), col)

static func put(c: CanvasItem, t: Texture2D, x: float, y: float, m := Color.WHITE) -> void:
	c.draw_texture(t, Vector2(x, y).round(), m)

static func part(c: CanvasItem, t: Texture2D, src: Rect2, x: float, y: float, m := Color.WHITE) -> void:
	c.draw_texture_rect_region(t, Rect2(Vector2(x, y).round(), src.size), src, m)

static func oval(c: CanvasItem, x: float, y: float, rx: float, ry: float, col: Color, corners := 40) -> void:
	var points := PackedVector2Array()
	for i in corners:
		var a := TAU * i / corners
		points.append(Vector2(x + cos(a) * rx, y + sin(a) * ry))
	c.draw_colored_polygon(points, col)

static func spin(c: CanvasItem, t: Texture2D, at: Vector2, angle: float) -> void:
	c.draw_set_transform(at.round(), angle, Vector2.ONE)
	c.draw_texture(t, -t.get_size() / 2.0)
	c.draw_set_transform(Vector2.ZERO)

## 字（12 か 24 の大きさ）。middle = x を真ん中にする
static func words(c: CanvasItem, text: String, x: float, y: float, col: Color, bold := false, middle := false, px := 12) -> void:
	var font := RBMDesktop.font_bold() if bold else RBMDesktop.font_regular()
	if middle:
		x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2.0
	c.draw_string(font, Vector2(roundf(x), roundf(y) + px / 12 * 11), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

## 封筒: x,y = 左上、th = ふたの角度（0 = 閉じている、PI = 開ききった）、inside = 中から出る紙を描く関数。
## behind・lining = 中とふたの裏の絵（空なら挑戦状の封筒。HAMALからの手紙は紺色）
static func envelope(c: CanvasItem, x: float, y: float, th := 0.0, inside := Callable(), shadow := true, behind: Texture2D = null, lining: Texture2D = null) -> void:
	x = roundf(x)
	y = roundf(y)
	var front := art("env_front")
	if shadow:
		box(c, x + 5, y + 7, front.get_width(), front.get_height(), Color(0, 0, 0, 0.38))
	var k := cos(th)
	if k < 0.0:
		_flap(c, x, y, k, th, lining)
	put(c, behind if behind != null else art("env_back"), x, y, Color(0.72, 0.72, 0.78))
	if inside.is_valid():
		inside.call()
	put(c, front, x, y)
	if k >= 0.0:
		_flap(c, x, y, k, th)

static func _flap(c: CanvasItem, x: float, y: float, k: float, th: float, lining: Texture2D = null) -> void:
	var t := art("env_flap") if k >= 0.0 else (lining if lining != null else art("env_inner"))
	var w := float(t.get_width())
	var h := t.get_height() * absf(k) * (1.0 + 0.18 * sin(th))
	var s := 1.0 if k >= 0.0 else -1.0
	var wide := 7.0 * sin(th)
	if k >= 0.0:  # 下に落ちる影
		c.draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w / 2.0, y + h + 5)]), Color(0.2, 0.12, 0.04, 0.30))
	if h < 1.0:
		return
	var at := PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w / 2.0 + 9 + wide, y + s * h), Vector2(x + w / 2.0 - 9 - wide, y + s * h)])
	var uv := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0.5 + 9.0 / w, 1), Vector2(0.5 - 9.0 / w, 1)])
	var m := lerpf(1.0, 0.80, sin(th)) if k >= 0.0 else lerpf(0.72, 1.0, absf(k))
	c.draw_polygon(at, PackedColorArray([Color(m, m, m)]), uv, t)

## 四つ折りの紙を開く: r = 開ききった時の四角、a・b = 横の折り目・縦の折り目の開き（0〜1）、blank・front = 裏と表の絵
static func unfold(c: CanvasItem, r: Rect2, a: float, b: float, blank: Texture2D, front: Texture2D) -> void:
	var half := r.size / 2.0
	var mid := r.position + half
	var full := front.get_size()
	var q := full / 2.0
	var ka := cos(PI * a)
	var kb := cos(PI * b)
	var low := front if b > 0.0 else blank  # 下半分: 2つ目が開くまでは裏（白い紙）
	c.draw_texture_rect_region(low, Rect2(mid, half), Rect2(q, q))
	if a >= 0.5 or b > 0.0:
		var w := half.x * (1.0 if b > 0.0 else absf(ka))
		c.draw_texture_rect_region(low, Rect2(mid.x - w, mid.y, w, half.y), Rect2(0, q.y, q.x, q.y), _paper(lerpf(0.74, 1.0, absf(ka)) if b <= 0.0 else 1.0))
	elif a > 0.0:
		c.draw_texture_rect_region(blank, Rect2(mid.x, mid.y, half.x * ka, half.y), Rect2(Vector2.ZERO, q), _paper(lerpf(0.74, 1.0, ka)))
	if b > 0.0:
		var h := half.y * absf(kb)
		if kb >= 0.0:
			c.draw_texture_rect_region(blank, Rect2(r.position.x, mid.y, r.size.x, h), Rect2(0, 0, full.x, q.y), _paper(lerpf(0.72, 1.0, kb)))
		else:
			c.draw_texture_rect_region(front, Rect2(r.position.x, mid.y - h, r.size.x, h), Rect2(0, 0, full.x, q.y), _paper(lerpf(0.72, 1.0, -kb)))

static func _paper(m: float) -> Color:
	return Color(m, m, m * 0.98)

## 黒い箱のふた: k = 0（閉じている）〜1（真上）。x,y = 左上（ちょうつがいは上の辺）
static func lid(c: CanvasItem, t: Texture2D, x: float, y: float, k: float) -> void:
	var w := float(t.get_width())
	var h := float(t.get_height())
	var th := k * PI * 0.5
	var tall := h * cos(th)
	if tall < 1.0:
		return
	var m := 1.0 - 0.45 * sin(th)
	var n := maxi(1, int(tall))
	for j in n:
		var v := (j + 0.5) / tall
		var wide := w * (1.0 + 0.13 * sin(th) * v)
		c.draw_texture_rect_region(t, Rect2(roundf(x + (w - wide) / 2.0), y + j, roundf(wide), 1), Rect2(0, floorf(v * h), w, 1), Color(m, m, m))
	if k > 0.0:  # 厚み（手前の縁）
		box(c, x - w * 0.065 * sin(th), y + n, w * (1.0 + 0.13 * sin(th)), 5.0 * sin(th) + 1.0, Color("0d0a09"))
		box(c, x - w * 0.065 * sin(th), y + n, w * (1.0 + 0.13 * sin(th)), 1.0, Color("6a5540"))

## 箱の15本のカセットの上を、光が左上から右下へ走る（k = 0〜1）
static func glint(c: CanvasItem, k: float, strength: float) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	for i in 15:
		var at := Vector2(30 + (i % 5) * 64, 75 + (i / 5) * 88)
		var q := (k * 1.75 - (i % 5) * 0.13 - (i / 5) * 0.12) / 0.32
		if q <= 0.0 or q >= 1.0:
			continue
		var x := lerpf(-22.0, 74.0, q)
		for j in 50:
			var a := clampf(x - j * 0.45, 3.0, 58.0)
			var b := clampf(x - j * 0.45 + 9.0, 3.0, 58.0)
			box(c, at.x + a, at.y + j + 1, b - a, 1, Color(1.0, 0.97, 0.80, strength * sin(PI * q)))
