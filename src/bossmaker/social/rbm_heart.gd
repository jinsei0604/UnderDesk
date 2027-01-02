extends RefCounted
## いいねのハート（2027-01-01）。1ドット = 1px の絵を1度だけ作って使い回す。描く時は RBMDesktop.K 倍（NEAREST）。
## sticker: 白いふちを切り抜いたシール、plain: 赤いハートだけ、line: ふちだけ（まだ押していないボタンの印）。
const RED := Color("e0434e")
const RED_DARK := Color("b52b40")
const RED_HI := Color("ff9a98")
const WHITE := Color("fffaf2")
const EDGE := Color("cfc4b2")
static var _cache := {}

## ハートの形（w = 幅のドット）。
static func inside(x: int, y: int, w: int) -> bool:
	var r := w / 4.0
	var c := w / 2.0
	var h := height(w)
	var px := x + 0.5
	var py := y + 0.5
	for cx: float in [r, w - r]:
		if Vector2(px - cx, py - r).length() <= r + 0.15:
			return true
	return py >= r * 0.9 and py <= h and absf(px - c) <= c * clampf((h - py) / (h - r * 1.05), 0.0, 1.0) + 0.05

static func height(w: int) -> int:
	return roundi(w * 0.88)

static func texture(w: int, kind: String = "sticker") -> ImageTexture:
	var key := "%s%d" % [kind, w]
	if _cache.has(key):
		return _cache[key]
	var b := 0 if kind in ["plain", "line"] else (2 if w >= 14 else 1)
	var h := height(w)
	var img := Image.create(w + b * 2 + 1, h + b * 2 + 1, false, Image.FORMAT_RGBA8)
	for y in range(-b, h + b):
		for x in range(-b, w + b):
			var fill := inside(x, y, w)
			if fill:
				var c := RED
				if kind == "line":
					var rim := not (inside(x - 1, y, w) and inside(x + 1, y, w) and inside(x, y - 1, w) and inside(x, y + 1, w))
					img.set_pixel(x, y, RED if rim else WHITE)
					continue
				if w >= 14:
					if not inside(x + 1, y + 2, w) or not inside(x, y + 2, w):
						c = RED_DARK
					elif Vector2(x + 0.5 - w * 0.27, y + 0.5 - w * 0.2).length() < w * 0.085:
						c = RED_HI
				elif x == maxi(1, roundi(w * 0.2)) and y == maxi(1, roundi(w * 0.16)):
					c = RED_HI
				img.set_pixel(x + b, y + b, c)
			elif b > 0:
				var near := false
				for dy in range(-b, b + 1):
					for dx in range(-b, b + 1):
						if absi(dx) + absi(dy) <= b + (1 if b > 1 else 0) and inside(x + dx, y + dy, w):
							near = true
				if near:
					img.set_pixel(x + b, y + b, WHITE)
	if b > 0:
		# 紙の厚み（右下の1ドットの影の線）
		var base := img.duplicate() as Image
		for y in img.get_height():
			for x in img.get_width():
				if base.get_pixel(x, y).a < 0.5 and x > 0 and y > 0 and base.get_pixel(x - 1, y - 1).a > 0.5:
					img.set_pixel(x, y, EDGE)
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

## 真ん中を at（ドット）に合わせて描く。scale は 1.0 が等倍。
static func draw(ci: CanvasItem, at: Vector2, w: int, kind := "sticker", scale := Vector2.ONE, shadow := 0.0, modulate := Color.WHITE) -> void:
	var t := texture(w, kind)
	var s := t.get_size() * RBMDesktop.K * scale
	var p := at * RBMDesktop.K - s / 2.0
	if scale == Vector2.ONE:
		p = (p / RBMDesktop.K).round() * RBMDesktop.K
	if shadow > 0.0:
		ci.draw_texture_rect(t, Rect2(p + Vector2(shadow, shadow) * RBMDesktop.K, s), false, Color(0, 0, 0, 0.28))
	ci.draw_texture_rect(t, Rect2(p, s), false, modulate)
