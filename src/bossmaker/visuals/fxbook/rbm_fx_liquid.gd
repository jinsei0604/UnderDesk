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

## 全体を薄くする（1 = そのまま、0 = 見えない）
func soften(k: float) -> void:
	(layer.display.material as ShaderMaterial).set_shader_parameter("soft", clampf(k, 0.0, 1.0))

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

## はじけ飛ぶしずく: 通ってきた道すじへ細くなる尾を引く。cool: 消える時の熱（スライムは 0.5 くらいでつやが残る）。飛び方は土台の drops・stains と同じ
func spray(o: Vector2, age: float, n: int, seed_: int, opt: Dictionary = {}) -> void:
	if age <= 0.0:
		return
	var speed := float(opt.get("speed", 480.0))
	var size_ := float(opt.get("size", 5.0))
	var life := float(opt.get("life", 1.0))
	var grav := float(opt.get("grav", 720.0))
	var spread := float(opt.get("spread", PI * 1.1))
	var area: Vector2 = opt.get("area", Vector2(40, 14))
	var floor_y := float(opt.get("floor", o.y + 44.0))
	var cool := float(opt.get("cool", 0.25))
	for k in range(n):
		var a := age - 0.10 * RBMHeroFx.r(k, seed_ + 7)
		var li := life * (0.5 + 0.5 * RBMHeroFx.r(k, seed_))
		if a <= 0.02 or a > li:
			continue
		var side := RBMHeroFx.r(k, seed_ + 1) - 0.5
		var v0 := Vector2.from_angle(-PI * 0.5 + side * spread) * speed * (0.25 + 0.85 * RBMHeroFx.r(k, seed_ + 2))
		var from := o + Vector2(side * area.x * 2.0 + (RBMHeroFx.r(k, seed_ + 3) - 0.5) * area.x, (RBMHeroFx.r(k, seed_ + 4) - 0.5) * area.y * 2.0)
		if from.y + v0.y * a + grav * 0.5 * a * a > floor_y:
			continue
		var q := a / li
		var rr := size_ * 0.80 * (0.35 + 0.95 * pow(RBMHeroFx.r(k, seed_ + 5), 2.4)) * (1.0 - q * q * q) * minf(1.0, a / 0.05)
		if rr <= 0.5:
			continue
		var sp_ := maxf((v0 + Vector2(0, grav * a)).length(), 1.0)
		var long := minf(rr * (2.6 + 2.4 * RBMHeroFx.r(k, seed_ + 6)), sp_ * minf(a, 0.09))
		var m := clampi(ceili(long / (0.62 * rr)), 1, 8)
		for j in range(m + 1):
			var x := float(j) / float(m + 1)
			var b := a - long * x / sp_
			add(from + v0 * b + Vector2(0, grav * 0.5 * b * b), maxf(0.8, rr * pow(1.0 - 0.80 * x, 1.25)), lerpf(1.0, cool, q), 0.0)
