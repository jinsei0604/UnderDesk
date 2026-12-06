class_name RBMBattleBackgroundAnim
extends Node2D
## 戦闘背景の小さな動き（2026-12-05 ユーザーが動画で採用。試作 prototypes/bg_anim_2026-12-05 の bg_anim_fx.gd を本番へ）。表示専用。
## 戦闘の状態・乱数・行動順・保存データには触れない（自分の乱数だけを使う）。
##
## 戦闘画面の背景（rbm_fullscreen_battle_ui.gd の FullScreenBattleBackground、TextureRect）の子に置く。
## - 背景の絵そのものは rbm_battle_background_anim.gdshader（印のある所の明るさ・雲の層・振り子をドット単位で変える）。
## - 絵の上に足す物（ほこり・雪・火の粉・光の筋・霧・煙・鳥など）はここで 1 ドット＝背景の 1 ドットの格子で描く。
## ボスの専用背景（backgrounds/<boss_id>/background.png）が使われている時だけ動かす（印はその絵に合わせて作ってある）。
## 上書きの背景・昼/夜の標準背景・台本の無いボスは、今までどおり止まった絵のまま。
## 時間は実時間（戦闘の2倍速 Engine.time_scale では速くしない）。画面に出ていない間は進めない。

const Specs := preload("res://src/bossmaker/visuals/battle_background/rbm_battle_background_anim_specs.gd")
const SHADER := preload("res://src/bossmaker/visuals/battle_background/rbm_battle_background_anim.gdshader")
## 印と前もって作った絵の置き場所（%s に boss_id）。
const ASSET_DIR := "res://assets_bossmaker/battle/backgrounds/%s/anim/"
const NODE_NAME := "BattleBackgroundAnim"
## 1コマで進める時間の上限（止まった後に粒が飛ばないように）。
const MAX_STEP := 0.1
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

var boss := ""
var spec: Dictionary = {}
var bg: TextureRect
var t := 0.0
var rng := RandomNumberGenerator.new()
var add_layer: Node2D
var group_values := PackedFloat32Array()
var items: Array = []   # 動く物の状態（spec.fx と同じ順）
var _dots := Vector2(640, 360)
var _material: ShaderMaterial

## false にすると、次に背景を決めた時から動きを付けない（止まった絵）。動きを止める設定や、検証の比べ（動きなし／あり）の入口。
static var enabled := true

## 点描の光の輪（半径 → 絵）。どの戦闘でも同じ絵なので使い回す。
static var _glow_cache: Dictionary = {}

## boss_id から覚醒後の印を外した名前。
static func base_id(boss_id: String) -> String:
	return boss_id.trim_suffix(RBMVisualAssets.AWAKENED_SUFFIX)

## 印と前もって作った絵のフォルダ。
static func asset_dir(boss_id: String) -> String:
	return ASSET_DIR % base_id(boss_id)

## この背景（path）を動かせるか。そのボスの専用背景（命名規則のパス）で、台本と印が揃っている時だけ。
static func available(boss_id: String, path: String) -> bool:
	var base := base_id(boss_id)
	if base.is_empty() or path != RBMBattleBackgrounds.convention_path(base):
		return false
	var s := Specs.spec(base)
	if s.is_empty():
		return false
	for kind in required_assets(base):
		if not ResourceLoader.exists(asset_dir(base) + kind + ".png", "Texture2D"):
			return false
	return true

## そのボスの動きに要る絵の名前（拡張子なし）。
static func required_assets(boss_id: String) -> PackedStringArray:
	var s := Specs.spec(base_id(boss_id))
	var names := PackedStringArray(["light", "motion"])
	if s.is_empty():
		return names
	if s.has("clouds"):
		names.append_array(["sky", "cloud"])
	if s.has("rigid"):
		names.append_array(["rig", "rigbase"])
	var fx: Array = s.get("fx", [])
	for i in fx.size():
		match str(fx[i].type):
			"beam": names.append("beam_%d" % i)
			"fog": names.append("fog_%d" % i)
	return names

## 背景が変わった時に呼ぶ。前の動きを外し、動かせる背景なら新しく付ける。付けた物（無ければ null）を返す。
static func refresh(background: TextureRect, boss_id: String, path: String) -> RBMBattleBackgroundAnim:
	detach(background)
	if not enabled or not is_instance_valid(background) or not available(boss_id, path):
		return null
	var anim := RBMBattleBackgroundAnim.new()
	anim.setup(background, base_id(boss_id))
	return anim

## 背景から動きを外し、止まった絵へ戻す。
static func detach(background: TextureRect) -> void:
	if not is_instance_valid(background):
		return
	var old := background.get_node_or_null(NODE_NAME)
	if old != null:
		background.remove_child(old)
		old.queue_free()
	if background.material != null and background.material.has_meta("battle_background_anim"):
		background.material = null

## 今付いている動き（無ければ null）。
static func current(background: TextureRect) -> RBMBattleBackgroundAnim:
	if not is_instance_valid(background):
		return null
	return background.get_node_or_null(NODE_NAME) as RBMBattleBackgroundAnim

func setup(background: TextureRect, boss_id: String) -> void:
	bg = background
	boss = boss_id
	spec = Specs.spec(boss_id)
	name = NODE_NAME
	rng.seed = hash(boss_id)
	if bg.texture != null:
		_dots = bg.texture.get_size()
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_meta("battle_background_anim", true)
	_material.set_shader_parameter("light_mask", _asset("light"))
	_material.set_shader_parameter("motion_mask", _asset("motion"))
	_material.set_shader_parameter("dots", _dots)
	for k in spec.get("shader", {}).keys():
		_material.set_shader_parameter(k, spec.shader[k])
	var modes := PackedFloat32Array()
	var params: Array = []
	var params2: Array = []
	group_values.resize(16)
	modes.resize(16)
	for i in 16:
		params.append(Vector4.ZERO)
		params2.append(Vector4(1, 1, 0, 0))
	for gid in spec.get("groups", {}).keys():
		var g: Dictionary = spec.groups[gid]
		match str(g.mode):
			"twinkle":
				modes[gid] = 1.0
				params[gid] = Vector4(g.amp, g.speed, 0, 0)
			"sweep":
				modes[gid] = 2.0
				var d: Vector2 = g.get("dir", Vector2(1, 0))
				params[gid] = Vector4(g.amp, g.speed, d.x, d.y)
			"wave":
				# 風の帯（草原・竹）・しわの陰影（旗）: 向き dir に流れる明るさの波。bipolar なら明るい所と暗い所が交互
				modes[gid] = 3.0
				var d2: Vector2 = g.get("dir", Vector2(1, 0))
				params[gid] = Vector4(g.amp, g.speed, d2.x, d2.y)
				params2[gid] = Vector4(float(g.get("wavelength", 120.0)), float(g.get("sharp", 3.0)), float(g.get("noise", 0.3)), 1.0 if g.get("bipolar", false) else 0.0)
	_material.set_shader_parameter("group_mode", modes)
	_material.set_shader_parameter("group_param", params)
	_material.set_shader_parameter("group_param2", params2)
	# 雲の層・振り子（元の絵を揺らすのではなく、層に分けて動かす）
	if spec.has("clouds"):
		var ctex := _asset("cloud")
		_material.set_shader_parameter("cloud_on", 1.0)
		_material.set_shader_parameter("sky_tex", _asset("sky"))
		_material.set_shader_parameter("cloud_tex", ctex)
		_material.set_shader_parameter("cloud_period", float(ctex.get_width()) if ctex != null else _dots.x)
		_material.set_shader_parameter("cloud_speed", float(spec.clouds.get("speed", 0.8)))
	if spec.has("rigid"):
		var rg: Dictionary = spec.rigid
		var rr: Array = rg.rect
		_material.set_shader_parameter("rig_on", 1.0)
		_material.set_shader_parameter("rig_tex", _asset("rig"))
		_material.set_shader_parameter("rig_base", _asset("rigbase"))
		_material.set_shader_parameter("rig_rect", Vector4(rr[0], rr[1], rr[2], rr[3]))
		_material.set_shader_parameter("rig_pivot", Vector2(rg.pivot[0], rg.pivot[1]))
	bg.material = _material
	bg.add_child(self)
	add_layer = Node2D.new()
	add_layer.name = "Additive"
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_layer.material = add_mat
	add_child(add_layer)
	add_layer.draw.connect(_draw_additive)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fx: Array = spec.get("fx", [])
	for i in fx.size():
		items.append(_init_item(fx[i], i))
	bg.resized.connect(_fit)
	_fit()
	_update_groups()

func _asset(kind: String) -> Texture2D:
	var path := asset_dir(boss) + kind + ".png"
	if not ResourceLoader.exists(path, "Texture2D"):
		return null
	return load(path) as Texture2D

func _fit() -> void:
	var s := bg.size / _dots
	scale = Vector2(maxf(s.x, s.y), maxf(s.x, s.y))
	position = (bg.size - _dots * scale.x) * 0.5

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	# 実時間で進める（2倍速の間も背景はいつもの速さ）
	advance(minf(delta / maxf(Engine.time_scale, 0.001), MAX_STEP))

## 時間を dt 秒進める（テスト・録画からも呼べる）。
func advance(dt: float) -> void:
	t += dt
	_update_groups()
	for i in items.size():
		_step_item(items[i], dt)
	queue_redraw()
	add_layer.queue_redraw()

# --- 光の組 ---------------------------------------------------------------
func _update_groups() -> void:
	for gid in spec.get("groups", {}).keys():
		group_values[gid] = group_value(gid)
	_material.set_shader_parameter("group_value", group_values)
	_material.set_shader_parameter("t", t)
	if spec.has("rigid"):
		# 振り子: 周期 period 秒で ±degrees 度。両端でゆっくり、真ん中で速い（単振動）
		_material.set_shader_parameter("rig_angle", sin(t * TAU / float(spec.rigid.period)) * deg_to_rad(float(spec.rigid.degrees)))

func group_value(gid: int) -> float:
	var g: Dictionary = spec.groups.get(gid, {})
	if g.is_empty():
		return 0.0
	var amp := float(g.get("amp", 0.2))
	var sp := float(g.get("speed", 1.0))
	var ph := float(g.get("phase", 0.0))
	match str(g.mode):
		"flicker":
			return amp * ((_noise(t * sp + ph) - 0.5) * 1.4 + (_noise(t * sp * 2.7 + ph * 3.1 + 40.0) - 0.5) * 0.6)
		"breathe":
			# slow: もっと遅いうねりを重ねる（雲が月を横切るような不規則さ）
			var slow := float(g.get("slow", 0.0))
			var v := sin(t * sp + ph)
			if slow > 0.0:
				v = v * 0.6 + (_noise(t * slow + ph + 5.0) - 0.5) * 2.0 * 0.8
			return amp * clampf(v, -1.0, 1.0)
		"blink":
			var duty := float(g.get("duty", 0.5))
			return amp * (1.0 if fposmod(t * sp + ph, 1.0) < duty else -1.0)
	return 0.0

static func _hash1(x: float) -> float:
	return fposmod(sin(x * 127.1) * 43758.5453, 1.0)

static func _noise(x: float) -> float:
	var i := floorf(x)
	var f := x - i
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(_hash1(i), _hash1(i + 1.0), f)

# --- 足す物 ---------------------------------------------------------------
func _init_item(f: Dictionary, index: int) -> Dictionary:
	var it := {"spec": f, "parts": [], "timer": 0.0}
	match str(f.type):
		"particles":
			for i in int(f.count):
				var p := _new_particle(f, true)
				it.parts.append(p)
		"flyers":
			for i in int(f.count):
				it.parts.append(_new_flyer(f, i))
		"leaves":
			for i in int(f.count):
				var p2 := _new_leaf(f)
				p2.pos.y = rng.randf_range(-20.0, 300.0)
				p2.wait = rng.randf_range(0.0, 6.0)
				it.parts.append(p2)
		"pebbles", "shooting_star":
			it.timer = rng.randf_range(0.5, 2.5)
		"puffs":
			it.timer = rng.randf_range(0.0, 0.5)
			# 最初から少し立ちのぼっている
			for k in 3:
				var pf := _new_puff(f)
				pf.age = float(k) * float(f.life) / 3.0
				it.parts.append(pf)
		"fog":
			it["tex"] = _asset("fog_%d" % index)
		"beam":
			it["beam"] = beam_layout(f)
			it["beam"]["tex"] = _asset("beam_%d" % index)
	return it

func _rect(f: Dictionary) -> Rect2:
	var r: Array = f.rect
	return Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])

func _new_particle(f: Dictionary, anywhere: bool) -> Dictionary:
	var r := _rect(f)
	var pos := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
	if not anywhere:
		match str(f.get("respawn", "rect")):
			"top": pos.y = r.position.y + rng.randf_range(-4.0, 0.0)
	var v: Array = f.get("vel", [0, 0])
	var j: Array = f.get("jitter", [0, 0])
	var life: Array = f.get("life", [3, 6])
	var a: Array = f.get("alpha", [0.5, 1.0])
	var cols: Array = f.get("colors", [Color.WHITE])
	return {
		"pos": pos, "vel": Vector2(float(v[0]) + rng.randf_range(-float(j[0]), float(j[0])), float(v[1]) + rng.randf_range(-float(j[1]), float(j[1]))),
		"age": rng.randf_range(0.0, float(life[1])) if anywhere else 0.0, "life": rng.randf_range(float(life[0]), float(life[1])),
		"alpha": rng.randf_range(float(a[0]), float(a[1])), "color": cols[rng.randi() % cols.size()], "seed": rng.randf() * 100.0,
	}

func _new_flyer(f: Dictionary, i: int) -> Dictionary:
	var r := _rect(f) if f.has("rect") else Rect2()
	# 輪を描く鳥は、輪の上に等しい間をあけて置く
	var seed := float(i) * TAU / float(f.count) + rng.randf_range(-0.4, 0.4) if str(f.kind) == "circler" else rng.randf() * 100.0 + i * 13.0
	return {"pos": Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y)), "seed": seed,
		"dir": 1.0 if rng.randf() < 0.5 else -1.0, "color": (f.colors as Array)[i % (f.colors as Array).size()]}

func _new_leaf(f: Dictionary) -> Dictionary:
	var r := _rect(f)
	var fall: Array = f.fall
	var drift: Array = f.drift
	var cols: Array = f.colors
	return {"pos": Vector2(rng.randf_range(r.position.x, r.end.x), r.position.y), "vy": rng.randf_range(float(fall[0]), float(fall[1])), "vx": rng.randf_range(float(drift[0]), float(drift[1])),
		"seed": rng.randf() * 100.0, "color": cols[rng.randi() % cols.size()], "wait": rng.randf_range(1.0, 7.0)}

func _new_puff(_f: Dictionary) -> Dictionary:
	return {"age": 0.0, "seed": rng.randf() * 100.0, "dx": rng.randf_range(-2.0, 2.0)}

func _step_item(it: Dictionary, dt: float) -> void:
	var f: Dictionary = it.spec
	match str(f.type):
		"particles":
			for i in it.parts.size():
				var p: Dictionary = it.parts[i]
				p.age += dt
				var w: Array = f.get("wobble", [0, 1])
				p.pos += p.vel * dt + Vector2(cos(t * float(w[1]) + p.seed) * float(w[0]) * dt, sin(t * float(w[1]) * 0.7 + p.seed) * float(w[0]) * 0.5 * dt)
				var r := _rect(f)
				if p.age > p.life or not r.grow(6.0).has_point(p.pos):
					it.parts[i] = _new_particle(f, false)
		"leaves":
			for i in it.parts.size():
				var l: Dictionary = it.parts[i]
				if l.wait > 0.0:
					l.wait -= dt
					continue
				l.pos += Vector2(l.vx + sin(t * 1.7 + l.seed) * 10.0, l.vy) * dt
				if l.pos.y > float(f.floor):
					it.parts[i] = _new_leaf(f)
		"pebbles":
			it.timer -= dt
			if it.timer <= 0.0:
				var ev: Array = f.every
				it.timer = rng.randf_range(float(ev[0]), float(ev[1]))
				var sp: Array = (f.spawn as Array)[rng.randi() % (f.spawn as Array).size()]
				it.parts.append({"pos": Vector2(sp[0], sp[1]) + Vector2(rng.randf_range(-6, 6), 0), "vel": Vector2(rng.randf_range(-3, 3), 0), "age": 0.0, "dust": -1.0, "n": 1 + rng.randi() % 2})
			for p in it.parts:
				if p.dust < 0.0:
					p.vel.y += 120.0 * dt
					p.pos += p.vel * dt
					if p.pos.y >= float(f.floor):
						p.pos.y = float(f.floor)
						p.dust = 0.0
				else:
					p.dust += dt
			it.parts = it.parts.filter(func(p): return p.dust < 1.2)
		"shooting_star":
			it.timer -= dt
			if it.timer <= 0.0 and it.parts.is_empty():
				var ev2: Array = f.every
				it.timer = rng.randf_range(float(ev2[0]), float(ev2[1]))
				var r2 := _rect(f)
				it.parts.append({"pos": Vector2(rng.randf_range(r2.position.x, r2.end.x), rng.randf_range(r2.position.y, r2.end.y)), "age": 0.0})
			for p in it.parts:
				p.age += dt
			it.parts = it.parts.filter(func(p): return p.age < 0.7)
		"puffs":
			it.timer -= dt
			if it.timer <= 0.0:
				var ev3: Array = f.every
				it.timer = rng.randf_range(float(ev3[0]), float(ev3[1]))
				it.parts.append(_new_puff(f))
			for p in it.parts:
				p.age += dt
			it.parts = it.parts.filter(func(p): return p.age < float(f.life))

# 通常の重ね方で描く物（雪・ほこり・霧・煙・鳥・小石・葉）
func _draw() -> void:
	for it in items:
		var f: Dictionary = it.spec
		match str(f.type):
			"particles":
				if not bool(f.get("glow", false)):
					_draw_particles(self, it)
			"fog":
				_draw_fog(it)
			"puffs":
				_draw_puffs(it)
			"flyers":
				_draw_flyers(it)
			"leaves":
				_draw_leaves(it)
			"pebbles":
				_draw_pebbles(it)

# 加算で描く物（光の輪・光の筋・光る粒・流れ星・飛行機）
func _draw_additive() -> void:
	for it in items:
		var f: Dictionary = it.spec
		match str(f.type):
			"glow":
				var gv := group_values[int(f.get("group", 0))] if int(f.get("group", 0)) > 0 else 0.0
				var a := float(f.alpha) * (1.0 + gv * float(f.get("gain", 1.0)))
				var tex := glow_texture(int(f.radius))
				var p: Array = f.pos
				add_layer.draw_texture(tex, Vector2(float(p[0]), float(p[1])) - tex.get_size() * 0.5 + Vector2(0.5, 0.5), Color(f.color, clampf(a, 0.0, 1.0)))
			"beam":
				_draw_beam(it)
			"particles":
				if bool(f.get("glow", false)):
					_draw_particles(add_layer, it)
			"plane":
				_draw_plane(f)
			"shooting_star":
				for s in it.parts:
					var k: float = s.age / 0.7
					var head: Vector2 = s.pos + Vector2(-70.0, 28.0) * k
					for j in 14:
						var q: Vector2 = (head - Vector2(-70.0, 28.0).normalized() * float(j) * 1.4).floor()
						var fade: float = (1.0 - float(j) / 14.0) * sin(k * PI)
						add_layer.draw_rect(Rect2(q, Vector2.ONE), Color(0.8, 0.9, 1.0, 0.8 * fade))

## 空を横切る小さな灯り。blink > 0 なら、その秒ごとに一瞬だけ色の付いた灯りが点く（飛行機）
func _draw_plane(f: Dictionary) -> void:
	var r := _rect(f)
	var x: float = fposmod(float(f.start) - r.position.x + t * float(f.speed), r.size.x) + r.position.x
	var q := Vector2(x, float(f.y)).floor()
	var a := float(f.alpha)
	add_layer.draw_rect(Rect2(q, Vector2.ONE), Color(f.color, a))
	var blink := float(f.get("blink", 0.0))
	if blink > 0.0 and fposmod(t, blink) < 0.12:
		var bc: Color = f.get("blink_color", Color.RED)
		add_layer.draw_rect(Rect2(q + Vector2(1, 0), Vector2.ONE), Color(bc, 0.95))
		for o in [Vector2(0, 0), Vector2(2, 0), Vector2(1, -1), Vector2(1, 1)]:
			add_layer.draw_rect(Rect2(q + o, Vector2.ONE), Color(bc, 0.3))

func _beam_points(f: Dictionary) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var sw := float(f.get("sway", 0.0))
	var off := sin(t * 0.21 + float(f.get("group", 0))) * sw
	var i := 0
	for p in f.points:
		var v := Vector2(float(p[0]), float(p[1]))
		if i >= 2:
			v.x += off
		pts.append(v)
		i += 1
	return pts

## 光の筋の絵（anim/beam_<番号>.png）を置く位置と濃さ。絵の作り方は tools/make_battle_background_anim.gd の make_beam と同じ決まり。
static func beam_layout(f: Dictionary) -> Dictionary:
	var pts := PackedVector2Array()
	for p in f.points:
		pts.append(Vector2(float(p[0]), float(p[1])))
	var rect := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		rect = rect.expand(p)
	rect.position = rect.position.floor()
	rect.size = rect.size.ceil() + Vector2.ONE
	var top := (pts[0].y + pts[1].y) * 0.5
	var bottom := (pts[2].y + pts[3].y) * 0.5
	return {"origin": rect.position, "size": rect.size, "max_alpha": maxf(float(f.alphas[0]), float(f.alphas[2])), "top": top, "span": maxf(1.0, bottom - top)}

func _draw_beam(it: Dictionary) -> void:
	var f: Dictionary = it.spec
	var b: Dictionary = it.beam
	var tex: Texture2D = b.tex
	if tex == null:
		return
	var gv := group_values[int(f.get("group", 0))]
	var k := clampf(1.0 + gv * float(f.get("gain", 1.0)), 0.0, 3.0)
	var col := Color(f.color, float(b.max_alpha) * k)
	var origin: Vector2 = b.origin
	var sw := float(f.get("sway", 0.0))
	if sw == 0.0:
		add_layer.draw_texture(tex, origin, col)
		return
	# 揺れる光の筋: 上は止めたまま、下ほど横へずらす（1ドット単位で行ごとに）
	var off := sin(t * 0.21 + float(f.get("group", 0))) * sw
	var h := tex.get_height()
	var w := tex.get_width()
	var top: float = b.top
	var span: float = b.span
	for y in h:
		var u := clampf((origin.y + y - top) / span, 0.0, 1.0)
		add_layer.draw_texture_rect_region(tex, Rect2(origin + Vector2(roundf(off * u), y), Vector2(w, 1)), Rect2(0, y, w, 1), col)

func _draw_particles(ci: CanvasItem, it: Dictionary) -> void:
	var f: Dictionary = it.spec
	var size := float(f.get("size", 1))
	var fade := float(f.get("fade", 0.25))
	var tw := float(f.get("twinkle", 0.0))
	var clip: PackedVector2Array = _beam_points(_find_beam()) if str(f.get("clip", "")) == "beam" else PackedVector2Array()
	for p in it.parts:
		var life_k: float = clampf(p.age / maxf(0.01, fade * p.life), 0.0, 1.0) * clampf((p.life - p.age) / maxf(0.01, fade * p.life), 0.0, 1.0)
		var a: float = p.alpha * life_k
		if tw > 0.0:
			a *= 0.55 + 0.45 * sin(t * tw * 3.0 + p.seed)
		if not clip.is_empty():
			if not Geometry2D.is_point_in_polygon(p.pos, clip):
				continue
		var q: Vector2 = p.pos.floor()
		ci.draw_rect(Rect2(q, Vector2(size, size)), Color(p.color, clampf(a, 0.0, 1.0)))
		if bool(f.get("halo", false)):
			var ha := clampf(a * 0.35, 0.0, 1.0)
			for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				ci.draw_rect(Rect2(q + o, Vector2.ONE), Color(p.color, ha))

func _find_beam() -> Dictionary:
	for f in spec.get("fx", []):
		if str(f.type) == "beam":
			return f
	return {}

## 点描の光の輪（中心ほど濃い。4段階＋格子の点描）。小さいので、その場で作って使い回す。
static func glow_texture(r: int) -> Texture2D:
	if _glow_cache.has(r):
		return _glow_cache[r]
	var n := r * 2 + 1
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - r, y - r).length() / float(r)
			var v := clampf(1.0 - d, 0.0, 1.0)
			v = v * v
			var lv := v * 4.0
			var base := floorf(lv)
			var frac := lv - base
			if frac * 16.0 > float(BAYER[(y % 4) * 4 + (x % 4)]):
				base += 1.0
			img.set_pixel(x, y, Color(1, 1, 1, base / 4.0))
	var tex := ImageTexture.create_from_image(img)
	_glow_cache[r] = tex
	return tex

# 霧: 点描の帯（anim/fog_<番号>.png）を横に流す（2枚を並べて途切れさせない）
func _draw_fog(it: Dictionary) -> void:
	var f: Dictionary = it.spec
	var tex: Texture2D = it.tex
	if tex == null:
		return
	var r := _rect(f)
	var off := fposmod(floorf(t * float(f.speed)), r.size.x)
	var col := Color(f.color, float(f.alpha))
	draw_texture(tex, Vector2(r.position.x + off, r.position.y), col)
	draw_texture(tex, Vector2(r.position.x + off - r.size.x, r.position.y), col)

# 煙: 点描の丸が、立ちのぼりながら広がって薄くなる
func _draw_puffs(it: Dictionary) -> void:
	var f: Dictionary = it.spec
	var base: Array = f.pos
	var rr: Array = f.radius
	for p in it.parts:
		var k: float = p.age / float(f.life)
		var rad := int(lerpf(float(rr[0]), float(rr[1]), k))
		var pos: Vector2 = Vector2(base[0], base[1]) + Vector2(float(f.drift) * k * float(f.life) + p.dx + sin(p.age * 1.3 + p.seed) * 2.0, -float(f.rise) * p.age)
		var a: float = float(f.alpha) * clampf(k * 5.0, 0.0, 1.0) * (1.0 - k)
		var tex := glow_texture(rad)
		draw_texture(tex, pos.floor() - tex.get_size() * 0.5, Color(f.color, a * 1.6))

# 鳥（遠くを渡る・輪を描く）・ちょうちょ（花のまわりをひらひら）
func _draw_flyers(it: Dictionary) -> void:
	var f: Dictionary = it.spec
	for p in it.parts:
		var col: Color = p.color
		match str(f.kind):
			"bird":
				var r := _rect(f)
				var x: float = fposmod(p.pos.x - r.position.x + t * float(f.speed) * p.dir, r.size.x + 40.0) + r.position.x - 20.0
				var y: float = p.pos.y + sin(t * 0.4 + p.seed) * 3.0
				_draw_bird(Vector2(x, y).floor(), col, _wing(p.seed, 2.2, 0.0), false)
			"circler":
				# 輪を描いて飛ぶ（ほとんど滑空し、ときどき数回羽ばたく）
				var c: Array = f.center
				var ang: float = t * TAU / float(f.period) + p.seed
				var pos := Vector2(float(c[0]), float(c[1])) + Vector2(cos(ang) * float(f.radius), sin(ang) * float(f.radius) * float(f.ry))
				_draw_bird(pos.floor(), col, _wing(p.seed, 2.0, 0.65), bool(f.get("big", false)))
			_:
				var r2 := _rect(f)
				var c2: Vector2 = r2.get_center() + Vector2(sin(t * 0.37 + p.seed) * r2.size.x * 0.45, sin(t * 0.53 + p.seed * 1.7) * r2.size.y * 0.4)
				var q2 := c2.floor()
				var open: bool = fposmod(t * 6.0 + p.seed, 1.0) < 0.5
				if open:
					draw_rect(Rect2(q2 + Vector2(-1, 0), Vector2(1, 1)), col)
					draw_rect(Rect2(q2 + Vector2(1, 0), Vector2(1, 1)), col)
					draw_rect(Rect2(q2, Vector2(1, 1)), col.darkened(0.5))
				else:
					draw_rect(Rect2(q2 + Vector2(0, -1), Vector2(1, 2)), col)

## 羽の形: 1 = 上げ、0 = 水平（滑空）、-1 = 下げ。glide の割合だけ羽ばたかずに滑空する
func _wing(seed: float, rate: float, glide: float) -> int:
	if glide > 0.0 and fposmod(t * 0.25 + seed * 0.37, 1.0) < glide:
		return 0
	return 1 if fposmod(t * rate + seed, 1.0) < 0.5 else -1

func _draw_bird(q: Vector2, col: Color, wing: int, big: bool) -> void:
	draw_rect(Rect2(q, Vector2.ONE), col)
	var dy := -1.0 if wing > 0 else (1.0 if wing < 0 else 0.0)
	draw_rect(Rect2(q + Vector2(-1, minf(dy, 0.0)), Vector2.ONE), col)
	draw_rect(Rect2(q + Vector2(1, minf(dy, 0.0)), Vector2.ONE), col)
	if big:
		draw_rect(Rect2(q + Vector2(-2, dy), Vector2.ONE), col)
		draw_rect(Rect2(q + Vector2(2, dy), Vector2.ONE), col)
		draw_rect(Rect2(q + Vector2(0, 1), Vector2.ONE), col)
	elif wing < 0:
		draw_rect(Rect2(q + Vector2(-1, 1), Vector2.ONE), col)
		draw_rect(Rect2(q + Vector2(1, 1), Vector2.ONE), col)

func _draw_leaves(it: Dictionary) -> void:
	for l in it.parts:
		if l.wait > 0.0:
			continue
		var q: Vector2 = l.pos.floor()
		var flip: bool = sin(t * 3.0 + l.seed) > 0.0
		draw_rect(Rect2(q, Vector2(2, 1) if flip else Vector2(1, 2)), l.color)

func _draw_pebbles(it: Dictionary) -> void:
	var f: Dictionary = it.spec
	for p in it.parts:
		if p.dust < 0.0:
			draw_rect(Rect2(p.pos.floor(), Vector2(p.n, p.n)), f.color)
		else:
			var k: float = p.dust / 1.2
			var rad := int(2.0 + k * 5.0)
			var tex := glow_texture(rad)
			draw_texture(tex, (p.pos + Vector2(0, -rad * 0.5 - k * 3.0)).floor() - tex.get_size() * 0.5, Color(f.dust, 0.45 * (1.0 - k)))
