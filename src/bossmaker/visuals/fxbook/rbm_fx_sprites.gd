class_name RBMFxSprites
extends Node2D
## 焼いた小さな絵（岩・煙の粒）をまとめて1回で描く層。色の値はシェーダーごとの意味で頂点に入れる。

var cell := Vector2(40, 40)
var tex_size := Vector2(960, 240)
var cols := 24
var pad := 0.5
var _p := PackedVector2Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()

func reset() -> void:
	_p.clear(); _c.clear(); _u.clear()

func commit() -> void:
	queue_redraw()

func add(center: Vector2, size_: float, index: int, value: Color, flip: bool = false, rot: float = 0.0, stretch: Vector2 = Vector2.ONE) -> void:
	var o := Vector2(index % cols, index / cols) * cell
	var u0 := (o + Vector2(pad, pad)) / tex_size
	var u1 := (o + cell - Vector2(pad, pad)) / tex_size
	if flip:
		var s := u0.x
		u0.x = u1.x
		u1.x = s
	var h := stretch * size_ * 0.5
	var ax := Vector2(h.x, 0).rotated(rot)
	var ay := Vector2(0, h.y).rotated(rot)
	var a := center - ax - ay
	var b := center + ax - ay
	var c := center + ax + ay
	var d := center - ax + ay
	_p.append_array(PackedVector2Array([a, b, c, a, c, d]))
	_u.append_array(PackedVector2Array([u0, Vector2(u1.x, u0.y), u1, u0, u1, Vector2(u0.x, u1.y)]))
	for i in 6:
		_c.append(value)

func _draw() -> void:
	var n := _p.size()
	if n == 0:
		return
	var idx := PackedInt32Array()
	idx.resize(n)
	for i in range(n):
		idx[i] = i
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, _p, _c, _u)
