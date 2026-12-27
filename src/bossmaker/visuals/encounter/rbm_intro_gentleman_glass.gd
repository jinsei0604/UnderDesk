extends Node
## 異形紳士の登場（intro/rbm_intro_gentleman.gd）の「画面を覆う黒いガラス」を描く層（表示専用、2026-11-23）。
## - 黒いガラス・弾痕とひび・砕けた破片は画面の座標で描く（戦場のカメラの寄りでは拡大しない）。揺れだけ戦場と合わせる。
## - 闇の中で銃口の光に一瞬だけ照らされる紳士（振付の figure_fn）は、ガラスの上に描く。
## - 光（銃口の閃光・弾の筋・ひびの煌めき・赤い目・ガラスの粉）は加算で一番上に描く。
## - ひび・破片の形は固定の種の自前の乱数で作る（戦闘の状態・乱数には触れない）。再生役が消えると層も消える（_exit_tree）。

const SCREEN := Vector2(1280, 720)
## 揺れても縁に隙間が出ないよう、ガラスは画面より少し外まで描く。
const MARGIN := 48.0
const GLASS := Color(0.012, 0.014, 0.024)
const CRACK := Color(0.66, 0.72, 0.82)
const CRACK_HI := Color(0.96, 0.98, 1.0)
const FLASH := Color(1.0, 0.72, 0.38)

class Canvas extends Node2D:
	var fn: Callable
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		if fn.is_valid():
			fn.call(self)

var camera: RefCounted
var glass_layer: CanvasLayer
var top_layer: CanvasLayer
var glass_canvas: Canvas
var glow_canvas: Canvas
var rng := RandomNumberGenerator.new()
var clock := 0.0
## 砕ける前の黒いガラスの濃さ（1＝真っ暗）。
var cover := 1.0
## ガラスがひびに受ける光（銃口の閃光で一瞬明るくなる）。
var lit := 0.0
var cracks: Array = []    # {c, segs(PackedVector2Array: 2点ずつ), delay(PackedFloat32Array: 線ごと), hi(PackedByteArray), t0, r, dust(PackedVector2Array)}
var shards: Array = []    # {pts(重心からの3点), c, v, rot, w, s, grow, life, age, delay, shade}
var flashes: Array = []   # {p, d, t0, k}
var tracers: Array = []   # {a, b, t0}
var sparks: Array = []    # {p, t0, life, s}
var glitter: Array = []   # {p, v, life, age, r}
var chips: Array = []     # 弾痕から弾け飛ぶ小さな欠片 {p, v, r, rot, w, phi, wp, life, age}
var gleams: Array = []    # 弾が当たった所のガラスの照り {p, t0, k}
## 破片に映る夜の街（戦闘の背景の絵）
var scene: Texture2D
var _final_c := Vector2.ZERO
var _final_ends: Array = []   # 最後の一発のひび: 放射のひびごとの点の列（輪の半径ごと）
var _final_mid: Array = []
var white := 0.0          # 画面全体の白い閃き（加算）
var shattered := false
## ガラスの上に描く、照らされた紳士（振付が描く）。
var figure_fn: Callable
## 一番上の光の層に振付が描き足すもの（赤い目・撃鉄の閃き・銃口の煙）。
var extra_glow_fn: Callable

func setup(view: Control, cam: RefCounted) -> void:
	camera = cam
	rng.seed = 20261123
	glass_layer = CanvasLayer.new()
	glass_layer.layer = 38
	glass_layer.name = "IntroGentlemanGlass"
	view.add_child(glass_layer)
	top_layer = CanvasLayer.new()
	top_layer.layer = 39
	top_layer.name = "IntroGentlemanGlassTop"
	view.add_child(top_layer)
	glass_canvas = Canvas.new()
	glass_canvas.fn = _draw_glass
	glass_layer.add_child(glass_canvas)
	glow_canvas = Canvas.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_canvas.material = add
	glow_canvas.fn = _draw_glow
	top_layer.add_child(glow_canvas)

func _exit_tree() -> void:
	for n in [glass_layer, top_layer]:
		if is_instance_valid(n):
			n.queue_free()

func advance(dt: float) -> void:
	clock += dt
	var shake: Vector2 = camera.get("_offset") if camera != null else Vector2.ZERO
	glass_layer.offset = shake
	top_layer.offset = shake
	for s in shards:
		s.age += dt
		if s.age < s.delay:
			continue
		s.v += Vector2(0, 1500.0) * dt
		s.c += Vector2(s.v) * dt
		s.rot += float(s.w) * dt
		s.phi += float(s.wp) * dt
		s.s += float(s.grow) * dt
	shards = shards.filter(func(s): return s.age < s.delay + s.life)
	for g in glitter:
		g.age += dt
		g.v += Vector2(0, 520.0) * dt
		g.v *= 0.985
		g.p += Vector2(g.v) * dt
	glitter = glitter.filter(func(g): return g.age < g.life)
	for g in chips:
		g.age += dt
		g.v += Vector2(0, 1500.0) * dt
		g.p += Vector2(g.v) * dt
		g.rot += float(g.w) * dt
		g.phi += float(g.wp) * dt
	chips = chips.filter(func(g): return g.age < g.life)
	gleams = gleams.filter(func(g): return clock < float(g.t0) + 0.45)
	flashes = flashes.filter(func(f): return clock < float(f.t0) + 0.16)
	tracers = tracers.filter(func(t): return clock < float(t.t0) + 0.12)
	sparks = sparks.filter(func(s): return clock < float(s.t0) + float(s.life))
	for n in [glass_canvas, glow_canvas]:
		n.queue_redraw()

# --- 出来事 -------------------------------------------------------------------

## 銃口の閃光（p: 画面の座標、d: 銃身の向き）。
func muzzle_flash(p: Vector2, d: Vector2) -> void:
	flashes.append({"p": p, "d": d.normalized(), "t0": clock})

## 弾の筋（銃口から、画面に当たる所まで）。
func tracer(a: Vector2, b: Vector2) -> void:
	tracers.append({"a": a, "b": b, "t0": clock})

## 弾痕とひび（c を中心に半径 radius まで。grow 秒で外へ走る）。放射のひびが主で、同心のひびは弾痕の近くに途切れ途切れに。
## 弾痕に近いひびは太く明るく（hi=1）、外のひびは細く淡い。
func crack(c: Vector2, radius: float, rays: int, grow: float) -> void:
	var segs := PackedVector2Array()
	var delay := PackedFloat32Array()
	var hi := PackedByteArray()
	var ends: Array = []
	var a0 := rng.randf() * TAU
	for i in range(rays):
		var a := a0 + TAU * i / rays + rng.randf_range(-0.3, 0.3) * TAU / rays
		var length := radius * (rng.randf_range(0.85, 1.15) if rng.randf() < 0.35 else rng.randf_range(0.28, 0.75))
		var pts: Array[Vector2] = [c + Vector2.from_angle(a) * rng.randf_range(5.0, 9.0)]
		var dist := 0.0
		var dir := a
		while dist < length:
			var step := rng.randf_range(8.0, 18.0) * (1.0 + 1.4 * dist / radius)
			dir = lerp_angle(dir + rng.randf_range(-0.22, 0.22), a, 0.22)
			var q: Vector2 = pts.back() + Vector2.from_angle(dir) * step
			_seg(segs, delay, hi, pts.back(), q, dist / radius * grow, dist < radius * 0.3)
			pts.append(q)
			dist += step
			if dist > radius * 0.1 and rng.randf() < 0.1:
				_branch(segs, delay, hi, q, dir + rng.randf_range(0.3, 0.7) * (1.0 if rng.randf() < 0.5 else -1.0), length * rng.randf_range(0.1, 0.25), dist / radius * grow, radius, grow)
		ends.append(pts)
	# 同心のひび（弾痕の近くだけ。隣り合う放射のひびの間を、ところどころ外へふくらんだ線でつなぐ）
	for ring in [[0.05, 0.75], [0.12, 0.5], [0.22, 0.28]]:
		var rr: float = radius * float(ring[0])
		for i in range(rays):
			if rng.randf() > float(ring[1]):
				continue
			var p1: Variant = _point_at(ends[i], c, rr * rng.randf_range(0.8, 1.25))
			var p2: Variant = _point_at(ends[(i + 1) % rays], c, rr * rng.randf_range(0.8, 1.25))
			if p1 == null or p2 == null:
				continue
			var mid: Vector2 = (Vector2(p1) + Vector2(p2)) * 0.5
			mid += (mid - c).normalized() * rng.randf_range(-2.0, 6.0)
			_seg(segs, delay, hi, p1, mid, float(ring[0]) * grow + 0.01, true)
			_seg(segs, delay, hi, mid, p2, float(ring[0]) * grow + 0.01, true)
	# 弾痕のまわりの砕けた粉
	var dust := PackedVector2Array()
	for i in range(int(radius * 0.06) + 22):
		dust.append(c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 8.0 + minf(radius, 300.0) * 0.05))
	cracks.append({"c": c, "segs": segs, "delay": delay, "hi": hi, "t0": clock, "r": radius, "dust": dust})
	# ひびが走る間、ひびの上で光が瞬く
	for i in range(mini(16, rays + 6)):
		var j := rng.randi_range(0, delay.size() - 1)
		sparks.append({"p": segs[j * 2], "t0": clock + delay[j], "life": rng.randf_range(0.18, 0.4), "s": rng.randf_range(0.6, 1.2)})

func _seg(segs: PackedVector2Array, delay: PackedFloat32Array, hi: PackedByteArray, a: Vector2, b: Vector2, at: float, bright: bool) -> void:
	segs.append(a.round())
	segs.append(b.round())
	delay.append(at)
	hi.append(1 if bright else 0)

func _branch(segs: PackedVector2Array, delay: PackedFloat32Array, hi: PackedByteArray, from: Vector2, dir: float, length: float, at: float, radius: float, grow: float) -> void:
	var p := from
	var dist := 0.0
	while dist < length:
		var step := rng.randf_range(7.0, 16.0)
		dir += rng.randf_range(-0.3, 0.3)
		var q := p + Vector2.from_angle(dir) * step
		_seg(segs, delay, hi, p, q, at + dist / radius * grow, false)
		p = q
		dist += step

static func _point_at(pts: Array, c: Vector2, r: float) -> Variant:
	for q in pts:
		if Vector2(q).distance_to(c) >= r:
			return q
	return null

const RINGS := [0.0, 22.0, 52.0, 96.0, 156.0, 236.0, 336.0, 460.0, 620.0, 830.0, 1120.0]
const RAYS := 22

## 最後の一発のひび: 真ん中から放射のひびが曲がりながら走り、輪のひびが途切れ途切れにつなぐ。砕ける時はこの線のとおりに割れる。
func crack_final(c: Vector2, grow: float) -> void:
	_final_c = c
	_final_ends = []
	_final_mid = []
	var a0 := rng.randf() * TAU
	for i in range(RAYS):
		var a := a0 + TAU * (i + rng.randf_range(-0.30, 0.30)) / RAYS
		var pts := PackedVector2Array()
		var bend := 0.0
		for k in range(RINGS.size()):
			bend += rng.randf_range(-0.045, 0.045) if k > 1 else 0.0
			pts.append((c + Vector2.from_angle(a + bend) * float(RINGS[k]) * (rng.randf_range(0.90, 1.12) if k > 0 else 0.0)).round())
		_final_ends.append(pts)
	# 輪のひびの途中の点（少し外へふくらむ）
	for i in range(RAYS):
		var mids := PackedVector2Array()
		for k in range(RINGS.size()):
			var m: Vector2 = (_final_ends[i][k] + _final_ends[(i + 1) % RAYS][k]) * 0.5
			mids.append((m + (m - c) * rng.randf_range(-0.03, 0.09)).round())
		_final_mid.append(mids)
	var segs := PackedVector2Array()
	var delay := PackedFloat32Array()
	var hi := PackedByteArray()
	var last := float(RINGS[RINGS.size() - 1])
	for i in range(RAYS):
		var stop := RINGS.size() - 1 if i % 2 == 0 else rng.randi_range(5, 8)
		var pts: PackedVector2Array = _final_ends[i]
		for k in range(1 if rng.randf() < 0.7 else 0, stop):
			# 1つの区間を2つに折って、まっすぐすぎない線にする
			var mid := (pts[k] + pts[k + 1]) * 0.5 + (pts[k + 1] - pts[k]).orthogonal() * rng.randf_range(-0.05, 0.05)
			_seg(segs, delay, hi, pts[k], mid, float(RINGS[k]) / last * grow, k <= 4)
			_seg(segs, delay, hi, mid, pts[k + 1], float(RINGS[k]) / last * grow, k <= 4)
			if k >= 3 and rng.randf() < 0.45:
				_branch(segs, delay, hi, mid, (pts[k + 1] - pts[k]).angle() + rng.randf_range(0.35, 0.8) * (1.0 if rng.randf() < 0.5 else -1.0), rng.randf_range(40.0, 130.0), float(RINGS[k]) / last * grow, last, grow)
		for k in range(1, RINGS.size() - 1):
			if rng.randf() < [0.0, 0.92, 0.85, 0.75, 0.62, 0.48, 0.36, 0.26, 0.18, 0.12][k]:
				_seg(segs, delay, hi, pts[k], _final_mid[i][k], float(RINGS[k]) / last * grow + 0.015, k <= 3)
				_seg(segs, delay, hi, _final_mid[i][k], _final_ends[(i + 1) % RAYS][k], float(RINGS[k]) / last * grow + 0.015, k <= 3)
	var dust := PackedVector2Array()
	for i in range(70):
		dust.append(c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(5.0, 34.0))
	cracks.append({"c": c, "segs": segs, "delay": delay, "hi": hi, "t0": clock, "r": 600.0, "dust": dust})
	for i in range(18):
		var j := rng.randi_range(0, delay.size() - 1)
		sparks.append({"p": segs[j * 2], "t0": clock + delay[j], "life": rng.randf_range(0.18, 0.4), "s": rng.randf_range(0.7, 1.4)})

## 弾痕から、砕けた欠片が手前へ弾け飛んで落ちる。ガラスの面にも一瞬だけ照りが走る。
func chip_burst(c: Vector2, n: int, speed: float) -> void:
	gleams.append({"p": c, "t0": clock, "k": minf(1.0, speed / 420.0)})
	for i in range(n):
		var v := Vector2.from_angle(rng.randf() * TAU) * speed * rng.randf_range(0.25, 1.0) + Vector2(0, -speed * 0.45)
		chips.append({"p": c + v * 0.012, "v": v, "r": rng.randf_range(2.5, 8.0), "rot": rng.randf() * TAU, "w": rng.randf_range(-9.0, 9.0),
			"phi": rng.randf() * TAU, "wp": rng.randf_range(8.0, 22.0), "life": rng.randf_range(0.45, 0.95), "age": 0.0})

## ガラスが砕ける（ひびの線のとおりに割れ、c から外へ wave 秒かけて崩れていく）。破片は回りながら手前へ飛び、夜の街を映す。
func shatter(c: Vector2, wave: float) -> void:
	shattered = true
	if _final_ends.is_empty():
		crack_final(c, 0.0)
	c = _final_c
	var last := float(RINGS[RINGS.size() - 1])
	for i in range(RAYS):
		var a: PackedVector2Array = _final_ends[i]
		var b: PackedVector2Array = _final_ends[(i + 1) % RAYS]
		var m: PackedVector2Array = _final_mid[i]
		for k in range(RINGS.size() - 1):
			var pieces: Array = []
			if k == 0:
				pieces = [[a[0], a[1], m[1], b[1]]]
			elif k <= 2:
				pieces = [[a[k], a[k + 1], m[k + 1], b[k + 1], b[k], m[k]]]
			elif k <= 5:
				# 斜めに2つへ
				pieces = [[a[k], a[k + 1], m[k + 1], m[k]], [m[k], m[k + 1], b[k + 1], b[k]]] if (i + k) % 2 == 0 else [[a[k], a[k + 1], m[k + 1], b[k]], [a[k], b[k], m[k]], [m[k + 1], b[k + 1], b[k]]]
			else:
				var u: Vector2 = a[k].lerp(a[k + 1], 0.45)
				var w: Vector2 = b[k].lerp(b[k + 1], 0.55)
				pieces = [[a[k], u, m[k]], [u, a[k + 1], m[k + 1]], [u, m[k + 1], w, m[k]], [m[k], w, b[k]], [w, m[k + 1], b[k + 1]]]
			for q in pieces:
				_add_shard(PackedVector2Array(q), c, wave, last)
	cracks.clear()
	gleams.clear()
	cover = 0.0
	# 画面の前を舞うガラスの粉
	for i in range(170):
		var at := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 520.0)
		var v := (at - c).normalized() * rng.randf_range(80.0, 620.0) + Vector2(0, rng.randf_range(-300.0, 0.0))
		glitter.append({"p": at, "v": v, "life": rng.randf_range(0.6, 1.7), "age": 0.0, "r": 1.0 if rng.randf() < 0.75 else 2.0})

func _add_shard(pts: PackedVector2Array, c: Vector2, wave: float, last: float) -> void:
	var cen := Vector2.ZERO
	for v in pts:
		cen += v
	cen /= pts.size()
	if not Rect2(-MARGIN, -MARGIN, SCREEN.x + MARGIN * 2.0, SCREEN.y + MARGIN * 2.0).grow(160.0).has_point(cen):
		return
	var rel := PackedVector2Array()
	for v in pts:
		rel.append(v - cen)
	var away := cen - c
	var dist := away.length()
	away = away / dist if dist > 1.0 else Vector2.UP
	var speed := rng.randf_range(340.0, 700.0) * (0.6 + 300.0 / (dist + 140.0))
	shards.append({"pts": rel, "c": cen, "c0": cen,
		"v": away * speed + Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-330.0, -90.0)),
		"rot": 0.0, "w": rng.randf_range(-2.6, 2.6), "ax": rng.randf() * PI, "phi": 0.0, "wp": rng.randf_range(4.0, 11.0) * (1.0 if rng.randf() < 0.5 else -1.0),
		"gl": rng.randf_range(0.4, 2.6), "s": 1.0, "grow": rng.randf_range(0.7, 2.2),
		"life": rng.randf_range(0.55, 0.95), "age": 0.0, "delay": wave * dist / last * 1.5 + rng.randf_range(0.0, 0.03), "shade": rng.randf()})

# --- 描画 -------------------------------------------------------------------

var _pts := PackedVector2Array()
var _cols := PackedColorArray()
var _idx := PackedInt32Array()

func _batch_begin() -> void:
	_pts.clear()
	_cols.clear()
	_idx.clear()

func _batch_end(ci: CanvasItem) -> void:
	if not _idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _idx, _pts, _cols)

func _quad(at: Vector2, r: float, c: Color) -> void:
	if c.a <= 0.0:
		return
	at = at.round()
	var base := _pts.size()
	for v in [Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)]:
		_pts.append(at + v)
		_cols.append(c)
	_idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

func _tri(a: Vector2, b: Vector2, d: Vector2, ca: Color, cb: Color, cd: Color) -> void:
	var base := _pts.size()
	_pts.append_array([a, b, d])
	_cols.append_array([ca, cb, cd])
	_idx.append_array([base, base + 1, base + 2])

func _draw_glass(ci: CanvasItem) -> void:
	if cover > 0.0:
		ci.draw_rect(Rect2(-MARGIN, -MARGIN, SCREEN.x + MARGIN * 2.0, SCREEN.y + MARGIN * 2.0), Color(GLASS, cover))
	if figure_fn.is_valid():
		figure_fn.call(ci)
	_draw_cracks(ci)
	_draw_shards(ci)

func _draw_cracks(ci: CanvasItem) -> void:
	if cracks.is_empty():
		return
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	var shine := PackedVector2Array()
	_batch_begin()
	for cr in cracks:
		var age := clock - float(cr.t0)
		var segs: PackedVector2Array = cr.segs
		var delay: PackedFloat32Array = cr.delay
		var hi: PackedByteArray = cr.hi
		for i in range(delay.size()):
			if age < delay[i]:
				continue
			if hi[i] == 1:
				inner.append_array([segs[i * 2], segs[i * 2 + 1]])
				shine.append_array([segs[i * 2] + Vector2(-1, -1), segs[i * 2 + 1] + Vector2(-1, -1)])
			else:
				outer.append_array([segs[i * 2], segs[i * 2 + 1]])
		# 弾痕: 白く砕けた縁・粉・黒い穴
		var c: Vector2 = cr.c
		var hole := 4.0 + minf(float(cr.r), 400.0) * 0.008
		for v in cr.dust:
			_quad(v, 1.0, Color(CRACK_HI, 0.5))
		_ngon(c, hole + 4.0, Color(CRACK, 0.45))
		_ngon(c, hole + 1.5, Color(CRACK_HI, 0.75))
		_ngon(c, hole, Color(0.0, 0.0, 0.0, 1.0))
	_batch_end(ci)
	var k := 0.8 + 0.2 * lit
	var boost := 0.85 + 0.45 * lit
	if not outer.is_empty():
		ci.draw_multiline(outer, Color(CRACK * boost, 0.55 * k), 1.0)
	if not inner.is_empty():
		ci.draw_multiline(inner, Color(CRACK * boost, 0.9 * k), 2.0)
	if not shine.is_empty():
		ci.draw_multiline(shine, Color(CRACK_HI, 0.75 * k), 1.0)

## 少しいびつな多角形（弾痕の穴・縁）。
func _ngon(at: Vector2, r: float, c: Color) -> void:
	var n := 9
	var base := _pts.size()
	_pts.append(at)
	_cols.append(c)
	for i in range(n):
		var wob := 0.8 + 0.4 * absf(sin(at.x * 0.37 + at.y * 0.11 + i * 2.3))
		_pts.append((at + Vector2.from_angle(TAU * i / n) * r * wob).round())
		_cols.append(c)
	for i in range(n):
		_idx.append_array([base, base + 1 + i, base + 1 + (i + 1) % n])

## 破片: 黒いガラスの面に夜の街が映る。回って光の向きに合った瞬間だけ白く光る。縁には厚みの明るい線。
## まだ落ちていない破片は、画面じゅうに走ったひびとして描く。
func _draw_shards(ci: CanvasItem) -> void:
	if shards.is_empty():
		return
	var resting := PackedVector2Array()
	var dim := PackedVector2Array()
	var lit_edges := PackedVector2Array()
	var tp := PackedVector2Array()
	var tc := PackedColorArray()
	var tu := PackedVector2Array()
	var ti := PackedInt32Array()
	_batch_begin()
	for s in shards:
		var p: PackedVector2Array = s.pts
		var n := p.size()
		var run := float(s.age) - float(s.delay)
		var c: Vector2 = s.c
		if run < 0.0:
			var base := _pts.size()
			for v in p:
				_pts.append(c + v)
				_cols.append(Color(GLASS, 1.0))
			for i in range(1, n - 1):
				_idx.append_array([base, base + i, base + i + 1])
			for i in range(n):
				resting.append_array([c + p[i], c + p[(i + 1) % n]])
			continue
		var u := clampf(run / float(s.life), 0.0, 1.0)
		var a := 1.0 - smoothstep(0.72, 1.0, u)
		if a <= 0.0:
			continue
		var ax := Vector2.from_angle(float(s.ax))
		var nr := Vector2(-ax.y, ax.x)
		var fc := cos(float(s.phi))
		var q := PackedVector2Array()
		var rot := Transform2D(float(s.rot), Vector2(float(s.s), float(s.s)), 0.0, c)
		for v in p:
			q.append(rot * (v - nr * v.dot(nr) * (1.0 - fc)))
		# 光の向きに合った瞬間の照り返し
		var spec := pow(maxf(0.0, cos(float(s.phi) - float(s.gl))), 14.0) * smoothstep(0.0, 0.06, run)
		var show := smoothstep(0.0, 0.10, run)
		var face := 0.45 + 0.55 * absf(fc)
		var tint := Color(0.75, 0.88, 1.25) * (0.35 + 0.75 * float(s.shade)) * face * show
		tint.a = a
		var base2 := tp.size()
		var slide := Vector2(0.16 * sin(float(s.phi)), 0.22 * sin(float(s.phi) * 0.7 + float(s.shade) * 3.0))
		for i in range(n):
			tp.append(q[i])
			var k := 0.55 + 0.75 * float(i) / float(n)
			tc.append(Color(tint.r * k, tint.g * k, tint.b * k, a))
			var o: Vector2 = (Vector2(s.c0) + p[i]) / SCREEN
			tu.append(Vector2(1.0 - o.x, clampf(o.y * 0.55, 0.0, 0.5)) + slide)
		for i in range(1, n - 1):
			ti.append_array([base2, base2 + i, base2 + i + 1])
		if spec > 0.03:
			var base3 := _pts.size()
			for i in range(n):
				_pts.append(q[i])
				_cols.append(Color(0.80, 0.90, 1.0, a * spec * (0.80 if i < n / 2 else 0.30)))
			for i in range(1, n - 1):
				_idx.append_array([base3, base3 + i, base3 + i + 1])
		var cen: Vector2 = c
		for e in range(n):
			var e0: Vector2 = q[e]
			var e1: Vector2 = q[(e + 1) % n]
			var nrm := ((e0 + e1) * 0.5 - cen).normalized()
			if u < 0.8 and nrm.dot(Vector2(-0.45, -0.89)) > 0.35:
				lit_edges.append_array([e0, e1])
			elif u < 0.55:
				dim.append_array([e0, e1])
	if not ti.is_empty() and scene != null:
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), ti, tp, tc, tu, PackedInt32Array(), PackedFloat32Array(), scene.get_rid())
	elif not ti.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), ti, tp, tc)
	_batch_end(ci)
	if not resting.is_empty():
		ci.draw_multiline(resting, Color(CRACK, 0.48), 1.0)
	if not dim.is_empty():
		ci.draw_multiline(dim, Color(CRACK, 0.26), 1.0)
	if not lit_edges.is_empty():
		ci.draw_multiline(lit_edges, Color(0.62, 0.74, 0.95, 0.55), 2.0)
		ci.draw_multiline(lit_edges, Color(CRACK_HI, 0.85), 1.0)

func _draw_glow(ci: CanvasItem) -> void:
	if white > 0.0:
		ci.draw_rect(Rect2(-MARGIN, -MARGIN, SCREEN.x + MARGIN * 2.0, SCREEN.y + MARGIN * 2.0), Color(1, 1, 1, white))
	_batch_begin()
	for g in gleams:
		_gleam(g)
	for f in flashes:
		_flash(f)
	for g in chips:
		_chip(g)
	for s in sparks:
		var u := (clock - float(s.t0)) / float(s.life)
		if u < 0.0:
			continue
		var k := sin(PI * clampf(u, 0.0, 1.0)) * float(s.s)
		_star(s.p, 3.0 + 9.0 * k, Color(CRACK_HI, 0.85 * k))
	for g in glitter:
		var u := float(g.age) / float(g.life)
		var tw := 0.5 + 0.5 * sin(float(g.age) * 40.0 + float(g.life) * 17.0)
		_quad(g.p, float(g.r), Color(CRACK_HI, (1.0 - u) * (0.35 + 0.65 * tw)))
	_batch_end(ci)
	for t in tracers:
		_draw_tracer(ci, t)
	if extra_glow_fn.is_valid():
		extra_glow_fn.call(ci)

## 弾が当たった所のまわりのガラスの照り（斜めの帯。ガラスの面があることが分かる）。
func _gleam(g: Dictionary) -> void:
	var u := (clock - float(g.t0)) / 0.45
	var k := float(g.k) * pow(1.0 - clampf(u, 0.0, 1.0), 1.8)
	if k <= 0.01:
		return
	var d := Vector2(0.52, -0.854)
	var side := Vector2(-d.y, d.x)
	for band in [[-86.0, 260.0, 34.0, 0.16], [-22.0, 340.0, 14.0, 0.25], [58.0, 290.0, 60.0, 0.12], [150.0, 200.0, 18.0, 0.14]]:
		var o: Vector2 = Vector2(g.p) + side * (float(band[0]) + 40.0 * u) 
		var len_ := float(band[1])
		var w := float(band[2])
		var col := Color(0.55, 0.68, 0.95, float(band[3]) * k)
		var none := Color(col, 0.0)
		for sg in [-1.0, 1.0]:
			_tri(o, o + d * len_ * float(sg), o + side * w, col, none, none)
			_tri(o, o + d * len_ * float(sg), o - side * w, col, none, none)

## 弾け飛ぶ小さな欠片（回って、光の向きに合った時だけ強く光る）
func _chip(g: Dictionary) -> void:
	var u := float(g.age) / float(g.life)
	var spec := pow(absf(cos(float(g.phi))), 6.0)
	var a := (1.0 - smoothstep(0.6, 1.0, u)) * (0.22 + 0.78 * spec)
	var r := float(g.r)
	var at: Vector2 = g.p
	var e := Vector2.from_angle(float(g.rot))
	var n := Vector2(-e.y, e.x) * (0.25 + 0.75 * absf(cos(float(g.phi) * 0.5)))
	_tri(at + e * r, at - e * r * 0.6 + n * r * 0.7, at - e * r * 0.5 - n * r * 0.8, Color(CRACK_HI, a), Color(0.62, 0.74, 0.95, a * 0.6), Color(0.62, 0.74, 0.95, a * 0.35))

## 銃口の閃光: 前へ長く、斜めに短い炎の筋と、明るい芯・広い光。
func _flash(f: Dictionary) -> void:
	var u := (clock - float(f.t0)) / 0.16
	var k := pow(1.0 - clampf(u, 0.0, 1.0), 1.6)
	if k <= 0.0:
		return
	var p: Vector2 = f.p
	var d: Vector2 = f.d
	# 広い光（照らされた空気）
	for i in range(5):
		var r := 34.0 + i * 34.0
		_disc(p + d * 18.0, r, Color(FLASH, 0.07 * k))
	# 炎の筋（前へ1本・斜め前へ2本・横へ2本）
	for spike in [[0.0, 70.0, 9.0], [0.55, 40.0, 6.0], [-0.55, 40.0, 6.0], [1.4, 22.0, 4.0], [-1.4, 22.0, 4.0]]:
		var dir := d.rotated(float(spike[0]))
		var reach := float(spike[1]) * (0.6 + 0.4 * k)
		var w := float(spike[2]) * k
		var side := Vector2(-dir.y, dir.x)
		_tri(p + side * w, p - side * w, p + dir * reach, Color(1, 0.95, 0.8, k), Color(1, 0.95, 0.8, k), Color(FLASH, 0.0))
	_disc(p, 9.0 * k + 3.0, Color(1, 1, 0.92, k))
	_disc(p, 18.0 * k + 4.0, Color(1, 0.85, 0.55, 0.5 * k))

func _disc(at: Vector2, r: float, c: Color) -> void:
	if c.a <= 0.0 or r <= 0.0:
		return
	at = at.round()
	var n := 10 if r < 12.0 else 18
	var base := _pts.size()
	_pts.append(at)
	_cols.append(c)
	for i in range(n):
		_pts.append(at + Vector2.from_angle(TAU * i / n) * r)
		_cols.append(Color(c, 0.0))
	for i in range(n):
		_idx.append_array([base, base + 1 + i, base + 1 + (i + 1) % n])

## 小さな四方の光（ひび・破片の煌めき）。
func _star(at: Vector2, ln: float, c: Color) -> void:
	if c.a <= 0.0:
		return
	at = at.round()
	for d in [Vector2(1, 0), Vector2(0, 1)]:
		var side := Vector2(-d.y, d.x)
		_tri(at - d * ln, at + side * 1.2, at + d * ln, Color(c, 0.0), c, Color(c, 0.0))
		_tri(at - d * ln, at - side * 1.2, at + d * ln, Color(c, 0.0), c, Color(c, 0.0))
	_quad(at, 1.0, c)

## 弾の筋: 銃口から画面へ、ごく短い時間で伸びて消える。
func _draw_tracer(ci: CanvasItem, t: Dictionary) -> void:
	var age := clock - float(t.t0)
	var grow := clampf(age / 0.035, 0.0, 1.0)
	var fade := 1.0 - clampf((age - 0.035) / 0.08, 0.0, 1.0)
	if fade <= 0.0:
		return
	var a: Vector2 = t.a
	var b: Vector2 = a.lerp(t.b, grow)
	ci.draw_line(a.round(), b.round(), Color(1, 0.8, 0.45, 0.35 * fade), 7.0)
	ci.draw_line(a.round(), b.round(), Color(1, 0.97, 0.85, 0.9 * fade), 2.0)
