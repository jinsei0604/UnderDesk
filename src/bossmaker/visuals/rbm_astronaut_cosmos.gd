extends RefCounted
## 覚醒後の宇宙飛行士が全身にまとう宇宙（覚醒の途中と、覚醒した後ずっと）。表示専用。座標は 640×360 のドット。
## 1. 足元の床に映る銀河の光 2. 体の輪郭から頭の上まで立ち上る宇宙のガス 3. 腰のまわりを回る銀河（奥の半分は体の後ろ、手前の半分は体の前）
## 4. 足元から頭の上まで、体のまわりを回りながら昇る星。
const Galaxy := preload("res://src/bossmaker/visuals/rbm_astronaut_galaxy.gd")
const Batch := preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_fx_batch.gd")
const FIELDS := "res://assets_bossmaker/battle/astronaut_awakened/aura_fields/"
## 焼いた輪郭の枠（ドット）と、その中の足元の位置
const CELLS := Vector2i(72, 62)
const FOOT := Vector2i(36, 60)
const BODY := 58.0
const CELS := ["pre_02", "00", "01", "02", "03", "04", "05", "06", "07", "08", "09", "10", "11"]
static var _fields := {}

## 体の形の絵の場所（事前読み込み用）
static func field_paths() -> Array[String]:
	var out: Array[String] = []
	for cel in CELS:
		out.append(FIELDS + cel + ".res")
	return out
var gas: Sprite2D
var disc: RefCounted
var ground: RefCounted
var far_stars: Node2D
var near_stars: Node2D

static func field(cel: String) -> Texture2D:
	if not _fields.has(cel):
		var path := FIELDS + cel + ".res"
		_fields[cel] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _fields[cel]

func _batch(parent: Node) -> Node2D:
	var b := Batch.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	b.material = m
	parent.add_child(b)
	return b

func setup(far_parent: Node, near_parent: Node) -> void:
	# 体の形は小さい絵なので、使う前に全部読んでおく（技の途中で読み込みを待たない）
	for cel in CELS:
		field(cel)
	ground = Galaxy.new()
	ground.setup(far_parent, null, 7.0)
	gas = Sprite2D.new()
	gas.centered = false
	gas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = RBMFxBook.shader("cosmic_aura")
	m.set_shader_parameter("pal", RBMHeroFx.pal(RBMFxBook.GALAXY))
	m.set_shader_parameter("gas", RBMHeroFx.pal(RBMFxBook.GALAXYGAS))
	m.set_shader_parameter("foot", Vector2(FOOT) + Vector2(RBMHeroDarkAura.M_SIDE, RBMHeroDarkAura.M_TOP))
	m.set_shader_parameter("body_h", BODY)
	m.set_shader_parameter("seed", 4.1)
	gas.material = m
	far_parent.add_child(gas)
	disc = Galaxy.new()
	disc.setup(far_parent, near_parent, 2.0)
	far_stars = _batch(far_parent)
	near_stars = _batch(near_parent)

func hide() -> void:
	gas.visible = false
	disc.hide()
	ground.hide()
	far_stars.visible = false
	near_stars.visible = false

## foot: 足元 / cel: 体の形（焼いた名前） / t: 経過秒 / phase: 銀河の回った角度
## o: gas=ガスの強さ、rise=体のどの高さまで届いたか、disc=銀河の明るさ、radius=銀河の半径、core=芯の明るさ、stars=銀河の星の数、climb=昇る星の強さ、ground=床の光
func show(foot: Vector2, cel: String, t: float, phase: float, o: Dictionary = {}) -> void:
	var tex := field(cel)
	var power: float = o.get("gas", 1.0)
	gas.visible = tex != null and power > 0.01
	if gas.visible:
		gas.texture = tex
		gas.position = (foot - Vector2(FOOT) - Vector2(RBMHeroDarkAura.M_SIDE, RBMHeroDarkAura.M_TOP)).round()
		var m: ShaderMaterial = gas.material
		m.set_shader_parameter("flow", t)
		m.set_shader_parameter("power", power)
		m.set_shader_parameter("rise", o.get("rise", 1.0))
	disc.show(foot + Vector2(0, o.get("disc_y", -30.0)), o.get("radius", 62.0), 0.32, -0.13, phase, o.get("disc", 0.9), o.get("stars", 60), 9.0, o.get("core", 0.0))
	ground.show(foot + Vector2(0, 1), 50.0, 0.27, 0.0, phase * 0.8 + 1.0, o.get("ground", 0.42), 0)
	_climb(foot, t, o.get("climb", 1.0))

## 足元から頭の上まで、体のまわりを回りながら昇る星。奥にいる間は体の後ろ、手前にいる間は体の前。
func _climb(foot: Vector2, t: float, amount: float) -> void:
	for b in [far_stars, near_stars]:
		b.visible = amount > 0.01
		b.reset()
	if amount <= 0.01:
		return
	for i in range(40):
		var u := fposmod(RBMHeroFx.r(i, 82) + t * (0.20 + 0.18 * RBMHeroFx.r(i, 81)), 1.0)
		var wide := 0.80 + 0.50 * RBMHeroFx.r(i, 84)
		var pts: Array[Vector2] = []
		var depth := 0.0
		for j in range(3):
			var v := maxf(0.0, u - j * 0.012)
			var an := RBMHeroFx.r(i, 83) * TAU - v * 8.0 - t * 0.5
			var rr := lerpf(30.0, 12.0, pow(v, 0.9)) * wide
			pts.append(foot + Vector2(cos(an) * rr, sin(an) * rr * 0.30 - v * 88.0 + 3.0))
			if j == 0: depth = sin(an)
		var al := pow(sin(u * PI), 0.6) * amount
		# 手前を通る星は、胸と顔の前では見えなくする（ひっかき傷に見えないように）
		if depth > 0.0: al *= 1.0 - (1.0 - smoothstep(8.0, 14.0, absf(pts[0].x - foot.x))) * smoothstep(16.0, 24.0, foot.y - pts[0].y)
		if al <= 0.03: continue
		var col := Color("#cfd8ff").lerp(Color("#ffb8ec"), RBMHeroFx.r(i, 85) * 0.9)
		var b: Node2D = near_stars if depth > 0.0 else far_stars
		b.dot_px(pts[2], 1.0, Color(col, al * 0.30))
		b.dot_px(pts[1], 1.0, Color(col, al * 0.55))
		b.dot_px(pts[0], 2.0 if i % 4 == 0 else 1.0, Color(col.lerp(Color.WHITE, 0.5), al))
	far_stars.commit()
	near_stars.commit()
