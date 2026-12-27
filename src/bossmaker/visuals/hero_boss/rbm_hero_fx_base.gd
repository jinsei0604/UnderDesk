class_name RBMHeroFxBase
extends Node2D
## ヒーロー（hero_boss）のエフェクト1種類の土台（表示専用。戦闘の状態・乱数には触れない）。
## back（キャラの後ろ）・mid（味方より前・ボスより後ろ）・front（いちばん前）の層に部品を置き、advance(t) で時刻だけから見た目を決める。
## 座標は 640×360 の論理ドット（ステージの2分の1）。本体の絵は持たず、受け取るのは今のポーズ名・足元・味方の位置だけ。

var back: Node2D
var front: Node2D
## 味方より前・ボスより後ろの層。ボスの動きを隠したくない大きな効果はここへ置く。
var mid: Node2D
## 単体攻撃で、狙う相手が基準の位置（右手前の味方）からどれだけずれているか。setup() の前に入れる。
var focus_delta := Vector2.ZERO
## 基準の並びの4か所（味方の番号の順）に、今回の相手がいるか。いない所には当たりの効果を出さない。
var present: Array = [true, true, true, true]
var view := {}
var ctx := {}
var pose := "normal"
var foot := Vector2(390, 238)
var body_foot := Vector2(390, 238)
var targets: Array = []

func setup(back_layer: Node2D, front_layer: Node2D, target_points: Array) -> void:
	back = back_layer
	front = front_layer
	targets = target_points
	_build()

func _build() -> void:
	pass

## t 秒の状態を作る。view に結果（暗さ・カメラ・味方の反応・全画面処理）を入れる。
func advance(t: float, pose_name: String, foot_pos: Vector2, body_foot_pos: Vector2 = foot_pos) -> void:
	pose = pose_name
	foot = foot_pos
	body_foot = body_foot_pos
	view = {"dim": 0.0, "dim_col": Color(13.0 / 255, 15.0 / 255, 31.0 / 255), "shake": Vector2.ZERO,
		"allies": [{}, {}, {}, {}], "hero": {}, "post": {}, "rings": []}
	_step(t)
	_prewarm()

func _step(_t: float) -> void:
	pass

func anchor(which: String) -> Vector2:
	return RBMHeroFxAnchors.point(pose, which, body_foot)

func target_chest(i: int) -> Vector2:
	return Vector2(targets[i]) + Vector2(0, -22)

func batch(parent: Node, additive: bool = true) -> RBMHeroFxBatch:
	var b := RBMHeroFxBatch.new()
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		b.material = m
	parent.add_child(b)
	return b

func quad(parent: Node, rect: Rect2, shader_name: String, params: Dictionary = {}) -> ColorRect:
	var q := ColorRect.new()
	q.position = rect.position
	q.size = rect.size
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = RBMHeroFx.shader(shader_name)
	q.material = m
	q.visible = false
	sp(q, params)
	parent.add_child(q)
	return q

func ribbon(parent: Node, pal_hex: Array, params: Dictionary = {}) -> RBMHeroFxRibbon:
	var r := RBMHeroFxRibbon.new()
	var m := ShaderMaterial.new()
	m.shader = RBMHeroFx.shader("ribbon")
	r.material = m
	r.visible = false
	sp(r, {"pal": RBMHeroFx.pal(pal_hex)})
	sp(r, params)
	parent.add_child(r)
	return r

func sp(node: CanvasItem, params: Dictionary) -> void:
	var m := node.material as ShaderMaterial
	for k in params:
		m.set_shader_parameter(k, params[k])

func blast_quad(parent: Node, pal_a: Array, pal_b: Array, params: Dictionary = {}) -> ColorRect:
	var p := {"size": RBMHeroFx.WORLD.size, "pal_a": RBMHeroFx.pal(pal_a), "pal_b": RBMHeroFx.pal(pal_b)}
	p.merge(params, true)
	var q := quad(parent, RBMHeroFx.WORLD, "blast", p)
	# 色が付きうる範囲の計算に使う値（blast.gdshader の既定値と同じ）
	q.set_meta("blast_reach", Vector3(float(p.get("amp", 18.0)), float(p.get("k", 0.09)), float(p.get("glow_r", 40.0))))
	# 性能（2026-11-19）: 画面の半分の解像度で描いて2倍に拡大して重ねる（計算する位置は元と同じ。rbm_hero_fx_half_res.gd）
	RBMHeroFxHalfRes.wrap(parent, q)
	return q

func ring_quad(parent: Node, pal_hex: Array, params: Dictionary = {}) -> ColorRect:
	var p := {"size": RBMHeroFx.WORLD.size, "pal": RBMHeroFx.pal(pal_hex)}
	p.merge(params, true)
	return quad(parent, RBMHeroFx.WORLD, "ring", p)

## 世界座標 → ワールド矩形内の座標
func w(p: Vector2) -> Vector2:
	return p - RBMHeroFx.WORLD.position

## 帯の表示: 頭と尾の位置と不透明度。0以下なら隠す。
func show_ribbon(r: RBMHeroFxRibbon, on: bool, params: Dictionary = {}) -> void:
	r.visible = on
	if on:
		sp(r, params)

## 画面の屈折だけの衝撃波（輪を描かない）。
func refract_wave(center: Vector2, age: float, life: float, reach: float, speed: float, power: float) -> void:
	if age >= 0.0 and age < life:
		view["rings"].append(Vector4(center.x, center.y, reach * RBMHeroFx.burst(age, speed), power * (1.0 - age / life)))

func show_ring(q: ColorRect, center: Vector2, age: float, life: float, reach: float, thick: float, speed: float = 5.0, refract: float = 0.0) -> void:
	q.visible = age >= 0.0 and age < life
	if not q.visible:
		return
	var u := age / life
	var radius := reach * RBMHeroFx.burst(age, speed)
	sp(q, {"center": w(center), "radius": radius, "thick": thick * (1.0 - u * 0.75) + 0.8, "fade": 1.0 - RBMHeroFx.ramp(u, 0.55, 1.0)})
	if refract > 0.0:
		view["rings"].append(Vector4(center.x, center.y, radius, refract * (1.0 - u)))

## 揺れは大きな命中の時だけ、小さく短く。全部の揺れの強さは SHAKE_SCALE で一括して変えられる。
const SHAKE_SCALE := 0.3
const SPARK_DENSITY := 0.5

func hit_shake(age: float, power: float, freq: float = 95.0, life: float = 0.32) -> Vector2:
	if age < 0.0 or age > life:
		return Vector2.ZERO
	var k := (1.0 - age / life)
	k *= k
	return Vector2(cos(age * freq * 0.55), sin(age * freq * 0.7) * 0.6) * power * k * SHAKE_SCALE

func set_post(values: Dictionary) -> void:
	for k in values:
		var v: Variant = values[k]
		if view["post"].has(k) and (v is float) and (view["post"][k] is float):
			view["post"][k] = maxf(float(view["post"][k]), float(v))
		else:
			view["post"][k] = v

## 味方の被弾（のけぞり）。Codex の動きと同じ計算。
func ally_hits(t: float, events: Array, strength: float = 1.0) -> void:
	for ev in events:
		var a: float = t - float(ev[0])
		var i: int = ev[1]
		if a < 0.0:
			continue
		var f := RBMHeroFx.env(a, 0.0, 0.075, 0.095, 0.51) * strength
		var cur: Dictionary = view["allies"][i]
		cur["force"] = maxf(float(cur.get("force", 0.0)), f)
		if a < 0.11:
			cur["flash"] = maxf(float(cur.get("flash", 0.0)), 0.6 * (1.0 - RBMHeroFx.ramp(a, 0.02, 0.16)))

## 味方が爆風で跳ね上がる。
func ally_launch(t: float, at: float, dur: float, kick: float, roll: float) -> void:
	for i in range(4):
		var delay: float = [0.035, 0.09, 0.115, 0.16][i]
		var q: float = (t - (at + delay)) / dur
		if q <= 0.0 or q >= 1.0:
			continue
		var arc_h: float = 4.0 * q * (1.0 - q)
		var cur: Dictionary = view["allies"][i]
		cur["lift"] = arc_h * kick
		cur["back"] = arc_h * (8.0 + 3.0 * float(i % 2))
		cur["roll"] = float(i % 2 * 2 - 1) * roll * arc_h

func ally_light(power: float, col: Color, hero_power: float = -1.0) -> void:
	for i in range(4):
		view["allies"][i]["lit"] = power
		view["allies"][i]["lit_col"] = col
	view["hero"]["lit"] = power if hero_power < 0.0 else hero_power
	view["hero"]["lit_col"] = col

# --- 粒の部品 -------------------------------------------------------------

func sparks(b: RBMHeroFxBatch, o: Vector2, age: float, life: float, n: int, seed_: int, speed: float, head: Color, tail: Color, ang: float = 0.0, spread: float = TAU, grav: float = 120.0, wide: float = 1.8) -> void:
	if age < 0.0 or age > life * 1.05:
		return
	for i in range(int(n * SPARK_DENSITY)):
		var li := life * (0.45 + 0.55 * RBMHeroFx.r(i, seed_ + 1))
		var a := age - RBMHeroFx.r(i, seed_ + 2) * 0.03
		if a < 0.0 or a > li:
			continue
		var q := a / li
		var th := ang + (RBMHeroFx.r(i, seed_) - 0.5) * spread
		var sp_ := speed * (0.3 + 0.7 * RBMHeroFx.r(i, seed_ + 3))
		var dir := Vector2.from_angle(th)
		var k := 5.0
		var p := o + dir * sp_ * (1.0 - exp(-k * a)) / k + Vector2(0, grav * a * a)
		var v := dir * sp_ * exp(-k * a) + Vector2(0, 2.0 * grav * a)
		var length := clampf(v.length() * 0.05, 2.5, 60.0)
		var h := head
		h.a *= 1.0 - q * q
		var tl := tail
		tl.a = 0.0
		b.streak(p - v.normalized() * length, p, wide * (1.0 - q * 0.6), h, tl)

func shards(b: RBMHeroFxBatch, o: Vector2, age: float, life: float, n: int, seed_: int, speed: float, size_: float, lit: Color, dark: Color, grav: float = 220.0, ang: float = 0.0, spread: float = TAU) -> void:
	if age < 0.0 or age > life:
		return
	for i in range(n):
		var li := life * (0.55 + 0.45 * RBMHeroFx.r(i, seed_ + 1))
		if age > li:
			continue
		var q := age / li
		var th := ang + (RBMHeroFx.r(i, seed_) - 0.5) * spread
		var sp_ := speed * (0.35 + 0.65 * RBMHeroFx.r(i, seed_ + 3))
		var dir := Vector2.from_angle(th)
		var k := 3.4
		var p := o + dir * (22.0 + 46.0 * RBMHeroFx.r(i, seed_ + 7)) + dir * sp_ * (1.0 - exp(-k * age)) / k + Vector2(0, grav * age * age)
		var sz := size_ * (0.4 + 0.9 * RBMHeroFx.r(i, seed_ + 4)) * (1.0 - q * q) * RBMHeroFx.ramp(age, 0.0, 0.07)
		b.shard(p, sz, age * (4.0 + 8.0 * RBMHeroFx.r(i, seed_ + 5)) * (1 if i % 2 == 0 else -1), i + seed_, lit, dark)

func star(b: RBMHeroFxBatch, o: Vector2, s: float, n: int, seed_: int, length: float, wide: float, cols: Array) -> void:
	if s <= 0.0:
		return
	for layer in range(cols.size()):
		var k := 1.0 - float(layer) * 0.27
		var col: Color = cols[layer]
		var tip := col
		tip.a *= 0.75
		for i in range(n):
			var th := float(i) / n * TAU + (RBMHeroFx.r(i, seed_) - 0.5) * 0.5 + float(layer) * 0.09
			var long := 1.5 if i % 4 == 0 else 1.0
			var l := length * (0.42 + 0.7 * RBMHeroFx.r(i, seed_ + 1)) * long * k * s
			b.spike(o, Vector2.from_angle(th), l, wide * k * s * (1.0 if i % 4 != 0 else 1.5), col, tip)

## 集まってくる光の線。
func inward(b: RBMHeroFxBatch, o: Vector2, t: float, n: int, seed_: int, r0: float, r1: float, wide: float, col: Color, power: float, rate: float = 1.9) -> void:
	if power <= 0.0:
		return
	for i in range(int(n * SPARK_DENSITY)):
		var q := fmod(t * rate * (0.7 + 0.6 * RBMHeroFx.r(i, seed_ + 1)) + RBMHeroFx.r(i, seed_), 1.0)
		var th := RBMHeroFx.r(i, seed_ + 2) * TAU + q * 0.7
		var rad := lerpf(r1, r0, q * q)
		var dir := Vector2.from_angle(th)
		var length := lerpf(8.0, 64.0, q * q)
		var c := col
		c.a *= sin(q * PI) * power
		var tl := col
		tl.a = 0.0
		b.streak(o + dir * (rad + length), o + dir * rad, wide, c, tl)

## 立ち上る火の粉。
func embers(b: RBMHeroFxBatch, region: Rect2, t: float, n: int, seed_: int, rise: float, col: Color, power: float, size_: float = 2.0, sway: float = 12.0) -> void:
	if power <= 0.0:
		return
	for i in range(n):
		var q := fmod(t * (0.35 + 0.4 * RBMHeroFx.r(i, seed_ + 1)) + RBMHeroFx.r(i, seed_), 1.0)
		var p := Vector2(region.position.x + RBMHeroFx.r(i, seed_ + 2) * region.size.x, region.end.y - q * rise - (1.0 - RBMHeroFx.r(i, seed_ + 3)) * region.size.y)
		p.x += sin(t * 2.0 + float(i)) * sway
		var c := col
		c.a *= sin(q * PI) * power
		b.dot_px(p, size_ * (0.6 + RBMHeroFx.r(i, seed_ + 4)), c)

## 稲妻（枝分かれあり）。seed を変えると形が変わる。
func arc(b: RBMHeroFxBatch, a: Vector2, c: Vector2, seed_: int, wide: float, col: Color, core: Color, segs: int = 9, amp: float = 0.2, branch: bool = true) -> void:
	var d := c - a
	var nv := Vector2(-d.y, d.x).normalized()
	var length := d.length()
	var prev := a
	for i in range(1, segs + 1):
		var u := float(i) / segs
		var p := a + d * u
		if i < segs:
			p += nv * (RBMHeroFx.r(i, seed_) - 0.5) * 2.0 * amp * length * sin(u * PI)
		b.line(prev, p, wide * 2.2, col, col)
		b.line(prev, p, wide, core, core)
		if branch and i % 3 == 1 and i < segs:
			var th := d.angle() + (RBMHeroFx.r(i, seed_ + 5) - 0.5) * 2.4
			arc(b, p, p + Vector2.from_angle(th) * length * 0.3, seed_ + i * 7, wide * 0.6, col, core, 4, amp, false)
		prev = p

## 飛び散る岩。
func rocks(b: RBMHeroFxBatch, o: Vector2, age: float, life: float, n: int, seed_: int, speed: float, size_: float, up: float = 0.0) -> void:
	shards(b, o + Vector2(0, -up), age, life, n, seed_, speed, size_, Color("#6b6880"), Color("#2c2a3a"), 360.0, -PI * 0.5, PI * 1.05)

## 爆発の玉を作る。center から楕円に広がり、外側ほど冷える。blue は外側を pal_b にする割合。
func blobs(center: Vector2, age: float, n: int, seed_: int, rx: float, ry: float, base_r: float, up: float, cooling: float, blue: float, speed: float = 7.5) -> PackedVector4Array:
	var out := PackedVector4Array()
	var ex := RBMHeroFx.burst(age, speed)
	for i in range(n):
		var ang := RBMHeroFx.r(i, seed_) * TAU
		var dist := pow(RBMHeroFx.r(i, seed_ + 1), 0.62)
		var rise := age * age * 26.0 * (0.4 + RBMHeroFx.r(i, seed_ + 2))
		var p := center + Vector2(cos(ang) * rx * dist, sin(ang) * ry * dist - up * dist * (0.4 + RBMHeroFx.r(i, seed_ + 5))) * ex + Vector2(0, -rise)
		var rad := base_r * (0.42 + 0.85 * RBMHeroFx.r(i, seed_ + 3)) * pow(ex, 0.55) * (1.0 + age * 0.22)
		var heat := clampf(1.08 - dist * 0.46 - age * cooling * (0.7 + 0.6 * RBMHeroFx.r(i, seed_ + 4)), 0.02, 1.0)
		if RBMHeroFx.r(i, seed_ + 6) < blue * smoothstep(0.35, 0.95, dist):
			heat = -heat
		out.append(Vector4(p.x - RBMHeroFx.WORLD.position.x, p.y - RBMHeroFx.WORLD.position.y, rad, heat))
	return out

func show_blast(q: ColorRect, data: PackedVector4Array, age: float, params: Dictionary) -> void:
	q.visible = true
	var p := {"blobs": data, "count": data.size(), "flow": age * 2.4}
	p.merge(params, true)
	var area := blast_area(q, data)
	if area.size.x <= 0.0 or area.size.y <= 0.0:
		q.visible = false
		return
	q.position = RBMHeroFx.WORLD.position + area.position
	q.size = area.size
	p["origin"] = area.position
	p["size"] = area.size
	sp(q, p)

## 爆炎の矩形のうち、色が付きうる範囲（ワールド矩形内の座標）。性能のため（2026-11-10）、矩形をこの範囲へ縮めて描く。
## blast.gdshader は、玉の距離場 d0 が glow_r*4+amp 以上の所では必ず透明を出す。d0 は一番近い玉までの距離から
## log(玉の数)/k より小さくならないので、全部の玉から m 以上離れた所は描かなくても結果は同じ（見た目は変わらない）。
## 遠い所の距離は 260 で頭打ちになり、玉が多いと画面全体に薄い光が残ることがある。その時は縮めない（今までどおり全体）。
func blast_area(q: ColorRect, data: PackedVector4Array) -> Rect2:
	var full := Rect2(Vector2.ZERO, RBMHeroFx.WORLD.size)
	var n := data.size()
	if n == 0:
		return Rect2()
	if n > 48:
		return full
	var reach: Vector3 = q.get_meta("blast_reach", Vector3.ZERO)
	var k := reach.y
	if k <= 0.0:
		return full
	var limit := exp(-k * (reach.z * 4.0 + reach.x)) - 1e-6
	if limit <= 0.0:
		return full
	var m := log(float(n) / limit) / k
	if m > 260.0:
		return full
	# 2px格子への丸め・補間の誤差のぶんの余白
	m += 4.0
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in mini(n, 48):
		var b := data[i]
		var e := b.z + m
		lo = lo.min(Vector2(b.x - e, b.y - e))
		hi = hi.max(Vector2(b.x + e, b.y + e))
	lo = lo.floor().max(full.position)
	hi = hi.ceil().min(full.end)
	if hi.x <= lo.x or hi.y <= lo.y:
		return Rect2()
	return Rect2(lo, hi - lo)


# --- 焼いた本を使う部品（2026-12-26） ---------------------------------------

const _BG_NODE := "FullScreenBattleBackground"
var _bg_tex: Texture2D
var _bg_shift := Vector2.ZERO

## 今の戦闘の背景の絵と、このエフェクトの原点が背景の絵のどこか（ドット）
func stage_bg() -> Texture2D:
	if _bg_tex != null:
		return _bg_tex
	var n: Node = back
	while n != null:
		var st: Variant = n.get("_stage")
		if st is Control and is_instance_valid(st):
			var node := (st as Control).get_node_or_null(_BG_NODE) as TextureRect
			if node != null:
				_bg_tex = node.texture
			var off: Variant = n.get("_offset")
			if off is Vector2:
				_bg_shift = (off as Vector2) * 0.5
			break
		n = n.get_parent()
	if _bg_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
		img.fill(Color(0.2, 0.18, 0.2))
		_bg_tex = ImageTexture.create_from_image(img)
	return _bg_tex

func _mat(shader_name: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = RBMFxBook.shader(shader_name)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

## 焼いた爆発・煙・噴火・しぶき。fire は9色、smoke は7色（暗→明）
func book_quad(parent: Node, book: String, fire: Array = RBMFxBook.FIRE, smoke: Array = RBMFxBook.ASH, params: Dictionary = {}) -> ColorRect:
	if book == "dust_back" or book == "dust_front":
		return _dust_quad(parent, book, fire, smoke, params)
	var info: Dictionary = RBMFxBook.BOOKS[book]
	var q := ColorRect.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.visible = false
	var p := {"book": RBMFxBook.tex(book), "cell": info["cell"], "cols": float(info["cols"]), "count": float(info["count"]), "fire": RBMHeroFx.pal(fire), "smoke": RBMHeroFx.pal(smoke)}
	p.merge(params, true)
	q.material = _mat("book", p)
	q.set_meta("book", book)
	parent.add_child(q)
	_warm.append(q)
	return q

## base_pos: 床の中心（空中の本は爆発の中心）。scale_: 絵1画素が何ドットか。age: 爆発してからの秒。
## opt: speed(計算の時間の速さ) start(当たった瞬間にもう進んでいる秒。ヒットストップの間の絵) kick(出だしを先へ飛ばす秒) erode fade heat cover light flip stretch(Vector2) など。0秒より前・終わった後は消す
func show_book(q: ColorRect, base_pos: Vector2, scale_: float, age: float, opt: Dictionary = {}) -> void:
	var fade := float(opt.get("fade", 1.0))
	var erode := float(opt.get("erode", 0.0))
	if age < 0.0 or fade <= 0.0 or erode >= 1.0 or scale_ <= 0.0:
		q.visible = false
		return
	if q.has_meta("dust"):
		_show_dust(q, base_pos, scale_, age, opt)
		return
	var book := str(q.get_meta("book"))
	var info: Dictionary = RBMFxBook.BOOKS[book]
	var sim := float(opt["sim"]) if opt.has("sim") else age * float(opt.get("speed", 1.0)) + float(opt.get("start", 0.0)) + float(opt.get("kick", 0.0)) * (1.0 - exp(-age * 38.0))
	var stretch: Vector2 = opt.get("stretch", Vector2.ONE)
	var size := Vector2(info["cell"]) * scale_ * stretch
	var flip := bool(opt.get("flip", false))
	var x := float(info["x"])
	if flip:
		x = 1.0 - x
	q.visible = true
	q.size = size
	q.position = base_pos - Vector2(size.x * x, size.y * float(info["base"]))
	var p := {"frame": float(opt["frame"]) if opt.has("frame") else RBMFxBook.frame_at(book, sim), "fade": fade, "erode": erode, "flip": 1.0 if flip else 0.0}
	for k in opt:
		if k in ["heat", "heat_cut", "cover", "light", "light_add", "grain", "warp", "halo", "halo_col", "under", "seed", "tail", "foot", "lit", "lit_k", "shade"]:
			p[k] = opt[k]
	sp(q, p)

## 床の土煙（奥の半分 dust_back／手前の半分 dust_front）。中身の無い四角を持ち手にして、その中に煙の粒の層を入れる
func _dust_quad(parent: Node, book: String, fire: Array, smoke: Array, params: Dictionary) -> ColorRect:
	var h := ColorRect.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.color = Color(0, 0, 0, 0)
	h.visible = false
	h.set_meta("book", book)
	h.set_meta("dust_seed", int(float(params.get("seed", 1.0)) * 17.0) + 300)
	parent.add_child(h)
	var pf := puff_layer(h, fire, smoke)
	sp(pf, {"soft": 0.55})
	h.set_meta("dust", pf)
	return h

## 小さな煙の粒が床を這って輪に広がる。縁ほど多く、外へ滑りながら平たくふくらみ、1つずつ別の間で薄れる。手前の粒は足元だけに掛かる高さ
func _show_dust(q: ColorRect, c: Vector2, k: float, age: float, opt: Dictionary) -> void:
	var pf: RBMFxSprites = q.get_meta("dust")
	q.size = Vector2.ZERO
	var sd := int(q.get_meta("dust_seed"))
	var near := str(q.get_meta("book")) == "dust_front"
	var a := age * float(opt.get("speed", 1.0)) + 0.35 * float(opt.get("start", 0.0))
	var er := float(opt.get("erode", 0.0))
	var li := clampf(float(opt.get("light", 0.9)) + 0.8 * float(opt.get("light_add", 0.0)), 0.3, 1.25)
	var fade := float(opt.get("fade", 1.0))
	var n := int(clampf(16.0 + 15.0 * k, 16.0, 54.0))
	var melt: bool = q.get_meta("dust_melt", false)
	q.visible = true
	pf.reset()
	for i in range(n):
		var s := (float(i) + 0.9 * RBMHeroFx.r(i, sd)) / float(n)
		var th := (s if near else 1.0 - s) * PI * 0.5
		var b := a - 0.06 * RBMHeroFx.r(i, sd + 1)
		var u := b / (0.50 + 0.62 * RBMHeroFx.r(i, sd + 2))
		if b <= 0.0 or u >= 1.0:
			continue
		var out := lerpf(0.40 if near else 0.30, 1.0, pow(RBMHeroFx.r(i, sd + 3), 0.6)) * (1.0 - (0.52 if near else 0.75) * exp(-5.0 * b))
		var p := c + Vector2(cos(th) * (-1.0 if i % 2 == 0 else 1.0) * 106.0, sin(th) * (36.0 if near else -28.0)) * k * out
		var tall := RBMHeroFx.r(i, sd + 4) * RBMHeroFx.r(i, sd + 5)
		p.y -= (2.0 + (12.0 if near else 26.0) * tall) * sqrt(k) * (0.3 + 0.7 * u)
		var size_ := (11.0 + 13.0 * RBMHeroFx.r(i, sd + 6)) * (0.68 + 0.42 * k) * (0.30 + 1.0 * sqrt(u)) * (1.0 if near else 1.25)
		if melt:
			# 登場・撃破: 小さな玉に割れる後半のコマを使わず、ふくらんだまま透けて消える
			pf.add(p, size_ * 1.55, clampi(int((0.12 + 0.34 * u) * 32.0), 0, 31), Color(0.0, 0.0, li * 0.5 * (0.84 + 0.26 * RBMHeroFx.r(i, sd + 7)), fade * 0.94 * (1.0 - smoothstep(0.34, 1.0, u)) * (1.0 - smoothstep(0.10, 1.0, er))), RBMHeroFx.r(i, sd + 8) < 0.5, (RBMHeroFx.r(i, sd + 9) - 0.5) * 1.1, Vector2(1.38, 0.84))
			continue
		var gone := clampf(smoothstep(0.30, 1.0, u) * 0.80 + er * 0.55, 0.0, 0.95)
		pf.add(p, size_ * 1.5, clampi(int((0.22 + 0.76 * u) * 32.0), 0, 31), Color(0.0, gone, li * 0.5 * (0.84 + 0.26 * RBMHeroFx.r(i, sd + 7)), fade * (1.0 - 0.55 * smoothstep(0.45, 1.0, u))), RBMHeroFx.r(i, sd + 8) < 0.5, (RBMHeroFx.r(i, sd + 9) - 0.5) * 1.1, Vector2(1.38, 0.84))
	pf.commit()
	sp(pf, {"lit": opt.get("lit", Vector3.ZERO), "lit_k": float(opt.get("lit_k", 0.0))})

## 飛ぶ物・落ちる物が引く炎（くり返す）。head: 炎の元の位置、dir: 進む向き。元の丸みがいちばん明るく、後ろへ流れて煙になる
func show_flame(q: ColorRect, head: Vector2, dir: Vector2, scale_: float, t: float, opt: Dictionary = {}) -> void:
	var info: Dictionary = RBMFxBook.BOOKS["flame"]
	var o := opt.duplicate()
	o["frame"] = fposmod(t * 40.0 * float(opt.get("rate", 1.0)) + float(opt.get("phase", 0.0)), float(info["count"]))
	if not o.has("tail"):
		o["tail"] = 1.0
	show_book(q, head, scale_, 0.0, o)
	if q.visible:
		q.pivot_offset = Vector2(q.size.x * 0.5, q.size.y * float(info["base"]))
		q.rotation = dir.angle() - PI * 0.5
		sp(q, {"loop_n": float(info["count"])})

## はじけ飛ぶ溶岩のしずく（液体の層へ）。出どころを散らし、出る時刻もずらす（1点から放射状に出て花や星の形に見えないように）
func drops(lq: RBMFxLiquid, o: Vector2, age: float, n: int, seed_: int, opt: Dictionary = {}) -> void:
	if age <= 0.0:
		return
	var speed := float(opt.get("speed", 480.0))
	var size_ := float(opt.get("size", 5.0))
	var life := float(opt.get("life", 1.0))
	var grav := float(opt.get("grav", 720.0))
	var spread := float(opt.get("spread", PI * 1.1))
	var area: Vector2 = opt.get("area", Vector2(40, 14))
	var floor_y := float(opt.get("floor", o.y + 44.0))
	for k in range(n):
		var a := age - 0.10 * RBMHeroFx.r(k, seed_ + 7)
		var li := life * (0.5 + 0.5 * RBMHeroFx.r(k, seed_))
		if a <= 0.02 or a > li:
			continue
		var side := RBMHeroFx.r(k, seed_ + 1) - 0.5
		var th := -PI * 0.5 + side * spread
		var v0 := Vector2.from_angle(th) * speed * (0.25 + 0.85 * RBMHeroFx.r(k, seed_ + 2))
		var p := o + Vector2(side * area.x * 2.0 + (RBMHeroFx.r(k, seed_ + 3) - 0.5) * area.x, (RBMHeroFx.r(k, seed_ + 4) - 0.5) * area.y * 2.0) + v0 * a + Vector2(0, grav * 0.5 * a * a)
		if p.y > floor_y:
			continue
		var q := a / li
		lq.add(p, size_ * (0.35 + 0.95 * pow(RBMHeroFx.r(k, seed_ + 5), 2.0)) * (1.0 - q * q * q) * minf(1.0, a / 0.05), 1.0 - 0.75 * q, 0.0, (v0 + Vector2(0, grav * a)) * float(opt.get("stretch", 0.016)))

## 小さな当たりの爆発（空中の爆発を小さく使う）。i ごとに形を変える
func pop_quad(parent: Node, i: int = 0, fire: Array = RBMFxBook.FIRE, smoke: Array = RBMFxBook.ASH, params: Dictionary = {}) -> ColorRect:
	var p := {"seed": 1.0 + i * 1.7, "halo": 0.6}
	p.merge(params, true)
	return book_quad(parent, "air_a" if i % 2 == 0 else "air_b", fire, smoke, p)

func show_pop(q: ColorRect, p: Vector2, scale_: float, age: float, opt: Dictionary = {}) -> void:
	var life := float(opt.get("life", 0.62))
	if age < 0.0 or age > life:
		q.visible = false
		return
	var o := {"speed": 1.9, "start": 0.05, "heat": 1.0 - 0.7 * smoothstep(life * 0.3, life * 0.75, age), "erode": smoothstep(life * 0.42, life, age), "light": 0.85}
	o.merge(opt, true)
	show_book(q, p + Vector2(0, -age * 14.0), scale_, age, o)

## 岩（回る）の層
func rock_layer(parent: Node, rock: Array = RBMFxBook.ROCK, fire: Array = RBMFxBook.FIRE) -> RBMFxSprites:
	var s := RBMFxSprites.new()
	s.cell = Vector2(40, 40)
	s.cols = 24
	s.tex_size = Vector2(960, 240)
	s.material = _mat("rocks", {"book": RBMFxBook.tex("rocks"), "rock": RBMHeroFx.pal(rock), "fire": RBMHeroFx.pal(fire)})
	parent.add_child(s)
	_warm.append(s)
	return s

## 小さな火と煙の粒の層
func puff_layer(parent: Node, fire: Array = RBMFxBook.FIRE, smoke: Array = RBMFxBook.ASH) -> RBMFxSprites:
	var s := RBMFxSprites.new()
	s.cell = Vector2(64, 64)
	s.cols = 8
	s.tex_size = Vector2(512, 256)
	s.material = _mat("puffs", {"book": RBMFxBook.tex("puff"), "fire": RBMHeroFx.pal(fire), "smoke": RBMHeroFx.pal(smoke)})
	parent.add_child(s)
	_warm.append(s)
	return s

## 火と煙の粒を1つ。u: 0〜1（燃えてから消えるまで）
func book_puff(pf: RBMFxSprites, p: Vector2, size_: float, u: float, i: int, heat: float = 1.0, light: float = 1.0, fade: float = 1.0) -> void:
	if u < 0.0 or u >= 1.0 or fade <= 0.0:
		return
	pf.add(p, size_, clampi(int(u * 32.0), 0, 31), Color(clampf(heat * 0.5, 0.0, 1.0), smoothstep(0.55, 1.0, u) * 0.85, clampf(light * 0.5, 0.0, 1.0), fade), i % 2 == 1, float(i % 4) * PI * 0.5)

func book_rock(rk: RBMFxSprites, p: Vector2, size_: float, i: int, spin: float, cracks: float = 1.0, glow: float = 0.0, light: float = 1.0, fade: float = 1.0) -> void:
	if fade <= 0.0 or size_ <= 0.5:
		return
	rk.add(p, size_ * 1.25, (i % 6) * 24 + posmod(int(spin * 24.0), 24), Color(clampf(cracks, 0.0, 1.0), clampf(glow, 0.0, 1.0), clampf(light * 0.5, 0.0, 1.0), fade), i % 2 == 1)

## 床を跳ねる岩。床の上の向きへ飛び、落ちて2回弾んで止まり、やがて消える。大きい岩は火と煙の尾を引く。
## opt: speed up size grav hot(割れ目) glow(赤熱) life trail(尾の長さ秒) spread(0〜1、奥行き) shadow(RBMHeroFxBatch) dir(片側だけへ飛ばす -1/1) y0(出る高さ)
func debris(rk: RBMFxSprites, pf: RBMFxSprites, o: Vector2, age: float, n: int, seed_: int, opt: Dictionary = {}) -> void:
	if age < 0.0:
		return
	var speed := float(opt.get("speed", 150.0))
	var up := float(opt.get("up", 330.0))
	var size_ := float(opt.get("size", 12.0))
	var g := float(opt.get("grav", 760.0))
	var life := float(opt.get("life", 1.6))
	var trail := float(opt.get("trail", 0.0))
	var hot := float(opt.get("hot", 1.0))
	var glow := float(opt.get("glow", 0.0))
	var dir := float(opt.get("dir", 0.0))
	var y0 := float(opt.get("y0", 0.0))
	var sh: RBMHeroFxBatch = opt.get("shadow")
	var area: Vector2 = opt.get("area", Vector2(26, 9))
	var age0 := age
	var o0 := o
	for i in range(n):
		age = age0 - 0.07 * RBMHeroFx.r(i, seed_ + 11)
		if age <= 0.015:
			continue
		var li := life * (0.7 + 0.3 * RBMHeroFx.r(i, seed_ + 9))
		if age > li:
			continue
		var th := RBMHeroFx.r(i, seed_) * TAU
		var big := pow(RBMHeroFx.r(i, seed_ + 4), 2.2)
		var sz := size_ * (0.32 + 0.9 * big) * minf(1.0, age / 0.06)
		var sp_ := speed * (0.35 + 0.85 * RBMHeroFx.r(i, seed_ + 1)) * (1.15 - 0.4 * big)
		var vx := cos(th) * sp_
		if dir != 0.0:
			vx = absf(vx) * dir
		var vz := sin(th) * sp_ * float(opt.get("spread", 1.0))
		o = o0 + Vector2(cos(th) * area.x, sin(th) * area.y) * (0.4 + 0.6 * RBMHeroFx.r(i, seed_ + 12))
		var vy := up * (0.4 + 0.8 * RBMHeroFx.r(i, seed_ + 2)) * (1.1 - 0.35 * big)
		var s: Array = _fly(age, vy, g, y0)
		var run: float = s[1]
		var p := o + Vector2(vx * run, vz * run * 0.32)
		var h: float = s[0]
		var spin := RBMHeroFx.r(i, seed_ + 5) + float(s[2]) * (1.0 + 2.2 * RBMHeroFx.r(i, seed_ + 6)) * signf(vx + 0.01)
		var fade := 1.0 - smoothstep(li * 0.8, li, age)
		if sh != null and h > 1.0:
			var w_ := sz * 0.5 * clampf(1.0 - h / 260.0, 0.35, 1.0)
			sh.quad(p + Vector2(-w_, -1), p + Vector2(w_, -1), p + Vector2(w_, 1), p + Vector2(-w_, 1), Color(0.03, 0.02, 0.02, 0.5), Color(0.03, 0.02, 0.02, 0.5), Color(0.03, 0.02, 0.02, 0.5), Color(0.03, 0.02, 0.02, 0.5))
		if trail > 0.0 and big > float(opt.get("trail_min", 0.25)) and pf != null:
			var step := float(opt.get("trail_step", 0.030))
			var k := int(age / step)
			for j in range(maxi(0, k - int(trail / step)), k + 1):
				var tb := j * step
				if tb > float(s[3]) or tb > float(opt.get("trail_to", 99.0)):
					break
				var s2: Array = _fly(tb, vy, g, y0)
				var u := (age - tb) / trail
				var pp := o + Vector2(vx * float(s2[1]), vz * float(s2[1]) * 0.32 - float(s2[0]) - u * 9.0)
				book_puff(pf, pp + Vector2(RBMHeroFx.r(j, i + 3) - 0.5, RBMHeroFx.r(j, i + 5) - 0.5) * sz * 0.4, sz * (1.1 + 1.6 * u) * float(opt.get("trail_wide", 1.0)), u, i * 7 + j, 1.0 - 0.85 * smoothstep(0.15, 0.7, tb))
		book_rock(rk, p + Vector2(0, -h - sz * 0.32), sz, i + seed_, spin, hot * (1.0 - smoothstep(0.5, 1.5, age)), glow * (1.0 - smoothstep(0.1, 0.8, age)), 1.0, fade)

## 高さ・進んだ割合（弾むたびに遅くなる時間）・回転の量・最初の着地の時刻
func _fly(age: float, vy: float, g: float, y0: float, hop: float = 0.32) -> Array:
	var t1 := (vy + sqrt(vy * vy + 2.0 * g * y0)) / g
	if age <= t1:
		return [maxf(0.0, y0 + vy * age - 0.5 * g * age * age), age, age, t1]
	var a := age - t1
	var v2 := vy * hop
	var t2 := 2.0 * v2 / g
	if a <= t2:
		return [maxf(0.0, v2 * a - 0.5 * g * a * a), t1 + a * 0.5, t1 + a * 0.6, t1]
	var a3 := a - t2
	var v3 := v2 * 0.3
	var t3 := 2.0 * v3 / g
	if a3 <= t3:
		return [maxf(0.0, v3 * a3 - 0.5 * g * a3 * a3), t1 + t2 * 0.5 + a3 * 0.25, t1 + t2 * 0.6 + a3 * 0.2, t1]
	return [0.0, t1 + t2 * 0.5 + t3 * 0.25, t1 + t2 * 0.6 + t3 * 0.2, t1]

## 割れて跳ね上がる床（背景の床の絵がそのまま割れる）
func slab_quad(parent: Node, book: String, fire: Array = RBMFxBook.FIRE, rock_pal: Array = RBMFxBook.ROCK) -> ColorRect:
	var info: Dictionary = RBMFxBook.BOOKS[book]
	var q := ColorRect.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.visible = false
	q.material = _mat("slab", {"map": RBMFxBook.tex(book), "hot": RBMFxBook.tex(book + "_heat"), "bg": stage_bg(), "cell": info["cell"], "cols": float(info["cols"]), "fire": RBMHeroFx.pal(fire), "rock": RBMHeroFx.pal(rock_pal)})
	q.set_meta("book", book)
	parent.add_child(q)
	_warm.append(q)
	return q

## opt: speed heat fade lit(Color) flip unit。暗さは今の view["dim"] に合わせる（先に dim を決めておく）
func show_slab(q: ColorRect, center: Vector2, age: float, opt: Dictionary = {}) -> void:
	var fade := float(opt.get("fade", 1.0))
	if age < 0.0 or fade <= 0.0:
		q.visible = false
		return
	var book := str(q.get_meta("book"))
	var info: Dictionary = RBMFxBook.BOOKS[book]
	var unit := float(opt.get("unit", 1.0))
	var size := Vector2(info["cell"]) * unit
	q.visible = true
	q.size = size
	q.position = (center - Vector2(size.x * 0.5, size.y * float(info["base"]))).floor()
	var dc: Color = view.get("dim_col", Color.BLACK)
	var lit: Color = opt.get("lit", Color.BLACK)
	sp(q, {"frame": floorf(RBMFxBook.frame_at(book, age * float(opt.get("speed", 1.0)) + float(opt.get("start", 0.0)))), "origin": q.position + _bg_shift, "unit": unit, "flip": 1.0 if bool(opt.get("flip", false)) else 0.0,
		"heat": float(opt.get("heat", 1.0)), "fade": fade, "dim": float(view.get("dim", 0.0)), "dim_col": Vector3(dc.r, dc.g, dc.b), "lit": Vector3(lit.r, lit.g, lit.b)})

## 爆発の光が床と壁の絵を照らす層（いちばん後ろに置く）
func light_quad(parent: Node, horizon: float = 176.0, params: Dictionary = {}) -> ColorRect:
	var bg := stage_bg()
	var q := ColorRect.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.visible = false
	q.position = -_bg_shift - Vector2(16, 16)
	q.size = Vector2(672, 392)
	var p := {"bg": bg, "horizon": horizon, "origin": Vector2(-16, -16), "size": q.size}
	p.merge(params, true)
	q.material = _mat("stage_light", p)
	parent.add_child(q)
	_warm.append(q)
	return q

## lights: [[床の上の位置, 高さ, 大きさ, 色, 強さ], ...]（6つまで） waves: [[中心, 半径, 強さ], ...]（3つまで。床を走る光の輪）
func show_lights(q: ColorRect, lights: Array, waves: Array = [], opt: Dictionary = {}) -> void:
	var la := PackedVector4Array()
	var ca := PackedVector4Array()
	for l in lights:
		if float(l[4]) <= 0.004 or la.size() >= 6:
			continue
		var p: Vector2 = Vector2(l[0]) + _bg_shift
		var c: Color = l[3]
		la.append(Vector4(p.x, p.y, float(l[1]), float(l[2])))
		ca.append(Vector4(c.r, c.g, c.b, 1.0) * float(l[4]))
	var wa := PackedVector4Array()
	for v in waves:
		if float(v[2]) <= 0.004 or wa.size() >= 3:
			continue
		var p2: Vector2 = Vector2(v[0]) + _bg_shift
		wa.append(Vector4(p2.x, p2.y, float(v[1]), float(v[2])))
	q.visible = la.size() + wa.size() > 0
	if not q.visible:
		return
	var n := la.size()
	var m := wa.size()
	while la.size() < 6:
		la.append(Vector4.ZERO)
		ca.append(Vector4.ZERO)
	while wa.size() < 3:
		wa.append(Vector4.ZERO)
	var p3 := {"lights": la, "cols": ca, "count": n, "waves": wa, "wave_count": m}
	p3.merge(opt, true)
	sp(q, p3)

## キャラと同じ大きさのドットで描く、線・粒の層（front などの層に足す）
func pixel_batch(parent: Node2D, additive: bool = true) -> RBMHeroFxBatch:
	var layer_ := RBMFxPixelLayer.make(parent, additive)
	var b := RBMHeroFxBatch.new()
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		b.material = m
	layer_.canvas.add_child(b)
	layer_.batches.append(b)
	_warm.append(b)
	return b

## どろっとした溶岩のしずく（輪郭線を付けず、暗い外側→赤→橙→黄の芯。飛ぶ向きに伸びる）
func globs(b: RBMHeroFxBatch, o: Vector2, age: float, life: float, n: int, seed_: int, speed: float, size_: float, ang: float = -PI * 0.5, spread: float = PI, grav: float = 420.0, cols: Array = ["#8c2410", "#e0601a", "#ffc24a", "#fff0b0"]) -> void:
	if age < 0.0 or age > life:
		return
	var c0 := Color(str(cols[0])); var c1 := Color(str(cols[1])); var c2 := Color(str(cols[2])); var c3 := Color(str(cols[3]))
	for i in range(n):
		var li := life * (0.55 + 0.45 * RBMHeroFx.r(i, seed_ + 6))
		var a := age - RBMHeroFx.r(i, seed_ + 7) * 0.05
		if a <= 0.0 or a > li:
			continue
		var th := ang + (RBMHeroFx.r(i, seed_) - 0.5) * spread
		var v := speed * (0.3 + 0.8 * RBMHeroFx.r(i, seed_ + 1))
		var vel := Vector2.from_angle(th) * v * exp(-1.1 * a) + Vector2(0, grav * a)
		var p := o + Vector2.from_angle(th) * v * (1.0 - exp(-1.1 * a)) / 1.1 + Vector2(0, 0.5 * grav * a * a)
		var q := a / li
		var sz := size_ * (0.45 + 0.9 * pow(RBMHeroFx.r(i, seed_ + 2), 1.7)) * (1.0 - q * q * 0.8)
		var tail := vel.limit_length(420.0) * 0.022 + vel.normalized() * sz * 0.6
		var cool := smoothstep(0.35, 1.0, q)
		b.line(p - tail, p, sz * 1.2, Color(c0, 0.0).lerp(c0, 0.75), c0.lerp(c1, 1.0 - cool))
		b.line(p - tail * 0.55, p + vel.normalized() * sz * 0.35, sz * 0.95, c0, c1.lerp(c0, cool))
		if sz > 1.2:
			b.line(p - tail * 0.2, p + vel.normalized() * sz * 0.2, sz * 0.55, c1.lerp(c0, cool), c2.lerp(c1, cool))
		if sz > 2.2 and cool < 0.5:
			b.dot_px(p - Vector2(0.5, 0.5), 1.0, c3)

# --- 波・斬撃・光の輪・光の柱（2026-12-26） -------------------------------------

func _fx_rect(parent: Node, shader_name: String, params: Dictionary) -> ColorRect:
	var q := ColorRect.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.visible = false
	q.material = _mat(shader_name, params)
	parent.add_child(q)
	_warm.append(q)
	return q

## 衝撃の波（pal は暗→明の5色）
func wave_quad(parent: Node, colors: Array, params: Dictionary = {}) -> ColorRect:
	var p := {"pal": RBMHeroFx.pal(colors)}
	p.merge(params, true)
	return _fx_rect(parent, "wave", p)

## opt: reach(どこまで) speed life lead trail squash power dir arc
func show_wave(q: ColorRect, c: Vector2, age: float, opt: Dictionary = {}) -> void:
	var life := float(opt.get("life", 0.6))
	q.visible = age >= 0.0 and age < life
	if not q.visible:
		return
	var u := age / life
	var r := float(opt.get("from", 0.0)) + float(opt.get("reach", 200.0)) * (1.0 - exp(-age * float(opt.get("speed", 5.0))))
	var sq := float(opt.get("squash", 0.32))
	var half := Vector2(r + 14.0, (r + 14.0) * sq + 4.0)
	q.position = (c - half).floor()
	q.size = (half * 2.0).ceil()
	sp(q, {"size": q.size, "center": c - q.position, "radius": r, "squash": sq, "lead": float(opt.get("lead", 3.0)) * (1.0 - 0.6 * u), "trail": minf(float(opt.get("trail", 30.0)) * (0.5 + u), r), "power": float(opt.get("power", 1.0)) * (1.0 - smoothstep(0.35, 1.0, u)), "dir": float(opt.get("dir", 0.0)), "arc": float(opt.get("arc", 7.0))})

## 斬撃（pal は暗→明の6色）。show_slash の arcs: [[中心, 半径, 太さ, 始まりの角, 終わりの角], ...]（6本まで）
func slash_quad(parent: Node, colors: Array, params: Dictionary = {}) -> ColorRect:
	var p := {"pal": RBMHeroFx.pal(colors)}
	p.merge(params, true)
	return _fx_rect(parent, "slash", p)

func show_slash(q: ColorRect, arcs: Array, age: float, opt: Dictionary = {}) -> void:
	var life := float(opt.get("life", 0.42))
	q.visible = age >= 0.0 and age < life and not arcs.is_empty()
	if not q.visible:
		return
	var lo := Vector2(1e6, 1e6)
	var hi := Vector2(-1e6, -1e6)
	for a in arcs:
		for k in range(7):
			var th := lerpf(float(a[3]), float(a[4]), k / 6.0)
			var pt: Vector2 = Vector2(a[0]) + Vector2.from_angle(th) * float(a[1])
			lo = lo.min(pt)
			hi = hi.max(pt)
	q.position = (lo - Vector2(24, 24)).floor()
	q.size = (hi - lo + Vector2(48, 48)).ceil()
	var va := PackedVector4Array()
	var vb := PackedVector2Array()
	for i in range(6):
		if i < arcs.size():
			var a: Array = arcs[i]
			var c: Vector2 = Vector2(a[0]) - q.position
			va.append(Vector4(c.x, c.y, float(a[1]), float(a[2])))
			vb.append(Vector2(float(a[3]), float(a[4])))
		else:
			va.append(Vector4.ZERO)
			vb.append(Vector2.ZERO)
	var hold := float(opt.get("hold", 0.10))
	sp(q, {"size": q.size, "arcs": va, "angs": vb, "count": mini(arcs.size(), 6), "grow": 1.25 * clampf(float(opt.get("from", 0.45)) + age / float(opt.get("draw", 0.05)) * 0.55, 0.0, 1.0), "decay": smoothstep(hold, life, age)})

## 燃える光の輪（pal は暗→明の6色）
func halo_quad(parent: Node, colors: Array, params: Dictionary = {}) -> ColorRect:
	var p := {"pal": RBMHeroFx.pal(colors)}
	p.merge(params, true)
	return _fx_rect(parent, "halo", p)

func show_halo(q: ColorRect, c: Vector2, r: float, t: float, opt: Dictionary = {}) -> void:
	var power := float(opt.get("power", 1.0))
	q.visible = power > 0.02 and r > 1.0
	if not q.visible:
		return
	var fl := float(opt.get("flare", 9.0))
	var sq := float(opt.get("squash", 0.32))
	var half := Vector2(r + fl * 2.0 + 10.0, (r + fl * 2.0) * sq + 10.0)
	q.position = (c - half).floor()
	q.size = (half * 2.0).ceil()
	sp(q, {"size": q.size, "center": c - q.position, "radius": r, "thick": float(opt.get("thick", 3.0)), "flare": fl, "squash": sq, "spin": t * float(opt.get("spin", 1.6)), "power": power, "front": float(opt.get("front", 0.0))})

## 空から落ちる光（pal は暗→明の6色）。foot: 床の位置
func shaft_quad(parent: Node, colors: Array, params: Dictionary = {}) -> ColorRect:
	var p := {"pal": RBMHeroFx.pal(colors)}
	p.merge(params, true)
	return _fx_rect(parent, "shaft", p)

func show_shaft(q: ColorRect, foot: Vector2, width: float, t: float, power: float, opt: Dictionary = {}) -> void:
	q.visible = power > 0.03 and width > 0.5
	if not q.visible:
		return
	var top := float(opt.get("top", -70.0))
	var half := width * 2.6 + 18.0
	var eb := float(opt.get("base", width * 0.42))
	q.position = Vector2(foot.x - half, top).floor()
	q.size = Vector2(half * 2.0, foot.y + eb - top).ceil()
	sp(q, {"size": q.size, "width": width, "flow": t, "power": power, "foot": float(opt.get("foot", 1.0)), "base": eb})

# --- 爆発ひと組（割れる床・後ろの土煙・本体・前の土煙） -------------------------------

## opt: slab(床の本の名前。"" で無し) dust(土煙を出すか) seed flip rock halo_col
func boom_kit(book: String, fire: Array, smoke: Array, opt: Dictionary = {}) -> Dictionary:
	var seed_ := float(opt.get("seed", 1.0))
	var hc: Vector3 = opt.get("halo_col", Vector3(1.0, 0.5, 0.15))
	var k := {"flip": bool(opt.get("flip", false)), "lit": opt.get("lit", Vector3(1.0, 0.58, 0.20))}
	var slab_name := str(opt.get("slab", "slab_slam"))
	if slab_name != "":
		k["slab"] = slab_quad(back, slab_name, fire, opt.get("rock", RBMFxBook.ROCK))
	var dust_pal: Array = opt.get("dust_pal", smoke)
	if bool(opt.get("dust", true)):
		k["db"] = book_quad(back, "dust_back", fire, dust_pal, {"halo": 0.0, "seed": seed_ + 2.0})
	k["main"] = book_quad(opt.get("parent", back), book, fire, smoke, {"seed": seed_, "halo": float(opt.get("halo", 0.8)), "halo_col": hc})
	if bool(opt.get("dust", true)):
		k["df"] = book_quad(front, "dust_front", fire, dust_pal, {"halo": 0.0, "seed": seed_ + 4.0})
	return k

## scale_: 爆発の大きさ。opt: life(本体が消え終わる秒) dust(土煙の大きさ) out(床を消す 1→0) lift(本体を床からどれだけ上げるか) speed start heat stretch slab_unit slab_heat
func show_kit(k: Dictionary, ground: Vector2, scale_: float, age: float, opt: Dictionary = {}) -> void:
	var life := float(opt.get("life", 1.2))
	var glow := exp(-3.2 / life * maxf(age, 0.0))
	var lit: Vector3 = k["lit"]
	var flip := bool(k["flip"])
	var warm := lit * 0.55
	if k.has("slab"):
		show_slab(k["slab"], ground, age, {"speed": float(opt.get("slab_speed", 1.2)), "start": 0.03, "flip": flip, "fade": float(opt.get("out", 1.0)), "unit": float(opt.get("slab_unit", 1.0)), "heat": float(opt.get("slab_heat", 1.0)) * lerpf(1.0, 0.62, smoothstep(0.06, 0.40, age)) * (1.0 - 0.8 * smoothstep(life * 0.45, life * 1.1, age)), "lit": Color(lit.x, lit.y * 0.8, lit.z) * (0.9 * glow)})
	var o := {"speed": float(opt.get("speed", 1.08)), "start": float(opt.get("start", 0.08)), "kick": float(opt.get("kick", 0.14)), "heat": float(opt.get("heat", 1.0)) * (1.0 + float(opt.get("flare", 0.0)) * exp(-9.0 * maxf(age, 0.0))) * (1.0 - float(opt.get("cool", 0.6)) * smoothstep(life * 0.28, life * 0.8, age)), "erode": smoothstep(life * 0.40, life, age), "light": float(opt.get("light", 0.9)), "under": warm * glow, "flip": flip, "stretch": opt.get("stretch", Vector2.ONE), "lit": lit, "lit_k": 0.35 * glow}
	show_book(k["main"], ground + Vector2(0, 2.0 - float(opt.get("lift", 0.0))), scale_, age, o)
	if k.has("db"):
		var ds := float(opt.get("dust", scale_ * 0.75))
		var od := {"speed": 0.95, "start": 0.05, "erode": smoothstep(life * 0.25, life * 0.95 * float(opt.get("dust_life", 1.0)), age), "light": float(opt.get("dust_light", 0.95)), "lit": lit * lerpf(float(opt.get("dust_flash", 1.0)), 1.0, smoothstep(0.02, 0.30, age)), "lit_k": 0.85 * glow, "under": warm * glow, "flip": flip, "heat": float(opt.get("dust_heat", 1.0))}
		show_book(k["db"], ground, ds, age, od)
		show_book(k["df"], ground, ds, age, od)

# --- 飛び散る火の粉（sparks と同じ引数。1点から放射状に出て星の形に見えないよう、出どころを広げ、出る時刻もずらす） ---

func flecks(b: RBMHeroFxBatch, o: Vector2, age: float, life: float, n: int, seed_: int, speed: float, hot: Color, cool: Color, dir: float = 0.0, spread: float = TAU, grav: float = 160.0, width: float = 1.4) -> void:
	if age <= 0.0:
		return
	var reach := clampf(speed * 0.05, 8.0, 34.0)
	for k in range(n):
		var a := age - 0.09 * RBMHeroFx.r(k, seed_ + 11)
		var li := life * (0.45 + 0.55 * RBMHeroFx.r(k, seed_ + 1))
		if a <= 0.0 or a >= li:
			continue
		var th := dir + (RBMHeroFx.r(k, seed_) - 0.5) * spread
		var d := Vector2(cos(th), sin(th) * 0.82)
		var v := speed * (0.25 + 0.75 * pow(RBMHeroFx.r(k, seed_ + 2), 1.4))
		var drag := 3.4
		var from := o + d * reach * (0.35 + 0.65 * RBMHeroFx.r(k, seed_ + 5)) + Vector2(RBMHeroFx.r(k, seed_ + 6) - 0.5, RBMHeroFx.r(k, seed_ + 7) - 0.5) * reach
		var p := from + d * v * (1.0 - exp(-drag * a)) / drag + Vector2(0, grav * 0.5 * a * a)
		var vel := d * v * exp(-drag * a) + Vector2(0, grav * a)
		var q := a / li
		var c := hot.lerp(cool, smoothstep(0.0, 0.7, q))
		c.a *= 1.0 - smoothstep(0.6, 1.0, q)
		var tail := vel * 0.022
		if tail.length() > 13.0:
			tail = tail.normalized() * 13.0
		b.line(p - tail, p, maxf(1.0, width * (1.0 - 0.5 * q)), Color(c, 0.0), c)

# --- 巨大隕石（立体で焼いた岩） ---------------------------------------------------

func giant_quad(parent: Node, fire: Array, rock: Array) -> ColorRect:
	return _fx_rect(parent, "giant", {"book": RBMFxBook.tex("giant"), "fire": RBMHeroFx.pal(fire), "rock": RBMHeroFx.pal(rock)})

## r: 岩の半径 / turn: 0〜1（ゆっくり回る）
func show_giant(q: ColorRect, c: Vector2, r: float, turn: float, opt: Dictionary = {}) -> void:
	q.visible = r > 0.6
	if not q.visible:
		return
	var side := r / 0.385
	q.position = c - Vector2(side, side) * 0.5
	q.size = Vector2(side, side)
	var p := {"frame": clampf(turn, 0.0, 0.999) * 32.0}
	p.merge(opt, true)
	sp(q, p)

## 上空の黒雲の渦（厚みのある雲をその場で計算して描く）
func vortex_quad(parent: Node, fire: Array, smoke_: Array, params: Dictionary = {}) -> ColorRect:
	var p := {"fire": RBMHeroFx.pal(fire), "smoke": RBMHeroFx.pal(smoke_)}
	p.merge(params, true)
	return _fx_rect(parent, "vortex", p)

func show_vortex(q: ColorRect, c: Vector2, size_: Vector2, t: float, open: float, opt: Dictionary = {}) -> void:
	q.visible = open > 0.02
	if not q.visible:
		return
	q.position = c - size_ * 0.5
	q.size = size_
	var p := {"t": t, "open": open, "fade": clampf(open * 1.4, 0.0, 1.0)}
	p.merge(opt, true)
	sp(q, p)

## くり返す本（体を包む炎など）。base_pos: 床の中心、t: 時刻（そのまま回す）
func show_loop(q: ColorRect, base_pos: Vector2, scale_: float, t: float, opt: Dictionary = {}) -> void:
	var info: Dictionary = RBMFxBook.BOOKS[str(q.get_meta("book"))]
	var o := opt.duplicate()
	o["frame"] = fposmod(t * 33.0 * float(opt.get("rate", 1.0)), float(info["count"]))
	show_book(q, base_pos, scale_, 0.0, o)
	if q.visible:
		sp(q, {"loop_n": float(info["count"])})

# ---------------------------------------------------------------- まっすぐな一太刀（機械武者）
## 一太刀。pal は暗→明の6色、ink は内側の3色。params: glow_col など
func cut_quad(parent: Node, colors: Array, params: Dictionary = {}) -> ColorRect:
	var p := {"pal": RBMHeroFx.pal(colors), "ink": RBMHeroFx.pal(["#040407", "#0b0d14", "#1c222e"])}
	p.merge(params, true)
	return _fx_rect(parent, "cut", p)

## a→b へ走る一太刀（ドット）。opt: life, draw(引き終わるまで), hold(裂け始め), open(裂ける広さ 0〜1), t0/t1(両端の細り), persp, jag, stay(消えずに残る 0〜1)
func show_cut(q: ColorRect, a: Vector2, b: Vector2, width: float, age: float, opt: Dictionary = {}) -> void:
	var life := float(opt.get("life", 0.42))
	q.visible = age >= 0.0 and age < life
	if not q.visible:
		return
	var pad := width * 1.9 + 16.0 + float(opt.get("jag", 0.0)) * 8.0
	q.position = (a.min(b) - Vector2(pad, pad)).floor()
	q.size = ((a.max(b) - a.min(b)) + Vector2(pad, pad) * 2.0).ceil()
	var draw := float(opt.get("draw", 0.05))
	var hold := float(opt.get("hold", 0.08))
	var u := clampf((age + 0.016) / draw, 0.0, 1.0)
	var o := smoothstep(hold * 0.6, hold * 2.2, age) * float(opt.get("open", 1.0))
	var dec := smoothstep(hold, life, age)
	if opt.has("decay"):
		dec = float(opt["decay"])
	sp(q, {"size": q.size, "a": a - q.position, "b": b - q.position, "width": width * lerpf(float(opt.get("thin", 0.5)), 1.0, smoothstep(0.2, 1.0, clampf(age / maxf(hold, 0.01), 0.0, 1.0))) * (1.0 + 0.5 * o),
		"grow": 1.1 * u, "open": o, "decay": dec, "t0": float(opt.get("t0", 0.4)), "t1": float(opt.get("t1", 0.4)),
		"persp": float(opt.get("persp", 0.0)), "jag": float(opt.get("jag", 0.0)), "flow": age * float(opt.get("flow", 3.0)), "seed": float(opt.get("seed", 0.0))})

## しずくが床に落ちた跡（drops と同じ種・同じ opt を渡す）。lq は床の層の液体
func stains(lq: RBMFxLiquid, o: Vector2, age: float, n: int, seed_: int, opt: Dictionary = {}) -> void:
	if age <= 0.0:
		return
	var speed := float(opt.get("speed", 480.0))
	var size_ := float(opt.get("size", 5.0))
	var grav := float(opt.get("grav", 720.0))
	var spread := float(opt.get("spread", PI * 1.1))
	var area: Vector2 = opt.get("area", Vector2(40, 14))
	var stay := float(opt.get("stay", 1.2))
	var depth := float(opt.get("depth", 26.0))
	for k in range(n):
		var side := RBMHeroFx.r(k, seed_ + 1) - 0.5
		var th := -PI * 0.5 + side * spread
		var v0 := Vector2.from_angle(th) * speed * (0.25 + 0.85 * RBMHeroFx.r(k, seed_ + 2))
		var p0 := o + Vector2(side * area.x * 2.0 + (RBMHeroFx.r(k, seed_ + 3) - 0.5) * area.x, (RBMHeroFx.r(k, seed_ + 4) - 0.5) * area.y * 2.0)
		var fy := float(opt.get("floor", o.y + 44.0)) - depth + depth * 2.0 * RBMHeroFx.r(k, seed_ + 9)
		var disc := v0.y * v0.y + 2.0 * grav * (fy - p0.y)
		if disc <= 0.0:
			continue
		var tl := (-v0.y + sqrt(disc)) / grav
		var a := age - 0.10 * RBMHeroFx.r(k, seed_ + 7) - tl
		if a < 0.0 or a > stay:
			continue
		var s := size_ * (0.5 + 1.1 * pow(RBMHeroFx.r(k, seed_ + 5), 2.0)) * smoothstep(0.0, 0.05, a) * (1.0 - smoothstep(stay * 0.55, stay, a))
		lq.add(p0 + Vector2(v0.x * tl, fy - p0.y), s * 1.25, float(opt.get("heat", 0.25)), 0.0, Vector2.ZERO, 0.34)

# --- 先に描いておく（命中の瞬間に初めて描くと、絵の転送とシェーダーの用意で1コマ止まる） ---

var _warm: Array = []
var _warm_on: Array = []
var _warm_started := false

## 演出の出だしに、まだ見えていない部品を1コマに1つずつ、何も映らない小ささ・透明で1回だけ描く
func _prewarm() -> void:
	for q in _warm_on:
		if is_instance_valid(q) and q.size == Vector2(2, 2):
			q.visible = false
	_warm_on = []
	if not _warm_started:
		_warm_started = true
		for p in get_property_list():
			var v: Variant = get(p["name"])
			if v is RBMFxLiquid:
				_warm.append((v as RBMFxLiquid).field)
	while not _warm.is_empty():
		var q: Variant = _warm.pop_front()
		if not is_instance_valid(q) or not (q as Node).is_inside_tree():
			continue
		if q is RBMFxSprites:
			var s := q as RBMFxSprites
			var holder := s.get_parent()
			if holder is ColorRect and holder.has_meta("dust") and not holder.visible:
				holder.visible = true
				holder.size = Vector2(2, 2)
				_warm_on.append(holder)
			s.add(Vector2(6, 300), 1.0, 0, Color(0, 1, 0, 0))
			s.commit()
			return
		if q is RBMHeroFxBatch:
			(q as RBMHeroFxBatch).tri(Vector2(6, 300), Vector2(7, 300), Vector2(6, 301), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0))
			(q as RBMHeroFxBatch).commit()
			return
		var r := q as ColorRect
		if r == null or r.visible:
			continue
		r.visible = true
		r.size = Vector2(2, 2)
		r.position = Vector2(6, 300)
		_warm_on.append(r)
		return
