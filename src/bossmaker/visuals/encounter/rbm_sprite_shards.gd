extends Node2D
## ボスの絵を不ぞろいな欠片に割って、1つずつ動かして描く（2026-12-27。表示専用）。
## 画面の半分の解像度の層（RBMFxPixelLayer）に描くので、欠片が回ってもキャラと同じドットの大きさのまま見える。
## 座標は 640×360 の論理ドット。

var tex: Texture2D
var side := 1.5            ## 欠片の厚み（ドット）
var side_col := Color(0.16, 0.14, 0.2)
## [{c: 割れる前の中心, poly: 中心からの形, uv: 絵の中の位置, r: 大きさのめやす}, ...]
var pieces: Array = []
var _p := PackedVector2Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()

static func make(parent: Node2D, texture_: Texture2D) -> Node2D:
	var layer_ := RBMFxPixelLayer.make(parent, false)
	var s = new()
	s.tex = texture_
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer_.canvas.add_child(s)
	layer_.batches.append(s)
	return s

## src: 絵の中の範囲（絵の画素）、origin: 絵の (0,0) の位置（ドット）、unit: 絵1画素が何ドットか、n: 欠片の数、
## hub: ここに近いほど細かく割れる（ドット。INF で一様）、img: 中身のある所だけ残す（null なら全部）、keep_out: 割らない範囲（ドット）
func cut(src: Rect2, origin: Vector2, unit: float, n: int, seed_: int, hub: Vector2 = Vector2.INF, img: Image = null) -> void:
	pieces.clear()
	var area := Rect2(origin + src.position * unit, src.size * unit)
	var pts: Array[Vector2] = []
	var guard := 0
	var gap := sqrt(area.size.x * area.size.y / maxf(n, 1.0))
	while pts.size() < n and guard < n * 30:
		var q := area.position + Vector2(RBMHeroFx.r(guard, seed_), RBMHeroFx.r(guard, seed_ + 1)) * area.size
		guard += 1
		var need := gap * 0.72
		if hub != Vector2.INF:
			need *= lerpf(0.55, 1.25, clampf(q.distance_to(hub) / (area.size.length() * 0.55), 0.0, 1.0))
		var ok := true
		for o in pts:
			if o.distance_to(q) < need:
				ok = false
				break
		if ok:
			pts.append(q)
	var ts := Vector2(tex.get_size())
	for i in range(pts.size()):
		var poly := PackedVector2Array([area.position, area.position + Vector2(area.size.x, 0), area.end, area.position + Vector2(0, area.size.y)])
		for j in range(pts.size()):
			if j == i or pts[i].distance_to(pts[j]) > gap * 4.0:
				continue
			poly = _clip(poly, (pts[i] + pts[j]) * 0.5, (pts[j] - pts[i]).normalized())
			if poly.size() < 3:
				break
		if poly.size() < 3:
			continue
		var c := Vector2.ZERO
		for v in poly:
			c += v
		c /= poly.size()
		if img != null and not _solid(img, poly, c, origin, unit):
			continue
		var rel := PackedVector2Array()
		var uv := PackedVector2Array()
		var rad := 0.0
		for v in poly:
			rel.append(v - c)
			uv.append((v - origin) / unit / ts)
			rad += v.distance_to(c)
		pieces.append({"c": c, "poly": rel, "uv": uv, "uvc": (c - origin) / unit / ts, "r": rad / poly.size()})

static func _solid(img: Image, poly: PackedVector2Array, c: Vector2, origin: Vector2, unit: float) -> bool:
	var hit := 0
	var spots := [c]
	for v in poly:
		spots.append(c.lerp(v, 0.45))
		spots.append(c.lerp(v, 0.8))
	for q in spots:
		var at := (Vector2(q) - origin) / unit
		var x := int(at.x)
		var y := int(at.y)
		if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and img.get_pixel(x, y).a > 0.5:
			hit += 1
	return hit * 4 >= spots.size()

static func _clip(poly: PackedVector2Array, at: Vector2, n: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var m := poly.size()
	for i in range(m):
		var a := poly[i]
		var b := poly[(i + 1) % m]
		var da := (a - at).dot(n)
		var db := (b - at).dot(n)
		if da <= 0.0:
			out.append(a)
		if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out

func reset() -> void:
	_p.clear(); _c.clear(); _u.clear()

func commit() -> void:
	queue_redraw()

## 欠片 i を pos（中心）・rot で描く。mod: 色（明るさ）、size: 大きさの倍率（崩れて小さくなる時）、flat: 縦のつぶれ（床に寝ている物が回る時）
func add(i: int, pos: Vector2, rot: float = 0.0, mod: Color = Color.WHITE, size_: float = 1.0, flat: float = 1.0) -> void:
	if mod.a <= 0.0 or size_ <= 0.05:
		return
	var pc: Dictionary = pieces[i]
	if side > 0.0:
		_fan(pc, pos + Vector2(side * 0.6, side), rot, Color(side_col.r * mod.r, side_col.g * mod.g, side_col.b * mod.b, mod.a), size_, flat)
	_fan(pc, pos, rot, mod, size_, flat)

func _fan(pc: Dictionary, pos: Vector2, rot: float, col: Color, size_: float, flat: float = 1.0) -> void:
	var poly: PackedVector2Array = pc["poly"]
	var uv: PackedVector2Array = pc["uv"]
	var n := poly.size()
	var cs := cos(rot) * size_
	var sn := sin(rot) * size_
	var prev := pos + Vector2(poly[n - 1].x * cs - poly[n - 1].y * sn, (poly[n - 1].x * sn + poly[n - 1].y * cs) * flat)
	var pu := uv[n - 1]
	for k in range(n):
		var v := pos + Vector2(poly[k].x * cs - poly[k].y * sn, (poly[k].x * sn + poly[k].y * cs) * flat)
		_p.append(pos); _p.append(prev); _p.append(v)
		_u.append(pc["uvc"]); _u.append(pu); _u.append(uv[k])
		_c.append(col); _c.append(col); _c.append(col)
		prev = v
		pu = uv[k]

func _draw() -> void:
	var n := _p.size()
	if n == 0 or tex == null:
		return
	var idx := PackedInt32Array()
	idx.resize(n)
	for i in range(n):
		idx[i] = i
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, _p, _c, _u, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())
