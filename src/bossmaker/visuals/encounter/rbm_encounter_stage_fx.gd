extends RBMHeroFxBase
## 登場・撃破のエフェクト（2026-12-27。表示専用）。中身は各ボスのスクリプトの関数（build_fn(fx)・step_fn(fx, t)）。
## 部品はボスの技と同じ RBMHeroFxBase（焼いた爆発の本・割れる床・岩・床に当たる光）。座標は 640×360 の論理ドット（ステージの半分）。

var build_fn: Callable
var step_fn: Callable
## 背景だけを暗くする幕（いちばん後ろ）
var veil: ColorRect
var light: ColorRect
## この瞬間の明かり [[床の位置, 高さ, 大きさ, 色, 強さ], ...] と床を走る光の輪 [[中心, 半径, 強さ], ...]
var lights: Array = []
var waves: Array = []
var _layers: Array = []
var parts := {}
var _slabs: Array = []
## 床と壁の境の高さ（ドット）と、壁に光が届く割合（戦場の背景の絵ごと）
const STAGE := {"slime": [136.0, 0.30], "wolf": [147.0, 0.35], "knight": [144.0, 0.50], "golem": [143.0, 0.50], "ghost": [147.0, 0.50], "dragon": [133.0, 0.50],
	"astronaut": [121.0, 0.45], "musha": [138.0, 0.30], "gentleman": [112.0, 0.50], "plush": [146.0, 0.35], "hero_boss": [150.0, 0.55], "lion": [145.0, 0.40],
	"flower": [152.0, 0.50], "lava": [130.0, 0.50], "clock": [147.0, 0.60]}
var boss := ""
## 床を走る光の輪の色（その場の光に合わせる）
var ring_col := Color(1.0, 0.6, 0.25)
var _trail_mode := false

func _build() -> void:
	veil = ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.position = Vector2(-20, -20)
	veil.size = Vector2(680, 400)
	veil.visible = false
	back.add_child(veil)
	var line: Array = STAGE.get(boss, [146.0, 0.40])
	light = light_quad(back, float(line[0]), {"wall": float(line[1])})
	if build_fn.is_valid():
		build_fn.call(self)
	soften(self)

## 光のにじみ・薄れ方を網点でなく、なめらかにする（登場・撃破だけ。技のエフェクトは今までのまま）
static func soften(fx: RBMHeroFxBase) -> void:
	# 別の部品が持つ面（時計の盤・歯車・銀河など）も、光のにじみを網点にしない
	for root in [fx, fx.back, fx.front]:
		_soften_tree(root)
	for n in fx._warm:
		if not (n is CanvasItem):
			continue
		var m: Material = (n as CanvasItem).material
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("smooth_a", 1.0)
		var holder := (n as Node).get_parent()
		if holder is ColorRect and holder.has_meta("dust"):
			holder.set_meta("dust_melt", true)
	for pr in fx.get_property_list():
		var v: Variant = fx.get(pr["name"])
		if v is RBMFxLiquid:
			_soften_liquid(v)
		elif v is Dictionary:
			for key in v:
				if v[key] is RBMFxLiquid:
					_soften_liquid(v[key])

static func _soften_tree(n: Node) -> void:
	if n == null:
		return
	if n is CanvasItem and (n as CanvasItem).material is ShaderMaterial:
		((n as CanvasItem).material as ShaderMaterial).set_shader_parameter("smooth_a", 1.0)
	for c in n.get_children():
		_soften_tree(c)

static func _soften_liquid(l: RBMFxLiquid) -> void:
	(l.layer.display.material as ShaderMaterial).set_shader_parameter("smooth_a", 1.0)

func _step(t: float) -> void:
	lights = []
	waves = []
	for l in _layers:
		l.reset()
	if step_fn.is_valid():
		step_fn.call(self, t)
	for l in _layers:
		l.commit()
	show_lights(light, lights, waves)
	light_slabs()
	var d := float(view.get("dim", 0.0))
	veil.visible = d > 0.003
	veil.color = Color(Color(view.get("dim_col", Color.BLACK)), clampf(d, 0.0, 1.0))

## 割れた床: 消える時は網点でまだらにせず、すっと薄くする
func show_slab(q: ColorRect, center: Vector2, age: float, opt: Dictionary = {}) -> void:
	var o := opt
	if opt.has("fade"):
		o = opt.duplicate()
		o["fade"] = 1.0 if float(opt["fade"]) > 0.0 else 0.0
		sp(q, {"soft": clampf(float(opt["fade"]), 0.0, 1.0)})
	super.show_slab(q, center, age, o)
	if q.visible and not _slabs.has(q):
		_slabs.append(q)

## 床と壁に当たる光
func show_lights(q: ColorRect, lights_: Array, waves_: Array = [], opt: Dictionary = {}) -> void:
	super.show_lights(q, lights_, waves_, {"wave_col": Vector3(ring_col.r, ring_col.g, ring_col.b)}.merged(opt, true))
	# 先に描いておく処理（_prewarm）が 2×2 に縮めたままにしないよう、使う時に大きさを戻す
	if q.visible:
		q.position = -_bg_shift - Vector2(16, 16)
		q.size = Vector2(672, 392)

## 割れた床の板にも、まわりの床と同じ明かりを当てる（板だけ暗い円に見えないように）。show_lights の後に呼ぶ
func light_slabs() -> void:
	if _slabs.is_empty():
		return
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
	var n := la.size()
	var m := wa.size()
	while la.size() < 6:
		la.append(Vector4.ZERO)
		ca.append(Vector4.ZERO)
	while wa.size() < 3:
		wa.append(Vector4.ZERO)
	for q in _slabs:
		if is_instance_valid(q):
			sp(q, {"lamps": la, "lamp_cols": ca, "lamp_n": n, "rings": wa, "ring_n": m, "wave_col": Vector3(ring_col.r, ring_col.g, ring_col.b)})
	_slabs.clear()

## 床を走る輪。登場・撃破では、ちりを点々で欠かさず透明度で薄くする
func wave_quad(parent: Node, colors: Array, params: Dictionary = {}) -> ColorRect:
	return super.wave_quad(parent, colors, params.merged({"smooth_a": 1.0}))

## 毎コマ空にして描き直す層（粒・岩・線・液体）を登録する
func live(layer_: Variant) -> Variant:
	_layers.append(layer_)
	return layer_

func lamp(floor_pos: Vector2, height: float, reach: float, col: Color, power: float) -> void:
	if power > 0.004:
		lights.append([floor_pos, height, reach, col, power])

## 体を包む炎（くり返す）。power 0〜1。low: 床を這う低い炎（前に置いても体を隠さない）
func blaze(q: ColorRect, at: Vector2, k: float, t: float, power: float, low: bool = false, opt: Dictionary = {}) -> void:
	if power <= 0.01:
		q.visible = false
		return
	var o := {"rate": 1.0, "heat": 0.98, "light": 0.8, "tail": 1.0, "foot": 1.0, "cover": 0.50, "erode": clampf(1.0 - 1.25 * power, 0.0, 1.0), "stretch": Vector2(1.36, 0.56) if low else Vector2.ONE}
	o.merge(opt, true)
	show_loop(q, at, k * (0.55 + 0.45 * power), t, o)

const MIST = preload("res://src/bossmaker/visuals/encounter/shaders/rbm_encounter_mist.gdshader")
const BODY = preload("res://src/bossmaker/visuals/encounter/shaders/rbm_defeat_body.gdshader")

## この場面（RBMFxBook.SCENES の名前）が使う物を、事前読み込みの一覧へ足す。霧と、崩れる体のシェーダーも一緒に用意しておく
static func add_warm(out: Array[String], scene: String) -> void:
	if not RBMFxBook.SCENES.has(scene):
		return
	RBMFxBook.add_warm(out, scene)
	out.append(MIST.resource_path)
	if scene.begins_with("defeat:"):
		out.append(BODY.resource_path)

## 霧（pal は暗→明の7色）
func mist_quad(parent: Node, colors: Array, params: Dictionary = {}) -> ColorRect:
	var q := ColorRect.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.visible = false
	var m := ShaderMaterial.new()
	m.shader = MIST
	m.set_shader_parameter("pal", RBMHeroFx.pal(colors))
	for k in params:
		m.set_shader_parameter(k, params[k])
	q.material = m
	parent.add_child(q)
	_warm.append(q)
	return q

## area: 霧の広がる範囲（ドット）。opt: hole(Vector4 吹き払われた所) lit/lit_at・lit2/lit2_at(色と 中心xy・届く距離) cover flow
func show_mist(q: ColorRect, area: Rect2, t: float, power: float, opt: Dictionary = {}) -> void:
	q.visible = power > 0.02
	if not q.visible:
		return
	q.position = area.position.floor()
	q.size = area.size.ceil()
	var v := {"size": q.size, "origin": q.position, "t": t, "power": power}
	v.merge(opt, true)
	sp(q, v)

## まわりから o へ吸い寄せられる光の粒（短い尾。長い線は出さない）
func gather(b: RBMHeroFxBatch, o: Vector2, t: float, n: int, seed_: int, r1: float, col: Color, power: float, rate: float = 1.4, squash: float = 0.8) -> void:
	if power <= 0.02:
		return
	for i in range(n):
		var u := fposmod(t * rate * (0.7 + 0.6 * RBMHeroFx.r(i, seed_)) + RBMHeroFx.r(i, seed_ + 1), 1.0)
		var th := TAU * RBMHeroFx.r(i, seed_ + 2) + 1.6 * u
		var r := r1 * (0.55 + 0.45 * RBMHeroFx.r(i, seed_ + 3)) * (1.0 - u * u)
		var p := o + Vector2(cos(th), sin(th) * squash) * r
		var q := o + Vector2(cos(th - 0.10), sin(th - 0.10) * squash) * (r + 1.5 + 4.0 * u)
		var a := power * smoothstep(0.0, 0.25, u)
		b.line(q, p, 1.0, Color(col, 0.0), Color(col, a))
		b.dot_px(p, 0.8, Color(col.lerp(Color.WHITE, 0.5 * u), a))

## 絵を1画素=1ドットで文字から作る（rows の文字 → cols の色。空白・点は透明）
static func pixel_art(rows: Array, cols: Dictionary) -> ImageTexture:
	var w := 0
	for r in rows:
		w = maxi(w, str(r).length())
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	for y in range(rows.size()):
		var line_ := str(rows[y])
		for x in range(line_.length()):
			if cols.has(line_[x]):
				img.set_pixel(x, y, cols[line_[x]])
	return ImageTexture.create_from_image(img)

## 光のまたたき（先の細い十字）。size: 腕の長さ（ドット）
func twinkle(b: RBMHeroFxBatch, p: Vector2, size: float, col: Color) -> void:
	if size < 0.8 or col.a <= 0.02:
		return
	var tip := Color(col, 0.0)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var l := size if d.y == 0.0 else size * 0.8
		b.spike(p, d, l, maxf(1.2, size * 0.20), col, tip)
	b.dot_px(p, maxf(1.0, size * 0.16), Color(1, 1, 1, col.a))

## 稲妻（黒い芯のまわりが光る）。add: 光の層、dark: 黒い芯の層（null なら白い芯）
func bolt(add: RBMHeroFxBatch, dark: RBMHeroFxBatch, a: Vector2, c: Vector2, seed_: int, wide: float, col: Color, core: Color, segs: int = 9, amp: float = 0.2) -> void:
	arc(add, a, c, seed_, wide * 2.2, Color(col, col.a * 0.55), col, segs, amp)
	arc(add, a, c, seed_, wide, col, core, segs, amp)
	if dark != null:
		arc(dark, a, c, seed_, wide * 0.62, Color(0.02, 0.0, 0.015, core.a), Color(0.02, 0.0, 0.015, core.a), segs, amp)

## 煙・湯気・土ぼこりの粒の層。登場・撃破では、網点で欠けずに透明度で薄れて消える
func puff_layer(parent: Node, fire: Array = RBMFxBook.FIRE, smoke: Array = RBMFxBook.ASH) -> RBMFxSprites:
	var s := super.puff_layer(parent, fire, smoke)
	(s.material as ShaderMaterial).set_shader_parameter("smooth_a", 1.0)
	return s

## 熱の無い煙・土ぼこりは、小さな玉に割れる後半のコマを使わず、ふくらんだまま透けて消える
func book_puff(pf: RBMFxSprites, p: Vector2, size_: float, u: float, i: int, heat: float = 1.0, light: float = 1.0, fade: float = 1.0) -> void:
	if _trail_mode:
		# 飛ぶ岩の尾: 玉に割れるコマを使わず、1本の煙の帯として細く透けて消える
		super.book_puff(pf, p, size_, 0.12 + 0.30 * u, i, heat * (1.0 - smoothstep(0.0, 0.7, u)), light * 0.92, fade * 0.85 * pow(1.0 - u, 1.3))
		return
	if heat <= 0.30 and u >= 0.0 and u < 1.0:
		# 土ぼこり・湯気・煙: 玉に割れる後半のコマを使わず、ふくらんだまま透けて消える。
		# どの粒も上から光が当たって見えるように向きは回さず、少し横長にして、重なりを1つの塊に見せる
		var k := fade * (1.0 - smoothstep(0.42, 1.0, u))
		if k > 0.0:
			pf.add(p, size_ * 1.12, clampi(int(minf(u, 0.10 + 0.40 * u) * 32.0), 0, 31), Color(clampf(heat * 0.5, 0.0, 1.0), 0.0, clampf(light * 0.5, 0.0, 1.0), k), i % 2 == 1, (RBMHeroFx.r(i, 977) - 0.5) * 1.0, Vector2(1.18, 0.90))
		return
	super.book_puff(pf, p, size_, u, i, heat, light, fade)

## 立ちのぼる煙・噴き出す湯気の1粒。流れの向き dir へ長く伸ばし、大きさと横の位置を粒ごとに変えて、
## 円盤を積み重ねた形に見せない。先へ行くほど小さくほどけて消える（呼ぶ側は粒の順を混ぜて足す）
func plume_puff(pf: RBMFxSprites, p: Vector2, size_: float, u: float, i: int, dir: Vector2, light: float = 1.0, fade: float = 1.0) -> void:
	if u <= 0.0 or u >= 1.0 or fade <= 0.0:
		return
	var big := size_ * (0.80 + 0.50 * RBMHeroFx.r(i, 981)) * (0.78 + 0.62 * smoothstep(0.10, 1.0, u))
	var q := p + Vector2(-dir.y, dir.x) * (RBMHeroFx.r(i, 982) - 0.5) * size_ * (0.34 + 0.80 * u) + dir * (RBMHeroFx.r(i, 983) - 0.5) * size_ * 0.36
	pf.add(q, big * 1.12, clampi(int((0.10 + 0.36 * u) * 32.0) + i % 4, 0, 31), Color(0.0, 0.0, clampf(light * (0.90 + 0.20 * RBMHeroFx.r(i, 984)) * 0.5, 0.0, 1.0), fade * smoothstep(0.0, 0.07, u) * pow(1.0 - smoothstep(0.22, 1.0, u), 1.35)), RBMHeroFx.r(i, 985) > 0.5, (RBMHeroFx.r(i, 977) - 0.5) * 1.3, Vector2(lerpf(0.94, 1.28, absf(dir.x)), lerpf(0.94, 1.36, absf(dir.y))))

## 消えた灯や銃口から立つ細い煙の筋: from〜stop 秒のあいだ m から出て、うねりながら幅が広がって消える（2本がからむ）。b は加算しない面
func smoke_line(b: RBMHeroFxBatch, m: Vector2, t: float, from: float, stop: float, col: Color, life: float = 1.55, rise: float = 56.0, wide: float = 1.0) -> void:
	const N := 34
	var edge := Color(col.r * 0.62, col.g * 0.62, col.b * 0.74, 0.0)
	for strand in range(2):
		var prev := Vector2.ZERO
		var pw := 0.0
		var pa := 0.0
		var has := false
		for j in range(N + 1):
			var age_ := life * float(j) / N
			var te := t - age_
			if te < from or te > stop:
				has = false
				continue
			var u := age_ / life
			var swing := (0.8 + 7.2 * u) * minf(1.0, age_ * 1.8) * wide
			var x := sin(age_ * 6.4 - te * 2.6 + strand * 1.3) * swing + sin(age_ * 13.0 + te * 4.1 + strand * 2.0) * swing * 0.28 - 6.0 * u
			var q := m + Vector2(x, -rise * age_ * (1.0 - 0.26 * u))
			var w := (0.9 + 4.6 * u) * (1.0 if strand == 0 else 0.6) * wide
			var al := (1.0 if strand == 0 else 0.74) * col.a * pow(1.0 - u, 1.25) * minf(1.0, age_ * 14.0 + 0.4) * minf(1.0, (stop - te) * 8.0)
			if has:
				var d := q - prev
				var n := Vector2(-d.y, d.x).normalized() if d.length() > 0.01 else Vector2.RIGHT
				var c0 := Color(col, pa)
				var c1 := Color(col, al)
				b.quad(prev - n * pw, q - n * w, q, prev, edge, edge, c1, c0)
				b.quad(prev, q, q + n * w, prev + n * pw, c0, c1, edge, edge)
			prev = q
			pw = w
			pa = al
			has = true

## 燃えている粒（冷えた後も同じ絵のまま変わっていく）
func fire_puff(pf: RBMFxSprites, p: Vector2, size_: float, u: float, i: int, heat: float = 1.0, light: float = 1.0, fade: float = 1.0) -> void:
	super.book_puff(pf, p, size_, u, i, heat, light, fade)

## 岩の尾は大噴火（trail 0.28 以上）だけ。大きい岩だけがすき間なく引く（玉の連なりに見えないように）
func debris(rk: RBMFxSprites, pf: RBMFxSprites, o: Vector2, age: float, n: int, seed_: int, opt: Dictionary = {}) -> void:
	_trail_mode = true
	super.debris(rk, pf, o, age, n, seed_, opt.merged({"trail_step": 0.010, "trail_min": 0.48, "trail_wide": 1.25}) if float(opt.get("trail", 0.0)) >= 0.28 else opt.merged({"trail": 0.0}, true))
	_trail_mode = false

## はじけ飛ぶしずく: 通ってきた道すじへ細くなる尾を引く（形は RBMFxLiquid.spray）
func drops(lq: RBMFxLiquid, o: Vector2, age: float, n: int, seed_: int, opt: Dictionary = {}) -> void:
	lq.spray(o, age, n, seed_, opt)

## 葉・花びら・鱗。向き rot・こちらへ見えている幅 face（0〜1）。cols: [暗い面, 明るい面, 照り]
func leaf(b: RBMHeroFxBatch, p: Vector2, length: float, wide: float, rot: float, face: float, cols: Array, fade: float = 1.0) -> void:
	if fade <= 0.02:
		return
	var d := Vector2.from_angle(rot)
	var n := Vector2(-d.y, d.x) * maxf(wide * face, 0.6)
	var a := p - d * length
	var c := p + d * length
	var m := p - d * length * 0.18
	var dk := Color(cols[0], fade)
	var lt := Color(cols[1], fade)
	b.tri(a, m + n, c, dk, dk, dk)
	b.tri(a, m - n, c, lt, lt, lt)
	if face > 0.62 and wide >= 2.0:
		var hi := Color(cols[2], fade)
		b.tri(a.lerp(m - n, 0.35), m - n * 0.85, m - n * 0.2 + d * length * 0.2, hi, lt, lt)

## 床を走る光の輪。col: その場の光の色
func ripple(floor_pos: Vector2, radius: float, power: float, col: Color = Color(1.0, 0.6, 0.25)) -> void:
	if power > 0.004:
		ring_col = col
		waves.append([floor_pos, radius, power])

const PETAL_SHAPE := [[-1.0, 0.10], [-0.55, 0.60], [0.0, 1.0], [0.5, 0.92], [0.86, 0.52], [1.0, 0.10]]
## 鱗の形（根元が広く、先がすぼまる盾の形）
const SCALE_SHAPE := [[-1.0, 0.74], [-0.72, 0.98], [-0.10, 1.0], [0.34, 0.80], [0.70, 0.46], [1.0, 0.04]]
## 花びら（先の丸い形・影の側と明るい側）。length: 長さの半分、wide: 幅の半分、face: こちらへ見えている幅（-1〜1、負は裏）。cols: [縁, 影, 中, 明]
func petal3(b: RBMHeroFxBatch, p: Vector2, length: float, wide: float, rot: float, face: float, cols: Array, fade: float = 1.0, shape: Array = PETAL_SHAPE) -> void:
	if fade <= 0.02:
		return
	var d := Vector2.from_angle(rot)
	var n := Vector2(-d.y, d.x)
	var w := maxf(wide * absf(face), 0.7)
	var ln := Color(cols[0], fade * 0.9)
	var lo := Color(cols[1 if face > 0.0 else 0], fade)
	var mi := Color(cols[2 if face > 0.0 else 1], fade)
	var hi := Color(cols[3 if face > 0.0 else 2], fade)
	for i in range(shape.size() - 1):
		var a0 := p + d * (length + 0.8) * float(shape[i][0])
		var a1 := p + d * (length + 0.8) * float(shape[i + 1][0])
		var w0 := n * (w * float(shape[i][1]) + 0.8)
		var w1 := n * (w * float(shape[i + 1][1]) + 0.8)
		b.quad(a0 - w0, a1 - w1, a1 + w1, a0 + w0, ln, ln, ln, ln)
	for i in range(shape.size() - 1):
		var a0 := p + d * length * float(shape[i][0])
		var a1 := p + d * length * float(shape[i + 1][0])
		var w0 := n * w * float(shape[i][1])
		var w1 := n * w * float(shape[i + 1][1])
		var c0 := lo if i == 0 else mi
		b.quad(a0, a1, a1 + w1, a0 + w0, c0, lo.lerp(mi, 0.4), lo, lo)
		b.quad(a0 - w0, a1 - w1, a1, a0, c0, hi, mi, c0)

## 竜の鱗（根元が平らで先がとがった盾の形・先の縁の光・内側の年輪・暗い根元）。face: こちらへ見えている幅、flat: 縦のつぶれ（床に寝ている時は小さく）、
## hot: 炎に照らされて赤く焼けた具合（0〜1）。cols: [縁, 影, 中, 明, 照り]。burn: 焼けた時の色（同じ並び）
func scale3(b: RBMHeroFxBatch, p: Vector2, length: float, wide: float, rot: float, face: float, flat: float, hot: float, cols: Array, fade: float = 1.0, burn: Array = []) -> void:
	if fade <= 0.02:
		return
	var sq := Vector2(1.0, flat)
	var d := Vector2.from_angle(rot)
	var n := Vector2(-d.y, d.x) * sq
	d *= sq
	var w := maxf(wide * absf(face), 1.0)
	var glow := burn if burn.size() == 5 else [Color("#2a0c06"), Color("#7a2a0c"), Color("#d8641c"), Color("#ffb040"), Color("#fff0b8")]
	var c: Array[Color] = []
	for i in range(5):
		var mix_ := (cols[i] as Color).lerp(glow[i], hot)
		c.append(Color(mix_, fade))
	for i in range(SCALE_SHAPE.size() - 1):
		var a0 := p + d * (length + 1.0) * float(SCALE_SHAPE[i][0])
		var a1 := p + d * (length + 1.0) * float(SCALE_SHAPE[i + 1][0])
		var w0 := n * (w * float(SCALE_SHAPE[i][1]) + 1.0)
		var w1 := n * (w * float(SCALE_SHAPE[i + 1][1]) + 1.0)
		b.quad(a0 - w0, a1 - w1, a1 + w1, a0 + w0, c[0], c[0], c[0], c[0])
	for i in range(SCALE_SHAPE.size() - 1):
		var a0 := p + d * length * float(SCALE_SHAPE[i][0])
		var a1 := p + d * length * float(SCALE_SHAPE[i + 1][0])
		var w0 := n * w * float(SCALE_SHAPE[i][1])
		var w1 := n * w * float(SCALE_SHAPE[i + 1][1])
		var u := float(i) / float(SCALE_SHAPE.size() - 1)
		# 根元（隣の鱗に隠れていた所）は暗く、先へ向かって明るい
		var body := c[1].lerp(c[2], smoothstep(0.0, 0.75, u))
		if i == 0:
			body = c[0].lerp(c[1], 0.45)
		b.quad(a0 - w0, a1 - w1, a1 + w1, a0 + w0, body, body, body, body)
	if w > wide * 0.40:
		# 先のとがった縁に沿って光る帯と、内側の年輪の筋
		for k in range(2):
			var in_ := 0.80 - 0.34 * k
			var tip := p + d * length * (0.80 - 0.42 * k)
			var from_ := p - d * length * (0.04 + 0.34 * k)
			var c0: Color = c[3] if k == 0 else c[2].lerp(c[3], 0.45)
			b.line(from_ - n * w * in_, tip, 1.0, c0, c0.lerp(c[4], 0.55 if k == 0 else 0.0))
			b.line(tip, from_ + n * w * in_, 1.0, c0.lerp(c[2], 0.25), c0.lerp(c[1], 0.55))
		b.line(p - d * length * 0.52 - n * w * 0.58, p - d * length * 0.10 - n * w * 0.62, 1.0, c[4], Color(c[4], 0.5 * fade))

## 天井からこぼれる砂の筋: 細かい粒が、重さで速くなりながら落ちる（点の列に見えないよう、短い線で描く）
func sand_fall(b: RBMHeroFxBatch, from: Vector2, floor_y: float, s: float, seed_: int, dark: Color, light_: Color, n: int = 46, pour: float = 0.46, wide: float = 3.0) -> void:
	for i in range(n):
		var a := s - pour * float(i) / float(n)
		if a <= 0.0:
			break
		var y := from.y + 210.0 * a * a
		if y > floor_y:
			continue
		var c := dark.lerp(light_, pow(RBMHeroFx.r(i, seed_), 1.6))
		var x := from.x + (RBMHeroFx.r(i, seed_ + 1) - 0.5) * (wide + 9.0 * a)
		b.line(Vector2(x, y - minf(y - from.y, 2.0 + 12.6 * a)), Vector2(x, y), 1.0, Color(c, 0.08), Color(c, 0.62))

## 歯車（厚みつき）。flat: 縦のつぶれ（床に寝ている時は小さく）。cols: [縁, 影, 中, 明]
func cog(b: RBMHeroFxBatch, c: Vector2, r: float, teeth: int, rot: float, flat: float, cols: Array, fade: float = 1.0) -> void:
	if fade <= 0.02:
		return
	var n := teeth * 4
	for layer_ in range(2):
		var o := c + (Vector2(0, 1.6 * (1.2 - flat)) if layer_ == 0 else Vector2.ZERO)
		var prev := Vector2.ZERO
		var hp := Vector2.ZERO
		for i in range(n + 1):
			var th := rot + TAU * i / n
			var rr := r if i % 4 < 2 else r * 0.76
			var u := Vector2(cos(th), sin(th) * flat)
			var q := o + u * rr
			var h := o + u * r * 0.30
			if i > 0:
				var lit := clampf(0.5 - 0.5 * (cos(th) * 0.6 + sin(th) * 0.8), 0.0, 1.0)
				var col: Color = cols[0] if layer_ == 0 else (cols[1] as Color).lerp(cols[3], lit)
				var inn: Color = cols[0] if layer_ == 0 else (cols[2] as Color)
				b.quad(hp, prev, q, h, Color(inn, fade), Color(col, fade), Color(col, fade), Color(inn, fade))
			prev = q
			hp = h

## 割れたガラスの板。face: こちらへ見えている幅。cols: [暗, 中, 明]
func pane(b: RBMHeroFxBatch, p: Vector2, size_: float, seed_: int, rot: float, face: float, cols: Array, fade: float = 1.0) -> void:
	if fade <= 0.02:
		return
	var pts := PackedVector2Array()
	var n := 4 + seed_ % 2
	for i in range(n):
		var th := TAU * (i + 0.55 * RBMHeroFx.r(i, seed_)) / n
		var rr := size_ * (0.55 + 0.45 * RBMHeroFx.r(i, seed_ + 7))
		pts.append(p + (Vector2(cos(th) * rr, sin(th) * rr * maxf(absf(face), 0.10))).rotated(rot))
	var glint := absf(face) > 0.80
	for i in range(1, n - 1):
		var a: Color = cols[2] if glint else cols[1]
		b.tri(pts[0], pts[i], pts[i + 1], Color(a, fade), Color(cols[1], fade), Color(cols[0], fade))
	for i in range(n):
		b.line(pts[i], pts[(i + 1) % n], 0.8, Color(cols[2], fade), Color(cols[1], fade))

## 光の筋（上の幅 w0 → 下の幅 w1）。両端はなめらかに消え、中に濃淡の筋がゆっくり動く
func beam(b: RBMHeroFxBatch, src: Vector2, to: Vector2, w0: float, w1: float, col: Color, t: float, top_k: float = 0.4, seed_: float = 0.0) -> void:
	if col.a <= 0.004:
		return
	var n := 26
	for i in range(n):
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var k0 := col.a * _beam_k(u0, t, seed_)
		var k1 := col.a * _beam_k(u1, t, seed_)
		b.quad(src + Vector2(lerpf(-w0, w0, u0), 0), src + Vector2(lerpf(-w0, w0, u1), 0), to + Vector2(lerpf(-w1, w1, u1), 0), to + Vector2(lerpf(-w1, w1, u0), 0),
			Color(col, k0 * top_k), Color(col, k1 * top_k), Color(col, k1), Color(col, k0))
		# 床に当たる所は四角く切らず、丸くぼかして終える
		var e0 := to + Vector2(lerpf(-w1, w1, u0), 0)
		var e1 := to + Vector2(lerpf(-w1, w1, u1), 0)
		var d0 := w1 * 0.24 * sqrt(maxf(0.0, 1.0 - pow(2.0 * u0 - 1.0, 2.0)))
		var d1 := w1 * 0.24 * sqrt(maxf(0.0, 1.0 - pow(2.0 * u1 - 1.0, 2.0)))
		b.quad(e0, e1, e1 + Vector2(0, d1), e0 + Vector2(0, d0), Color(col, k0), Color(col, k1), Color(col, 0.0), Color(col, 0.0))

static func _beam_k(u: float, t: float, s: float) -> float:
	var soft := smoothstep(0.0, 0.30, u) * smoothstep(1.0, 0.70, u)
	return soft * (0.72 + 0.16 * sin(u * 19.0 + t * 0.7 + s) + 0.12 * sin(u * 37.0 - t * 0.9 + s * 2.0))

## 光の中を漂うちり
func motes(b: RBMHeroFxBatch, area: Rect2, t: float, n: int, seed_: int, col: Color, fall: float = 0.06) -> void:
	if col.a <= 0.01:
		return
	for i in range(n):
		var s := fposmod(t * fall * (0.6 + 0.8 * RBMHeroFx.r(i, seed_)) + RBMHeroFx.r(i, seed_ + 1), 1.0)
		var q := area.position + Vector2(area.size.x * RBMHeroFx.r(i, seed_ + 2) + 4.0 * sin(t * 0.9 + i * 1.3), area.size.y * s)
		b.dot_px(q, 1.0 if i % 4 != 0 else 1.6, Color(col, col.a * sin(PI * s) * (0.55 + 0.45 * sin(t * 2.0 + i * 1.9))))

## 刃や目から立つ小さな炎（lo から tip へ細くなる。cols: [外側の暗い色, 中の色, 芯の色]、足し算の束へ描く）
func flame_edge(b: RBMHeroFxBatch, lo: Vector2, tip: Vector2, wide: float, t: float, power: float, cols: Array, seed_: float = 0.0, base_k: float = 0.45) -> void:
	if power <= 0.02:
		return
	var d := tip - lo
	var n := int(ceilf(d.length()))
	if n < 2:
		return
	var dir := d / float(n)
	var side := Vector2(-dir.y, dir.x)
	var widths := [1.0, 0.62, 0.28]
	for layer in range(3):
		var col: Color = cols[layer]
		col.a *= power
		for i in range(n):
			var u := float(i) / n
			var taper := lerpf(base_k, 1.0, smoothstep(0.0, 0.25, u)) * pow(1.0 - u, 0.8)
			var l := wide * taper * (0.35 + 0.65 * _lick(u * d.length() * 0.16 - t * 7.0, seed_)) * float(widths[layer])
			var r_ := wide * taper * (0.35 + 0.65 * _lick(u * d.length() * 0.16 - t * 7.0 + 31.0, seed_ + 5.0)) * float(widths[layer])
			if l + r_ < 0.8:
				continue
			var c := lo + dir * (float(i) + 0.5) + side * sin(u * 6.0 - t * 9.0 + seed_) * wide * 0.28 * u
			b.line(c - side * l, c + side * r_, 1.0, col, col)

static func _lick(x: float, s: float) -> float:
	return clampf(0.5 + 0.30 * sin(x * 2.1 + s) + 0.22 * sin(x * 4.7 + s * 1.7) + 0.14 * sin(x * 9.3 - s), 0.0, 1.0)

## 床を左右へ走る土煙（粒）。a: 起きてからの秒
func dust_run(pf: RBMFxSprites, g: Vector2, a: float, n: int, seed_: int, reach: float, size_: float, from: float = 16.0, life: float = 0.75, up: float = 9.0, light: float = 0.95) -> void:
	# 等間隔に並べて重ね、低い1つの帯に見せる（離れた玉にしない）。外側ほど小さく、低い
	var m := maxi(1, n / 2)
	for i in range(n):
		var u := (a - 0.03 * RBMHeroFx.r(i, seed_)) / (life * (0.80 + 0.45 * RBMHeroFx.r(i, seed_ + 1)))
		if u <= 0.0 or u >= 1.0:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var q := (float(i / 2) + 0.2 + 0.6 * RBMHeroFx.r(i, seed_ + 2)) / float(m)
		var out := (1.0 - exp(-4.2 * a)) * reach * (0.08 + 0.92 * q)
		var big := size_ * (1.55 - 0.60 * q) * (0.85 + 0.30 * RBMHeroFx.r(i, seed_ + 4)) * (0.55 + 0.65 * sqrt(u))
		book_puff(pf, g + Vector2(side * (from * (0.35 + 0.65 * q) + out), 5.0 - 6.0 * RBMHeroFx.r(i, seed_ + 3) - big * 0.16 - up * u * (1.1 - 0.5 * q)), big, 0.14 + 0.80 * u, i, 0.0, light * (0.90 + 0.18 * RBMHeroFx.r(i, seed_ + 5)), 0.92)

## 風に運ばれる木の葉など。a: 風が起きてからの秒（負は出さない）
func leaves(b: RBMHeroFxBatch, a: float, n: int, seed_: int, area: Rect2, vel: Vector2, life: float, cols: Array, size_: float = 3.2, swirl: float = 10.0) -> void:
	for i in range(n):
		var s := a - 0.35 * RBMHeroFx.r(i, seed_)
		var li := life * (0.7 + 0.6 * RBMHeroFx.r(i, seed_ + 1))
		if s <= 0.0 or s >= li:
			continue
		var u := s / li
		var q := area.position + area.size * Vector2(RBMHeroFx.r(i, seed_ + 2), RBMHeroFx.r(i, seed_ + 3)) + vel * s * (0.6 + 0.8 * RBMHeroFx.r(i, seed_ + 4)) + Vector2(0, sin(s * (6.0 + 3.0 * RBMHeroFx.r(i, seed_ + 5)) + i) * swirl)
		leaf(b, q.floor(), size_ * (0.7 + 0.6 * RBMHeroFx.r(i, seed_ + 6)), size_ * 0.5, s * (5.0 + 5.0 * RBMHeroFx.r(i, seed_ + 7)) + i, absf(cos(s * 7.0 + i)), cols, minf(1.0, u * 8.0) * (1.0 - smoothstep(0.8, 1.0, u)))
