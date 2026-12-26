class_name RBMFxLiquid
extends RefCounted
## 溶岩などの液体の層。粒を好きなだけ足すと、近い粒どうしが溶け合って見える（画面の半分の解像度＝キャラのドットと同じ大きさで計算する）。

var layer: RBMFxPixelLayer
var field: RBMFxSprites

static func make(parent: Node2D, pal: PackedVector3Array, params: Dictionary = {}) -> RBMFxLiquid:
	var l := RBMFxLiquid.new()
	l.layer = RBMFxPixelLayer.make(parent, false)
	l.field = RBMFxSprites.new()
	l.field.cell = Vector2(1, 1)
	l.field.tex_size = Vector2(1, 1)
	l.field.cols = 1
	l.field.pad = 0.0
	var fm := ShaderMaterial.new()
	fm.shader = RBMFxBook.shader("liquid_field")
	l.field.material = fm
	l.layer.canvas.add_child(l.field)
	l.layer.batches.append(l.field)
	var dm := ShaderMaterial.new()
	dm.shader = RBMFxBook.shader("liquid")
	dm.set_shader_parameter("pal", pal)
	for k in params:
		dm.set_shader_parameter(k, params[k])
	l.layer.display.material = dm
	return l

func reset() -> void:
	field.reset()

func commit() -> void:
	field.commit()

## 粒を1つ。r: 見える半径のめやす（ドット）、heat 0〜1、crust 0〜1（冷えた皮）、vel: 動く向きへ伸ばす（ドット）
func add(p: Vector2, r: float, heat: float, crust: float = 0.0, vel: Vector2 = Vector2.ZERO, squash: float = 1.0) -> void:
	if r <= 0.4:
		return
	var ln := vel.length()
	var st := Vector2(1.0 + ln / maxf(r, 1.0) * 0.5, 1.0) if ln > 0.5 else Vector2(1.0, squash)
	field.add(p - vel * 0.5, r * 2.9, 0, Color(clampf(heat, 0.0, 1.0), clampf(0.70 + r * 0.04, 0.6, 1.0), clampf(crust, 0.0, 1.0), 1.0), false, vel.angle() if ln > 0.5 else 0.0, st)
