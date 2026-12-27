extends "res://src/bossmaker/visuals/encounter/rbm_defeat_base.gd"
## HP での撃破の、床・光・岩・煙まで動く版の共通部分（2026-12-27。表示専用。戦闘の状態・乱数・保存データには触れない）。
## 各ボスは build(fx)（部品を作る）・pose(t, dt)（本体と音）・step(fx, t)（エフェクト）を書く。エフェクトの座標は論理ドット（ステージの半分）。
## とどめの瞬間（blow_*）は、細い光の線と丸い閃光の代わりに、そのボスの体から欠片が飛び、足元の床が光って土煙が立つ。

const StageFx = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_stage_fx.gd")
const StageHost = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_stage_host.gd")
const Shards = preload("res://src/bossmaker/visuals/encounter/rbm_sprite_shards.gd")

var host: RBMFxHost
var fx: RBMHeroFxBase
## 本体のシェーダーの値（ひび・燃え広がり・色）
var body := {}
## とどめの命中からの、スローを掛けた秒（begin の後もそのまま続く）
var blow_t := -1.0
## とどめの瞬間の色。chips: 飛ぶ欠片の岩の7色（空なら出さない）。glare: 床の光の強さ（明るい草地では弱める）
var blow := {"hot": Color("#fff6dc"), "cool": Color("#ff9a48"), "light": Color(1.0, 0.82, 0.55), "chips": RBMFxBook.ROCK, "count": 12, "size": 6.0, "dust": RBMFxBook.DUST, "spark": 26}
## 本体とは別にもう1体描く物（抜け出す魂など）。{pose, foot, flip, mod} と、そのシェーダーの値
var soul := {}
var soul_body := {}
var _touched := {}
var _bits: Dictionary = {}

func setup() -> void:
	super.setup()
	var m := ShaderMaterial.new()
	m.shader = StageFx.BODY
	p.boss_dissolve.material = m
	var m2 := ShaderMaterial.new()
	m2.shader = StageFx.BODY
	p.boss_flat.material = m2
	prepare()
	fx = StageFx.new()
	fx.boss = p.boss
	fx.build_fn = _build_all
	fx.step_fn = _step_all
	host = StageHost.make(p.stage, p.boss_body, fx, ally_feet())
	p.top.tree_exiting.connect(_on_top_exiting, CONNECT_ONE_SHOT)

## 部品を作る前の用意（色を決めるなど）
func prepare() -> void:
	pass

func build(_f: RBMHeroFxBase) -> void:
	pass

func step(_f: RBMHeroFxBase, _t: float) -> void:
	pass

## とどめの瞬間に足す物（a: とどめからの秒。スローの分だけ遅い）
func step_blow(_f: RBMHeroFxBase, _a: float) -> void:
	pass

func act(_t: float, _dt: float) -> void:
	pass

func _build_all(f: RBMHeroFxBase) -> void:
	if not (blow["chips"] as Array).is_empty():
		_bits["rocks"] = f.live(f.rock_layer(f.front, blow["chips"], RBMFxBook.FIRE))
	_bits["puffs"] = f.live(f.puff_layer(f.back, RBMFxBook.FIRE, blow["dust"]))
	_bits["add"] = f.live(f.pixel_batch(f.front))
	build(f)

func _step_all(f: RBMHeroFxBase, t: float) -> void:
	if blow_t >= 0.0 and blow_t < 1.6:
		_step_hit(f, blow_t)
		step_blow(f, blow_t)
	if t >= 0.0:
		step(f, t)

## とどめの命中: 欠片と火花が打たれた向き（右）へ飛び、足元の床が一瞬照らされ、低い土煙が立つ
func _step_hit(f: RBMHeroFxBase, a: float) -> void:
	var c := dot(chest_point())
	var g := dot(home())
	var hot: Color = blow["hot"]
	var cool: Color = blow["cool"]
	var b: RBMHeroFxBatch = _bits["add"]
	f.flecks(b, c + Vector2(-6, 0), a, 0.55, int(blow["spark"]), 401, 430.0, hot, cool, -0.35, PI * 1.25, 190.0, 1.6)
	f.flecks(b, c + Vector2(-6, 0), a, 0.30, int(blow["spark"]) / 2, 409, 300.0, hot, cool, PI, PI * 0.9, 120.0, 1.2)
	if _bits.has("rocks"):
		f.debris(_bits["rocks"], null, g + Vector2(4, 0), a, int(blow["count"]), 411, {"speed": 110.0, "up": 150.0, "size": float(blow["size"]), "y0": g.y - c.y, "life": 1.3, "hot": 0.0, "area": Vector2(16, 6)})
	var pf: RBMFxSprites = _bits["puffs"]
	for i in range(14):
		var side := -1.0 if i % 2 == 0 else 1.0
		var u := (a - 0.02 * i / 14.0) / (0.55 + 0.35 * RBMHeroFx.r(i, 421))
		if u <= 0.0 or u >= 1.0:
			continue
		var out := (1.0 - exp(-4.0 * a)) * (18.0 + 40.0 * RBMHeroFx.r(i, 422))
		var q := g + Vector2(side * (22.0 + out), 2.0 - 5.0 * RBMHeroFx.r(i, 423) - 6.0 * u)
		f.book_puff(pf, q, (12.0 + 12.0 * RBMHeroFx.r(i, 424)) * (0.45 + 0.75 * sqrt(u)), 0.2 + 0.75 * u, i, 0.0, 0.95, 0.8)
	var li: Color = blow["light"]
	f.lamp(g, g.y - c.y, 120.0, li, (1.1 * exp(-9.0 * a) + 0.25 * exp(-3.0 * a)) * float(blow.get("glare", 1.0)))

# --- 流れ ------------------------------------------------------------------

func final_blow() -> void:
	impact_pose()
	p.set_motion_speed(SLOW_SPEED)
	p.camera.cut(2, chest_point() + Vector2(-70, 14))
	p.camera.shake(4, 0.4)
	p.sfx.play("enc:final_hit", 0.0)
	white = 1.0
	blow_t = 0.0

func final_advance(t: float, dt: float) -> void:
	white = 1.0 if t < 0.05 else maxf(0.0, 0.75 - (t - 0.05) / 0.16)
	blow_t += dt * p.motion_speed
	bs.foot = home() + Vector2(8 + roundf(10.0 * minf(1.0, t / 0.3)), 0)
	host.advance(-1.0, home())
	_apply_shake()
	if t >= SLOW_SECONDS and p.motion_speed < 1.0:
		p.set_motion_speed(1.0)
		p.camera.cut(1, Vector2(640, 360))

func begin() -> void:
	super.begin()
	white = 0.0
	if blow_t < 0.0:
		blow_t = 0.5

func advance(t: float, dt: float) -> void:
	age = t
	blow_t += dt
	act(t, dt)
	_hidden = gone and _was_gone
	_was_gone = gone
	host.advance(t, home())
	_apply_shake()
	_apply_allies(t)

func _apply_shake() -> void:
	var shake: Vector2 = fx.view.get("shake", Vector2.ZERO)
	if shake != Vector2.ZERO:
		p.camera._offset += (shake * 2.0 * p.camera.shake_strength()).snapped(Vector2(2, 2))
		p.camera.apply()

## 味方の反応: 爆風で少し押され、腕で顔をかばう（防御の姿勢）・明かりに照らされる・暗がりで暗くなる。勝利の動きが始まる前に元へ戻す
func _apply_allies(t: float) -> void:
	var keys: Array = p.stage.get("_party_keys")
	var visuals: Dictionary = p.stage.get("_visuals")
	var back_to_normal: bool = p.allies != null and t >= float(p.allies.t0) - 0.02
	var views: Array = fx.view.get("allies", [{}, {}, {}, {}])
	var dim := float(fx.view.get("dim", 0.0))
	var k := 1.0 - minf(dim * 0.73, 0.8)
	for i in range(keys.size()):
		var key := str(keys[i])
		var v: Control = visuals.get(key)
		if not is_instance_valid(v) or bool(p.stage.call("_unit_state", key).get("is_downed", false)):
			continue
		var a: Dictionary = views[i] if i < views.size() and not back_to_normal else {}
		var force := float(a.get("force", 0.0))
		var lit := float(a.get("lit", 0.0))
		var c := Color(k, k, k, 1.0)
		if lit > 0.0:
			c = c.lerp(Color(a.get("lit_col", Color.WHITE)) * 1.2, lit * 0.35)
			c.a = 1.0
		v.self_modulate = c
		if force > 0.02 or _touched.has(key):
			_touched[key] = true
			v.position = (Vector2(p.stage.get("_homes")[key]) + Vector2(-13.0 * force, 0.0) * 2.0).snapped(Vector2(2, 2))
			p.stage.call("_pose", key, 10 if force > 0.10 else 0)
			if back_to_normal:
				_touched.erase(key)
				v.position = Vector2(p.stage.get("_homes")[key])

## 爆風: age 秒前に起きた爆発の風が、手前の味方から順に届く
func gust(f: RBMHeroFxBase, a: float, power: float, life: float = 0.7) -> void:
	for i in range(4):
		var b := a - 0.05 - 0.03 * i
		var cur: Dictionary = f.view["allies"][i]
		cur["force"] = maxf(float(cur.get("force", 0.0)), power * RBMHeroFx.env(b, 0.0, 0.06, life * 0.35, life))

func ally_glow(f: RBMHeroFxBase, col: Color, power: float) -> void:
	for i in range(4):
		var cur: Dictionary = f.view["allies"][i]
		if power > float(cur.get("lit", 0.0)):
			cur["lit"] = power
			cur["lit_col"] = col

# --- 片付け ----------------------------------------------------------------

func _on_top_exiting() -> void:
	if _only_moved(p.top):
		var top_ref: WeakRef = weakref(p.top)
		(func():
			var top: Node = top_ref.get_ref() as Node
			if is_instance_valid(top) and not top.tree_exiting.is_connected(_on_top_exiting):
				top.tree_exiting.connect(_on_top_exiting, CONNECT_ONE_SHOT)).call_deferred()
		return
	_cleanup()

static func _only_moved(n: Node) -> bool:
	if not is_instance_valid(n):
		return false
	while n != null:
		if n.is_queued_for_deletion():
			return false
		n = n.get_parent()
	return true

func _cleanup() -> void:
	if is_instance_valid(host):
		host.queue_free()
	if not is_instance_valid(p.stage):
		return
	var visuals: Dictionary = p.stage.get("_visuals")
	for key in p.stage.get("_party_keys"):
		var v: Control = visuals.get(str(key))
		if is_instance_valid(v):
			v.self_modulate = Color.WHITE

# --- 本体 ------------------------------------------------------------------

func _draw_body(_ci: CanvasItem) -> void:
	pass

func _draw_flat(ci: CanvasItem) -> void:
	if soul.is_empty():
		return
	var m := p.boss_flat.material as ShaderMaterial
	for k in soul_body:
		m.set_shader_parameter(k, soul_body[k])
	var foot: Vector2 = Vector2(soul["foot"]).snapped(Vector2(2, 2))
	if bool(soul.get("flip", false)):
		ci.draw_set_transform(Vector2(2.0 * foot.x, 0.0), 0.0, Vector2(-1, 1))
	draw_soul(ci, foot, soul.get("mod", Color.WHITE))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func draw_soul(ci: CanvasItem, foot: Vector2, mod: Color) -> void:
	Sprites.draw(ci, asset, int(soul["pose"]), foot, mod, INF)

## 欠片の層は出し始めの1コマ遅れて映るので、本体は消えると決めた次のコマまで描く（1コマだけ何も無くならないように）
var _was_gone := false
var _hidden := false

func _draw_dissolve(ci: CanvasItem) -> void:
	if _hidden or bs.is_empty():
		return
	var m := p.boss_dissolve.material as ShaderMaterial
	for k in body:
		m.set_shader_parameter(k, body[k])
	m.set_shader_parameter("flash", white)
	var mod: Color = bs.get("mod", Color.WHITE)
	draw_sprite(ci, Color(mod, mod.a * float(bs.get("alpha", 1.0))))

# --- 道具 ------------------------------------------------------------------

## ステージの座標 → 論理ドット
static func dot(v: Vector2) -> Vector2:
	return v * 0.5

func ally_feet() -> Array:
	var out: Array = []
	for key in p.stage.get("_party_keys"):
		out.append(p.stage.call("_foot", str(key)))
	return out

func body_rect(pose: int = -1) -> Rect2:
	return Sprites.pose_rect(asset, int(bs.get("pose", 0)) if pose < 0 else pose, Vector2(bs.get("foot", home())))

## 絵の1点（キャンバスの画素）→ ステージの座標（今の足元で）
func canvas_to_stage(c: Vector2) -> Vector2:
	var m := Sprites.meta(asset)
	return ((Vector2(bs.get("foot", home())) + Vector2(0, sink)) + (c - Vector2(m.foot)) * float(m.scale)).round()

static var _imgs := {}
func pose_image(pose: int) -> Image:
	var k := asset + ":" + str(pose)
	if not _imgs.has(k):
		var tex := Sprites.texture(asset, pose)
		_imgs[k] = tex.get_image() if tex != null else null
	return _imgs[k]

## 今の本体の絵（pose）を、足元 foot（ステージ）に立っている形のまま欠片に割った物を作る。hub: 細かく割れる所（ステージ）。
## without: 割らずに残す所（絵の画素の矩形。その場に立ったままの剣など）
func shatter(parent: Node2D, pose: int, foot: Vector2, n: int, seed_: int, hub: Vector2, without: Array = []) -> Node2D:
	var img := pose_image(pose)
	var tex: Texture2D = Sprites.texture(asset, pose)
	if not without.is_empty():
		img = img.duplicate()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		for r in without:
			img.fill_rect(Rect2i(r), Color(0, 0, 0, 0))
		tex = ImageTexture.create_from_image(img)
	var s := Shards.make(parent, tex)
	var m := Sprites.meta(asset)
	var b: Array = m.poses[pose]["bbox"]
	var o := Sprites.origin(asset, foot) * 0.5
	s.cut(Rect2(b[0], b[1], b[2], b[3]), o, float(m.scale) * 0.5, n, seed_, hub * 0.5, img)
	return s

## 絵の一部分（part: 絵の画素の矩形）を1つの塊として切り出す（落ちる兜など）
func one_piece(parent: Node2D, pose: int, foot: Vector2, part: Rect2) -> Node2D:
	var s := Shards.make(parent, Sprites.texture(asset, pose))
	var k := float(Sprites.meta(asset).scale) * 0.5
	var c := part.get_center()
	var ts := Vector2(s.tex.get_size())
	var poly := PackedVector2Array()
	var uv := PackedVector2Array()
	for q in [part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y)]:
		poly.append((Vector2(q) - c) * k)
		uv.append(Vector2(q) / ts)
	s.pieces = [{"c": Sprites.origin(asset, foot) * 0.5 + c * k, "poly": poly, "uv": uv, "uvc": c / ts, "r": part.size.length() * 0.35 * k}]
	s.side = 0.0
	return s

## 絵の中の多角形（絵の画素）を1つの塊として切り出す（笠・帽子など）。origin: 絵の (0,0) の位置（ドット）、unit: 絵1画素が何ドットか
func one_shape(parent: Node2D, tex: Texture2D, points: Array, origin: Vector2, unit: float) -> Node2D:
	var s := Shards.make(parent, tex)
	var ts := Vector2(tex.get_size())
	var c := Vector2.ZERO
	for q in points:
		c += Vector2(q)
	c /= points.size()
	var poly := PackedVector2Array()
	var uv := PackedVector2Array()
	for q in points:
		poly.append((Vector2(q) - c) * unit)
		uv.append(Vector2(q) / ts)
	s.pieces = [{"c": origin + c * unit, "poly": poly, "uv": uv, "uvc": c / ts, "r": 10.0}]
	s.side = 0.0
	return s

## 絵の一部分だけを、立っている場所のまま描く
func draw_part(ci: CanvasItem, pose: int, foot: Vector2, part: Rect2, mod: Color = Color.WHITE) -> void:
	var k := float(Sprites.meta(asset).scale)
	ci.draw_texture_rect_region(Sprites.texture(asset, pose), Rect2(Sprites.origin(asset, foot) + part.position * k, part.size * k), part, mod)

## 割れた欠片を床へ落として積む。上の欠片ほど遅く崩れ、床で弾み、真ん中が高くなる。
## opt: wait(いちばん上が落ち始めるまで) loose(ばらつき) up grav wide(左右への散り) mound(山の高さ) span(山の半分の幅) spin puff(落ちた所の土煙の割合) lit(Color)
func rubble(f: RBMHeroFxBase, sh: Node2D, g: Vector2, a: float, pf: RBMFxSprites, opt: Dictionary = {}) -> void:
	var order: Array = []
	for i in range(sh.pieces.size()):
		order.append(i)
	order.sort_custom(func(x, y): return rest_point(sh, x, g, opt).y < rest_point(sh, y, g, opt).y)
	var lit: Color = opt.get("lit", Color.WHITE)
	for i in order:
		var pc: Dictionary = sh.pieces[i]
		var c: Vector2 = pc["c"]
		var b := a - float(opt.get("wait", 0.30)) * clampf((g.y - c.y) / 80.0, 0.0, 1.0) - float(opt.get("loose", 0.10)) * n1(i, 201)
		var rest := rest_point(sh, i, g, opt)
		if b <= 0.0:
			sh.add(i, c + Vector2(1.0 if a > 0.0 and int((a + i * 0.013) / 0.033) % 2 == 0 else 0.0, 0), 0.0, lit)
			continue
		var s: Array = f._fly(b, float(opt.get("up", 30.0)) * (1.0 + 2.0 * n1(i, 202)), float(opt.get("grav", 620.0)), maxf(rest.y - c.y, 1.0), float(opt.get("hop", 0.32)))
		var run := clampf(float(s[1]) / (float(s[3]) + 0.18), 0.0, 1.0)
		var x := lerpf(c.x, rest.x, run)
		sh.add(i, Vector2(x, rest.y - float(s[0])), (n1(i, 203) - 0.5) * float(opt.get("spin", 2.6)) * run, lit)
		var u := (b - float(s[3])) / 0.55
		if u > 0.0 and u < 1.0 and n1(i, 208) < float(opt.get("puff", 0.5)):
			f.book_puff(pf, Vector2(x, rest.y + 2.0 - 5.0 * u), float(pc["r"]) * (1.6 + 1.6 * sqrt(u)), 0.22 + 0.74 * u, i, 0.0, 0.95, 0.75)

func rest_point(sh: Node2D, i: int, g: Vector2, opt: Dictionary) -> Vector2:
	var pc: Dictionary = sh.pieces[i]
	var c: Vector2 = pc["c"]
	var wide := float(opt.get("wide", 1.0))
	var dx := (c.x - g.x) * (0.80 + 0.7 * n1(i, 204)) * wide + (n1(i, 205) - 0.5) * 20.0 * wide
	var mound := float(opt.get("mound", 30.0)) * maxf(0.0, 1.0 - pow(absf(dx) / float(opt.get("span", 50.0)), 1.6)) * pow(n1(i, 206), 0.8)
	return Vector2(g.x + dx, g.y + 5.0 - mound - float(pc["r"]) * 0.45 - 4.0 * n1(i, 207))

## 本体に走る光るひびの地図を作る（from: 走り始め（ステージ）、n: 太い枝の数、reach: 枝の長さ（ドット））。body に入れる。
## r=ひびの線（1=芯 0.4=縁）、g=まわりの明かり、b=現れる順
func make_cracks(pose: int, foot: Vector2, from: Vector2, n: int, reach: float, seed_: int, down: float = 0.0, thin: bool = false) -> void:
	var r := pose_area(pose, foot)
	var w := int(r.size.x * 0.5) + 2
	var h := int(r.size.y * 0.5) + 2
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(Color.BLACK)
	var start := ((from - r.position) * 0.5).floor()
	var heads: Array = []
	for i in range(n):
		var th := TAU * (float(i) + 0.7 * RBMHeroFx.r(i, seed_)) / n
		heads.append([start, th, reach * (0.6 + 0.6 * RBMHeroFx.r(i, seed_ + 1)), 0.0, true])
	var k := 0
	while not heads.is_empty() and k < 80:
		var hd: Array = heads.pop_front()
		k += 1
		var at: Vector2 = hd[0]
		var th: float = hd[1]
		var left: float = hd[2]
		var order: float = hd[3]
		var main: bool = hd[4]
		var turn := 0.0
		var s := 0
		while left > 0.0:
			if s % 5 == 0:
				turn = (RBMHeroFx.r(s + k * 31, seed_ + 5) - 0.5) * 1.5
				if main and s > 4 and RBMHeroFx.r(s + k * 17, seed_ + 6) < 0.55:
					heads.append([at, th + (0.9 if RBMHeroFx.r(s + k * 13, seed_ + 7) < 0.5 else -0.9), left * 0.55, order, false])
			at += Vector2.from_angle(th + turn) + Vector2(0, down)
			left -= 1.0
			s += 1
			order = minf(order + 1.0 / (reach * 1.2), 0.98)
			var x := int(at.x)
			var y := int(at.y)
			if x < 1 or y < 1 or x >= w - 1 or y >= h - 1:
				break
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var xx := x + dx
					var yy := y + dy
					if xx < 0 or yy < 0 or xx >= w or yy >= h:
						continue
					var d := absi(dx) + absi(dy)
					if d > 3:
						continue
					var c := img.get_pixel(xx, yy)
					var line := (1.0 if not main or s % 7 != 3 else 0.4) if d == 0 else (0.4 if main and not thin and d == 1 and left > reach * 0.30 else 0.0)
					var g := (0.45 if d <= 1 else 0.0) if thin else (0.75 if d <= 1 else (0.5 if d == 2 else 0.25))
					if line > c.r or g > c.g:
						img.set_pixel(xx, yy, Color(maxf(c.r, line), maxf(c.g, g), order if c.g <= 0.0 else minf(c.b, order)))
	body["crack_map"] = ImageTexture.create_from_image(img)
	_crack_rect = Rect2(r.position - foot, Vector2(w, h) * 2.0)

var _crack_rect := Rect2()
## ひびの地図を今の足元に合わせる（毎コマ）
func fit_cracks() -> void:
	var o := Vector2(bs.get("foot", home())) + Vector2(0, sink) + _crack_rect.position
	body["crack_rect"] = Vector4(o.x, o.y, _crack_rect.size.x, _crack_rect.size.y)

static func hexes(list: Array) -> PackedVector3Array:
	return RBMHeroFx.pal(list)

static func n1(i: int, k: int) -> float:
	return RBMHeroFx.r(i, k)

## 本体の絵が占める範囲（ステージ）
func pose_area(pose: int, foot: Vector2) -> Rect2:
	return Sprites.pose_rect(asset, pose, foot)
