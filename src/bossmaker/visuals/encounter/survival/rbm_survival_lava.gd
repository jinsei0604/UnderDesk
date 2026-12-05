extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 熔鉱炉の番人（覚醒後は噴界炉の巨神）の耐久勝利「炉の底へ還る」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 炉の火を落とすようにうずくまる → 足元の地面が赤く溶けて溶岩の溜まりになる（湯気・熱気）
## → 溜まりの中へゆっくり沈んでいく（ぶくぶくと泡・しぶき・火の粉）→ 最後に大きな泡が一つはじける
## → 溜まりの表面が冷えて黒い殻になり、ひびの赤い光がゆっくり消える。撃破（冷えて崩れ、岩の山が残る）とは逆に、
## 形のまま溶岩の底へ帰る。覚醒後は溜まりが大きく、しぶきが多い。
## 絵: キーポーズ（覚醒前 awaken 1=立つ・2=うずくまる。覚醒後 awaken 5・post_single 2）。

const SOUNDS := ["game:fire_cast", "game:fire_move", "game:hammer_impact", "game:fire_burst", "game:fire_end", "enc:slime_bubble", "enc:golem_rumble"]
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）。覚醒後の絵は覚醒後の退場を採用した時に足す
const VFX_PATHS := ["res://assets_bossmaker/battle/lava/motion/awaken/01.png", "res://assets_bossmaker/battle/lava/motion/awaken/02.png", "res://src/bossmaker/visuals/lava/shaders/magma.gdshader"]
const CROUCH := 0.2
const POOL := 0.5
const SINK := 0.9
const UNDER := 1.9
const POP := 2.05
const COOL := 2.2

class LavaFx extends RBMLavaFxBase:
	var build_fn: Callable
	var step_fn: Callable
	var parts := {}
	func _build() -> void:
		build_fn.call(self)
	func _step(t: float) -> void:
		step_fn.call(self, t)

var _tex := {}
var _key := ""

func duration() -> float:
	return 3.1

func setup() -> void:
	super.setup()
	# 決着（耐久成功の行）から本体を始めるまでの間も描かれるので、最初のポーズ（advance(0) と同じ）を先に決めておく
	_key = "awaken/1" if not awake else "awaken/5"
	var f := LavaFx.new()
	f.build_fn = _fx_build
	f.step_fn = _fx_step
	make_fx(f)
	keep_aura()

func _pose(seq: String, n: int) -> Texture2D:
	var k := "%s/%d" % [seq, n]
	if not _tex.has(k):
		_tex[k] = load(RBMLavaMotion.pose_path(seq, n))
	return _tex[k]

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	step_fx(t)
	if not awake:
		_key = "awaken/1" if t < CROUCH else "awaken/2"
	else:
		_key = "awaken/5" if t < CROUCH else "post_single/2"
	bs.foot = h
	if t >= SINK:
		bs.ground = h.y + 2.0
		var q := clampf((t - SINK) / (UNDER - SINK), 0.0, 1.0)
		var wob := 2.0 if int(t * 12.0) % 2 == 0 else 0.0
		sink = roundf((260.0 * (q * q * (3.0 - 2.0 * q)) + wob) / 2.0) * 2.0
	p.at(CROUCH, "crouch", func():
		p.sfx.play("game:hammer_impact", -10.0, 0.0, -1.0, 0.7)
		p.camera.shake(2, 0.2))
	p.at(POOL, "pool", func():
		p.sfx.play("game:fire_cast", -6.0, 0.0, -1.0, 0.7)
		p.sfx.play("enc:golem_rumble", -12.0, 0.0, 1.4))
	p.at(SINK, "sink", func(): p.sfx.play("game:fire_move", -6.0, 0.0, -1.0, 0.6))
	for k in range(5):
		p.at(SINK + 0.15 + 0.2 * k, "bub%d" % k, func(): p.sfx.play("enc:slime_bubble", -14.0, 0.0, 0.3, 0.6 + 0.05 * k))
	p.at(POP, "pop", func():
		p.sfx.play("game:fire_burst", -6.0, 0.0, -1.0, 0.8)
		p.camera.shake(2, 0.25))
	p.at(COOL, "cool", func(): p.sfx.play("game:fire_end", -8.0, 0.0, -1.0, 0.8))
	if awake:
		fade_aura(1.0 - smoothstep(SINK, SINK + 0.6, t))
	if t >= UNDER:
		gone = true

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	var parts := _key.split("/")
	draw_keypose(ci, _pose(parts[0], int(parts[1])), RBMLavaMotion.ORIGIN, Vector2(bs.foot) + Vector2(0, sink), mod, float(bs.get("ground", INF)))

func _fx_build(fx) -> void:
	fx.parts.pool = fx.magma_quad(fx.back, {"seed": 2.7})
	fx.parts.front_pool = fx.magma_quad(fx.front, {"seed": 2.7})
	fx.parts.b = fx.batch(fx.front)
	fx.parts.bn = fx.batch(fx.front, false)
	fx.parts.smoke = fx.batch(fx.back, false)

func _fx_step(fx, t: float) -> void:
	var b: RBMHeroFxBatch = fx.parts.b
	var bn: RBMHeroFxBatch = fx.parts.bn
	var sm: RBMHeroFxBatch = fx.parts.smoke
	b.reset(); bn.reset(); sm.reset()
	var f: Vector2 = fx.foot
	var size := 1.35 if awake else 1.0
	var open := RBMHeroFx.ramp(t, POOL, SINK + 0.1)
	var shrink := RBMHeroFx.ramp(t, COOL, COOL + 0.8)
	var r := 58.0 * size * (0.2 + 0.8 * open) * (1.0 - 0.35 * shrink)
	var crust := 0.15 + 0.85 * RBMHeroFx.ramp(t, COOL, COOL + 0.7)
	var heat := 1.0 + 0.4 * RBMHeroFx.env(t, POP, POP + 0.05, POP + 0.2, POP + 0.6)
	var fade := open * (1.0 - RBMHeroFx.ramp(t, COOL + 0.5, COOL + 1.0))
	if fade > 0.0:
		fx.show_pool(fx.parts.pool, f + Vector2(0, 1), r, {"crust": crust, "heat": heat, "flow": t * 0.6, "fade": fade, "squash": 0.3})
	else:
		fx.parts.pool.visible = false
	# 体の前の縁（沈む体の下の端を隠す、溜まりの手前半分）
	if fade > 0.0 and t > SINK - 0.05 and t < UNDER + 0.3:
		fx.show_pool(fx.parts.front_pool, f + Vector2(0, 4), r * 0.92, {"crust": crust, "heat": heat, "flow": t * 0.6, "fade": fade * 0.9, "squash": 0.16})
	else:
		fx.parts.front_pool.visible = false
	var hot := Color("#ffe08a")
	var col := Color("#f07a20")
	# 熱気の湯気（溜まりから立ちのぼる）
	if open > 0.0:
		for i in range(8):
			var la := fmod(t * 0.7 + RBMHeroFx.r(i, 4), 1.0)
			var x := f.x + (RBMHeroFx.r(i, 5) - 0.5) * r * 1.6
			RBMHeroRooftop.glow(sm, Vector2(x, f.y - 6.0 - 70.0 * la), 6.0 + 10.0 * la, Color(0.35, 0.3, 0.3, 0.22 * sin(la * PI) * fade))
	# 沈む間の泡としぶき・火の粉
	if t > SINK and t < POP + 0.4:
		for k in range(6):
			var bt := SINK + 0.18 * k
			var a := t - bt
			if a < 0.0 or a > 0.5:
				continue
			var o := f + Vector2((RBMHeroFx.r(k, 8) - 0.5) * r * 1.4, 0)
			fx.sparks(b, o, a, 0.5, 6, 40 + k, 90.0, hot, col, -PI * 0.5, PI * 0.6, 260.0, 1.6)
		fx.embers(b, Rect2(f.x - r, f.y - 60, r * 2.0, 60), t, 14, 9, 30.0, Color(hot, 0.9), RBMHeroFx.ramp(t, SINK, SINK + 0.3), 1.4, 10.0)
	# 最後の大きな泡がはじける
	var pa := t - POP
	if pa > -0.25 and pa < 0.6:
		var c := f + Vector2(6, -2)
		if pa < 0.0:
			var g := RBMHeroFx.ramp(pa, -0.25, 0.0)
			RBMHeroRooftop.glow(b, c + Vector2(0, -6.0 * g), 4.0 + 10.0 * g, Color(hot, 0.7))
			RBMHeroRooftop.glow(b, c + Vector2(0, -6.0 * g), 8.0 + 14.0 * g, Color(col, 0.4))
		else:
			fx.sparks(b, c, pa, 0.6, 18 if not awake else 28, 77, 170.0, hot, col, -PI * 0.5, PI * 0.8, 320.0, 2.0)
	b.commit(); bn.commit(); sm.commit()
