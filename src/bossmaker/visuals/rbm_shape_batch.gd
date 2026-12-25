extends RefCounted
## 多角形・折れ線・円のまとめ描き（2026-12-25）。
##
## draw_colored_polygon・draw_polyline・draw_circle は、1回ごとに GPU のバッファを1つ作る。1コマに何百回も呼ぶと、ANGLE で描く PC では
## 1回 0.1 ミリ秒ほどかかり、宇宙飛行士の覚醒後（約1000回）は1コマが 65〜130 ミリ秒になった。ここに溜めて、まとめて1回で描く。
## 頂点の位置と三角形の切り方はエンジンの物と同じ（Godot 4.7 の renderer_canvas_cull.cpp、アンチエイリアス無し）なので、絵は変わらない。
##
## 使い方: CanvasItem の _draw() の中で polygon()・polyline()・circle() を呼び、ほかの物（絵・四角）を描く前と _draw() の最後に
## flush(self) を呼ぶ（重なりの順はそのまま）。

const CIRCLE_SEGMENTS := 64
## 円1つの点の数（周の65点＋中心）。
const CIRCLE_POINTS := CIRCLE_SEGMENTS + 2
## 半径1の64角形の頂点（周の65点＋中心）。
static var _ring := PackedVector2Array()
## 円の三角形の番号の表（k 個目の円 = 点の番号が k × CIRCLE_POINTS から）。煙のように1コマに何百個も描く時、番号を1つずつ
## 計算すると円1つに 10 マイクロ秒ほどかかるので、作っておいた分を写す。
static var _ring_indices := PackedInt32Array()

var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()

## draw_colored_polygon と同じ絵。三角形に切れない形（つぶれた形）は描かない。
func polygon(p: PackedVector2Array, color: Color) -> void:
	if _add_polygon(p):
		_paint(p.size(), color)

## 頂点ごとに色のある多角形（draw_polygon と同じ絵。colors は p と同じ数）。
func polygon_colors(p: PackedVector2Array, colors: PackedColorArray) -> void:
	if _add_polygon(p):
		_colors.append_array(colors)

func _add_polygon(p: PackedVector2Array) -> bool:
	var tri := Geometry2D.triangulate_polygon(p)
	if tri.is_empty():
		return false
	var base := _points.size()
	_points.append_array(p)
	var at := _indices.size()
	_indices.resize(at + tri.size())
	for i in tri:
		_indices[at] = base + i
		at += 1
	return true

## draw_polyline(p, color, width, false) と同じ絵（width は 0 以上）。
func polyline(p: PackedVector2Array, color: Color, width: float) -> void:
	var n := p.size()
	if n == 2:
		segment(p[0], p[1], color, width)
	elif _add_polyline(p, width):
		_paint(n * 2, color)

## 点ごとに色のある折れ線（draw_polyline_colors と同じ絵。colors は p と同じ数）。
func polyline_colors(p: PackedVector2Array, colors: PackedColorArray, width: float) -> void:
	if not _add_polyline(p, width):
		return
	for c in colors:
		_colors.append(c)
		_colors.append(c)

func _add_polyline(p: PackedVector2Array, width: float) -> bool:
	var n := p.size()
	if n < 2:
		return false
	var half := width * 0.5
	var first := Vector2.ZERO
	for i in range(1, n):
		first = (p[i] - p[i - 1]).normalized()
		if not first.is_zero_approx():
			break
	var last := Vector2.ZERO
	for i in range(n - 1, 0, -1):
		last = (p[i] - p[i - 1]).normalized()
		if not last.is_zero_approx():
			break
	var closed := p[0].is_equal_approx(p[n - 1])
	var base := _points.size()
	_points.resize(base + n * 2)
	var prev := Vector2.ZERO
	for i in n:
		var dir := prev
		if i < n - 1:
			dir = (p[i + 1] - p[i]).normalized()
			if dir.is_zero_approx():
				dir = prev
		if closed and i == 0:
			prev = last
		elif closed and i == n - 1:
			prev = first
		var edge: Vector2
		if closed or (i > 0 and i < n - 1):
			edge = _joint(dir, prev) * half
		else:
			edge = (first if i == 0 else last).orthogonal() * half
		_points[base + i * 2] = p[i] + edge
		_points[base + i * 2 + 1] = p[i] - edge
		prev = dir
	var at := _indices.size()
	_indices.resize(at + (n * 2 - 2) * 3)
	for k in range(base, base + n * 2 - 2):
		_indices[at] = k
		_indices[at + 1] = k + 1
		_indices[at + 2] = k + 2
		at += 3
	return true

## 2点の線（draw_line・2点の draw_polyline と同じ絵）。
func segment(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var edge := (b - a).normalized().orthogonal() * (width * 0.5)
	if edge == Vector2.ZERO:
		return
	var base := _points.size()
	_points.append(a + edge)
	_points.append(a - edge)
	_points.append(b + edge)
	_points.append(b - edge)
	_colors.append(color)
	_colors.append(color)
	_colors.append(color)
	_colors.append(color)
	_indices.append(base)
	_indices.append(base + 1)
	_indices.append(base + 2)
	_indices.append(base + 1)
	_indices.append(base + 2)
	_indices.append(base + 3)

## 塗りつぶしの四角（draw_rect と同じ絵）。ほかの形の間にはさまる粒のように、区切るとまとまりが細かくなる時に使う。
func rect(r: Rect2, color: Color) -> void:
	var base := _points.size()
	_points.append(r.position)
	_points.append(Vector2(r.position.x, r.end.y))
	_points.append(r.end)
	_points.append(Vector2(r.end.x, r.position.y))
	_paint(4, color)
	_indices.append(base)
	_indices.append(base + 1)
	_indices.append(base + 2)
	_indices.append(base)
	_indices.append(base + 2)
	_indices.append(base + 3)

## draw_circle（塗りつぶし）と同じ絵。
func circle(at: Vector2, radius: float, color: Color) -> void:
	if _ring.is_empty():
		_make_ring()
	# 表の番号に合わせて、点の数を CIRCLE_POINTS の倍数にそろえる（間の点はどの三角形も使わない）
	var slot := ceili(float(_points.size()) / CIRCLE_POINTS)
	if _points.size() < slot * CIRCLE_POINTS:
		_points.resize(slot * CIRCLE_POINTS)
		_colors.resize(slot * CIRCLE_POINTS)
	_points.append_array(Transform2D(0.0, Vector2(radius, radius), 0.0, at) * _ring)
	_paint(CIRCLE_POINTS, color)
	var from := slot * CIRCLE_SEGMENTS * 3
	while _ring_indices.size() < from + CIRCLE_SEGMENTS * 3:
		_grow_ring_indices()
	_indices.append_array(_ring_indices.slice(from, from + CIRCLE_SEGMENTS * 3))

## 角度はエンジンと同じく 32bit の小数で求める（64bit で求めると、周の点が最後の桁でずれて、縁の画素がまれに1つ変わる）。
static func _make_ring() -> void:
	var step := _f32(TAU / CIRCLE_SEGMENTS)
	for i in CIRCLE_SEGMENTS + 1:
		var angle := _f32(i * step)
		_ring.append(Vector2(cos(angle), sin(angle)))
	_ring.append(Vector2.ZERO)

static func _grow_ring_indices() -> void:
	var base := _ring_indices.size() / (CIRCLE_SEGMENTS * 3) * CIRCLE_POINTS
	for i in range(base, base + CIRCLE_SEGMENTS):
		_ring_indices.append(base + CIRCLE_SEGMENTS + 1)
		_ring_indices.append(i)
		_ring_indices.append(i + 1)

static func _f32(x: float) -> float:
	return PackedFloat32Array([x])[0]

## 溜めた分を item（_draw() の中の CanvasItem）へ描く。
func flush(item: CanvasItem) -> void:
	if _indices.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), _indices, _points, _colors)
	_points.clear()
	_colors.clear()
	_indices.clear()

func is_empty() -> bool:
	return _indices.is_empty()

## 溜めた分を、位置と色を変えて何度も描ける形（draw_mesh で描く）にして返す。形の変わらない破片のように、描く順を守ったまま
## 数を描く時に使う（頂点を毎コマ渡し直さないので軽い）。uvs は点と同じ数（省くと絵なし）。色は入れない（描く時の色で決まる）。
func take_mesh(uvs := PackedVector2Array()) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if not _indices.is_empty():
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = _points
		data[Mesh.ARRAY_INDEX] = _indices
		if not uvs.is_empty():
			data[Mesh.ARRAY_TEX_UV] = uvs
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	_points = PackedVector2Array()
	_colors = PackedColorArray()
	_indices = PackedInt32Array()
	return mesh

func _paint(n: int, color: Color) -> void:
	var c := PackedColorArray()
	c.resize(n)
	c.fill(color)
	_colors.append_array(c)

## 折れ線の角の外側への向き（鋭い角は3倍まで伸ばす）。
static func _joint(dir: Vector2, prev: Vector2) -> Vector2:
	var bisector := (prev * dir.length() - dir * prev.length()).normalized()
	var s := sin(atan2(bisector.cross(prev), bisector.dot(prev)))
	if is_zero_approx(s) or dir.is_equal_approx(prev) or bisector.is_zero_approx():
		return dir.orthogonal()
	return bisector * clampf(1.0 / s, -3.0, 3.0)
