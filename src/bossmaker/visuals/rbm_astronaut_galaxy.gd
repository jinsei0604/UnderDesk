extends RefCounted
## 2026-12-26: 宇宙飛行士がまとう小さな銀河（覚醒の途中と、覚醒した後ずっと）。表示専用。
## 奥の半分は体の後ろ、手前の半分は体の前に置く。座標は 640×360 のドット。
const Batch := preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_fx_batch.gd")
var far: ColorRect
var near: ColorRect
var far_stars: Node2D
var near_stars: Node2D
var _seed := 0.0

func _quad(parent: Node, part: float) -> ColorRect:
	var q := ColorRect.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = RBMFxBook.shader("galaxy")
	m.set_shader_parameter("pal", RBMHeroFx.pal(RBMFxBook.GALAXY))
	m.set_shader_parameter("gas", RBMHeroFx.pal(RBMFxBook.GALAXYGAS))
	m.set_shader_parameter("part", part)
	m.set_shader_parameter("seed", _seed)
	q.material = m
	q.visible = false
	parent.add_child(q)
	return q

func _batch(parent: Node) -> Node2D:
	var b := Batch.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	b.material = m
	parent.add_child(b)
	return b

func setup(far_parent: Node, near_parent: Node, seed_: float = 2.0) -> void:
	_seed = seed_
	far = _quad(far_parent, -1.0 if near_parent != null else 0.0)
	far_stars = _batch(far_parent)
	if near_parent != null:
		near = _quad(near_parent, 1.0)
		near_stars = _batch(near_parent)

func hide() -> void:
	for n in [far, near, far_stars, near_stars]:
		if n != null: n.visible = false

## c: 中心 / radius: 円盤の半径 / squash: 奥行きのつぶれ / phase: 回った角度 / power: 明るさ / stars: 星の数 / near_reach: 手前の半分を体の前に描く範囲（円盤の半径の割合）
func show(c: Vector2, radius: float, squash: float, tilt: float, phase: float, power: float, stars: int = 60, near_reach: float = 9.0, core: float = 1.0) -> void:
	var on := power > 0.02 and radius > 2.0
	for q in [far, near]:
		if q == null: continue
		q.visible = on
		if not on: continue
		var half := Vector2(radius * 1.24, radius * (absf(sin(tilt)) + squash * 1.25) + 6.0)
		q.position = (c - half).floor()
		q.size = (half * 2.0).ceil()
		var m: ShaderMaterial = q.material
		m.set_shader_parameter("size", q.size)
		m.set_shader_parameter("radius", radius)
		m.set_shader_parameter("squash", squash)
		m.set_shader_parameter("tilt", tilt)
		m.set_shader_parameter("phase", phase)
		m.set_shader_parameter("power", power)
		m.set_shader_parameter("core", core)
		if q == near: m.set_shader_parameter("reach", near_reach)
	for b in [far_stars, near_stars]:
		if b == null: continue
		b.visible = on
		b.reset()
	if not on:
		return
	for i in range(stars):
		var r := pow(RBMHeroFx.r(i, 71), 0.62) * 1.08 + 0.10
		var a := RBMHeroFx.r(i, 72) * TAU + phase * (0.55 + 0.35 / r)
		var d := Vector2(cos(a), sin(a) * squash) * r * radius
		d.y -= (RBMHeroFx.r(i, 73) - 0.5) * radius * 0.16 * (1.2 - r)
		var p := (c + d.rotated(tilt)).round()
		var tw := 0.55 + 0.45 * sin(phase * (3.0 + 4.0 * RBMHeroFx.r(i, 74)) + float(i))
		var col := Color("#cfd8ff").lerp(Color("#ffc6ee"), RBMHeroFx.r(i, 75) * 0.8)
		col.a = clampf(power, 0.0, 1.0) * tw
		var b: Node2D = far_stars
		if near_stars != null and sin(a) > 0.0:
			if r > near_reach: b = far_stars
			else: b = near_stars
		b.dot_px(p, 1.0, col)
		if i % 9 == 0:
			var c2 := col
			c2.a *= 0.55
			for off in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				b.dot_px(p + off, 1.0, c2)
	for b in [far_stars, near_stars]:
		if b != null: b.commit()
