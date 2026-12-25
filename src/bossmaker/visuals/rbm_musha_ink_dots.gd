extends RefCounted
## 墨の黒い円のまとめ描き（2026-12-25）。機械武者の覚醒後の墨（rbm_musha_ink_director.gd）の1つの層が持つ。
##
## 墨の流れは円を密に連ねて描くので、黒い円は1コマに約800個（溜めの間は約1800個）になる。三角形で渡すと毎コマ 1〜3MB の頂点を
## 作り直すことになり、ANGLE で描く PC では1コマに5〜8ミリ秒かかった。1つの円（64角形）を場所と大きさだけ変えて並べれば、
## 渡す物は円1つにつき32バイトで済む。形は _circle_tris() と同じ64角形なので、絵は変わらない。
## 黒（INK）は不透明なので、黒どうしの重なりの順は絵に出ない。ほかの色と重なる所は、呼ぶ側が flush() で区切る。

## 墨の黒（rbm_musha_ink_director.gd の INK と同じ）
const INK := Color(0.018, 0.017, 0.026)
const SEGMENTS := 64
const GROUP := 64

static var _mesh: ArrayMesh

var _pool: Array[MultiMesh] = []
var _used := 0
## 円1つにつき8つの数（2×4 の行列）。0 でないのは 0・3・5・7 番だけ。
var _data := PackedFloat32Array()
var _count := 0

## 層を描き始める時に呼ぶ（前のコマで使った入れ物を、初めから使い直す）。
func begin() -> void:
	_used = 0
	_count = 0

func add(at: Vector2, radius: float) -> void:
	var k := _count * 8
	if k >= _data.size():
		var more := PackedFloat32Array()
		more.resize(GROUP * 8)
		more.fill(0.0)
		_data.append_array(more)
	_data[k] = radius
	_data[k + 3] = at.x
	_data[k + 5] = radius
	_data[k + 7] = at.y
	_count += 1

func is_empty() -> bool:
	return _count == 0

## 溜めた円を item（描いている途中の CanvasItem）へ出す。
func flush(item: CanvasItem) -> void:
	if _count == 0:
		return
	if _used == _pool.size():
		var made := MultiMesh.new()
		made.transform_format = MultiMesh.TRANSFORM_2D
		made.mesh = _circle()
		_pool.append(made)
	var dots := _pool[_used]
	_used += 1
	var room := ceili(float(_count) / GROUP) * GROUP
	if dots.instance_count < room:
		dots.instance_count = room
	room = dots.instance_count
	if _data.size() < room * 8:
		var more := PackedFloat32Array()
		more.resize(room * 8 - _data.size())
		more.fill(0.0)
		_data.append_array(more)
	dots.buffer = _data.slice(0, room * 8)
	dots.visible_instance_count = _count
	RenderingServer.canvas_item_add_multimesh(item.get_canvas_item(), dots.get_rid())
	_count = 0

## 半径1の64角形。色は画面に出る値（8ビット）をそのまま入れる（ArrayMesh の色は小数点以下を切り捨てて持つので、半分足しておく）。
static func _circle() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var shown := Color((INK.r8 + 0.5) / 255.0, (INK.g8 + 0.5) / 255.0, (INK.b8 + 0.5) / 255.0)
	for i in SEGMENTS + 1:
		var a := i * TAU / SEGMENTS
		points.append(Vector2(cos(a), sin(a)))
		colors.append(shown)
	points.append(Vector2.ZERO)
	colors.append(shown)
	for i in SEGMENTS:
		indices.append(SEGMENTS + 1)
		indices.append(i)
		indices.append(i + 1)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _mesh
