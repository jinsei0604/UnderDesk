extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 金環の聖獣（覚醒後は日蝕の獅皇）の耐久勝利「金環に還る」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 静かに座る → 背の空に金環日食が昇る → 一声吠える（光冠が燃え上がる）→ 金環が降りてきて、広がりながら聖獣をすっぽり包む
## → 輪の中で聖獣が金の光に変わる → 輪が一点へ縮んで消える（丸い光）→ 金の光の粒が静かに降る。
## 2026-12-04 ユーザー「金環が出た後、その金環が聖獣を覆いつくして消えるように」。覚醒後は深紅の日食。
## 絵: キーポーズ（覚醒前 pre_all 2=座る・3=吠える。覚醒後 post_all 1・2）。

const SOUNDS := ["game:heal_hp", "enc:dragon_roar", "game:buff_atk", "enc:title_hit", "enc:sparkle", "game:wind_cast"]
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）。覚醒後の絵は覚醒後の退場を採用した時に足す
const VFX_PATHS := ["res://assets_bossmaker/battle/lion/motion/awaken/01.png", "res://assets_bossmaker/battle/lion/motion/pre_all/02.png", "res://assets_bossmaker/battle/lion/motion/pre_all/03.png", "res://src/bossmaker/visuals/lion/shaders/eclipse.gdshader"]
const SIT := 0.15
const RING := 0.5
const ROAR := 0.95
const DESCEND := 1.35
const COVER := 1.85
const SHRINK := 2.3
const GONE := 2.62

class LionFx extends RBMLionFxBase:
	var build_fn: Callable
	var step_fn: Callable
	var parts := {}
	func _build() -> void:
		build_fn.call(self)
	func _step(t: float) -> void:
		step_fn.call(self, t)

var _tex := {}
var _key := ""
var _glow := 0.0

func duration() -> float:
	return 3.3

func setup() -> void:
	super.setup()
	# 決着（耐久成功の行）から本体を始めるまでの間も描かれるので、最初のポーズ（advance(0) と同じ）を先に決めておく
	_key = "awaken/1" if not awake else "post_all/1"
	var f := LionFx.new()
	f.build_fn = _fx_build
	f.step_fn = _fx_step
	make_fx(f)
	keep_aura()

func _pose(seq: String, n: int) -> Texture2D:
	var k := "%s/%d" % [seq, n]
	if not _tex.has(k):
		_tex[k] = load(RBMLionMotion.pose_path(seq, n))
	return _tex[k]

func advance(t: float, _dt: float) -> void:
	age = t
	step_fx(t)
	bs.foot = home()
	if not awake:
		_key = "awaken/1" if t < SIT else ("pre_all/3" if t > ROAR and t < ROAR + 0.4 else "pre_all/2")
	else:
		_key = "post_all/2" if t > ROAR and t < ROAR + 0.4 else "post_all/1"
	p.at(RING, "ring", func(): p.sfx.play("game:heal_hp", -8.0, 0.0, -1.0, 0.8))
	p.at(ROAR, "roar", func():
		p.sfx.play("enc:dragon_roar", -7.0, 0.0, -1.0, 1.35)
		p.camera.shake(2, 0.35))
	p.at(DESCEND, "descend", func(): p.sfx.play("game:wind_cast", -10.0, 0.0, -1.0, 0.7))
	p.at(COVER, "cover", func(): p.sfx.play("game:buff_atk", -6.0, 0.0, -1.0, 0.75))
	p.at(SHRINK + 0.25, "vanish", func():
		p.sfx.play("enc:title_hit", -7.0)
		p.camera.shake(2, 0.25))
	p.at(GONE + 0.3, "chime", func(): p.sfx.play("enc:sparkle", -10.0, 0.0, -1.0, 0.9))
	if awake:
		fade_aura(1.0 - smoothstep(DESCEND, COVER, t))
	# 輪に包まれてから、聖獣が金の光に変わる（白い板の重ね → 粒でほどける）
	_glow = smoothstep(COVER - 0.1, SHRINK, t)
	white = _glow * 0.85
	if t > SHRINK:
		dissolve = smoothstep(SHRINK, GONE - 0.05, t)
		rise = 0.0
		block = 3.0
		edge = Color(Color("#ffd27a") if not awake else Color("#e0402a"), 0.95)
	if t >= GONE:
		gone = true

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	var parts := _key.split("/")
	draw_keypose(ci, _pose(parts[0], int(parts[1])), RBMLionMotion.ORIGIN, Vector2(bs.foot), mod)

func _draw_flat(ci: CanvasItem) -> void:
	if gone or bs.is_empty() or white <= 0.0 or dissolve > 0.0:
		return
	p.shader(p.boss_flat, "flat_color", Color(1.0, 0.88, 0.55) if not awake else Color(1.0, 0.45, 0.35))
	draw_sprite(ci, Color(1, 1, 1, white))

## 聖獣の体の中心（ステージの座標）
func _body_center() -> Vector2:
	return home() + Vector2(8, -76)

func _fx_build(fx) -> void:
	var pal: Array = ["#4a3412", "#7a5418", "#b07a20", "#e0a83a", "#ffd27a", "#fff1c8"] if not awake else RBMLionFxBase.ECLIPSE
	var q := ColorRect.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(RBMLionFxBase.SHADER_ROOT + "eclipse.gdshader")
	q.material = m
	q.visible = false
	fx.front.add_child(q)
	fx.sp(q, {"pal": RBMHeroFx.pal(pal), "seed": 3.1})
	fx.parts.eclipse = q
	fx.parts.b = fx.batch(fx.front)

func _fx_step(fx, t: float) -> void:
	var b: RBMHeroFxBatch = fx.parts.b
	b.reset()
	var hot := Color(1.0, 0.95, 0.75) if not awake else Color(1.0, 0.7, 0.6)
	var col := Color(1.0, 0.75, 0.3) if not awake else Color(0.95, 0.2, 0.2)
	var above := home() * 0.5 + Vector2(16, -140)
	var body := _body_center() * 0.5
	var appear := RBMHeroFx.ramp(t, RING, RING + 0.4)
	var flare := RBMHeroFx.env(t, ROAR, ROAR + 0.08, ROAR + 0.2, ROAR + 0.55)
	# 降りてきて広がる（空の上の小さな日食 → 聖獣を包む大きな輪）→ 一点へ縮む
	var d := RBMHeroFx.ramp(t, DESCEND, COVER)
	d = d * d * (3.0 - 2.0 * d)
	var s := RBMHeroFx.ramp(t, SHRINK, GONE)
	s = s * s
	var c := above.lerp(body, d)
	var r := lerpf(26.0, 58.0, d) * (1.0 - s) + 3.0 * flare
	var fade := appear * (1.0 - RBMHeroFx.ramp(t, GONE - 0.05, GONE + 0.1))
	if fade > 0.0 and r > 1.0:
		# 包む間は中の黒い月を消して、輪だけで聖獣を囲む
		fx.show_eclipse(fx.parts.eclipse, c, r, 10.0 + 8.0 * appear + 10.0 * flare + 8.0 * d,
			{"flow": t * 0.8, "power": 0.6 + 0.3 * appear + 0.3 * flare + 0.4 * d, "fade": fade, "sun_fill": 1.0,
			"moon_k": 0.84, "wane": 0.0, "disc_fade": 1.0 - d, "dread": 1.0 if awake else 0.0, "rim": 1.0,
			"sun_col": Vector3(1.0, 0.42, 0.26) if awake else Vector3(1.0, 0.86, 0.5)})
	else:
		fx.parts.eclipse.visible = false
	# 縮みきる瞬間の丸い光（尖った星にしない）
	var burst := RBMHeroFx.env(t, GONE - 0.1, GONE, GONE + 0.08, GONE + 0.5)
	if burst > 0.0:
		RBMHeroRooftop.glow(b, body, 10.0 + 30.0 * burst, Color(hot, 0.85 * burst))
		RBMHeroRooftop.glow(b, body, 40.0 + 50.0 * burst, Color(col, 0.3 * burst))
	# 降る金の光の粒
	if t > GONE - 0.1:
		fx.embers(b, Rect2(body.x - 90, body.y - 60, 180, 140), t, 30, 17, -14.0, Color(hot, 0.9), (1.0 - RBMHeroFx.ramp(t, GONE + 0.4, GONE + 1.0)), 1.6, 18.0)
	b.commit()
