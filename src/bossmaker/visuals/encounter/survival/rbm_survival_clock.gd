extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 振り子の給仕長（覚醒後は終刻の給仕長）の耐久勝利「お時間でございます」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 背に大きな懐中時計の文字盤が浮かび、針が12時へ進む（カチ、カチ）→ 12時で鐘が三つ鳴る（鳴るたびに輪が広がる）
## → 給仕長は立ち姿のまま → 真鍮の蓋がぱたんと閉じて、文字盤ごと給仕長を隠す（カチリ）
## → 閉じた時計が光を一筋走らせて消え、刻む音が止む。撃破（針が止まり、ガラスが割れ、時計が残る）とは逆に、
## 時間どおりに一礼して下がる。覚醒後は青緑の光。
## 絵: キーポーズ（覚醒前 awaken 1=立つ・2=一礼。覚醒後 awaken 5・4）。

const SOUNDS := ["enc:watch_tick", "enc:gent_bell", "enc:gent_bow", "enc:sheathe", "enc:sparkle"]
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）。覚醒後の絵は覚醒後の退場を採用した時に足す
const VFX_PATHS := ["res://assets_bossmaker/battle/clock/motion/awaken/01.png", "res://src/bossmaker/visuals/clock/shaders/clockface.gdshader", "res://src/bossmaker/visuals/hero_boss/shaders/ring.gdshader"]
const DIAL := 0.12
const NOON := 0.8
const BOW := 1.25
const LID := 1.95
const SHUT := 2.2
const VANISH := 2.45

class ClockFx extends RBMClockFxBase:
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
	return 3.05

func setup() -> void:
	super.setup()
	# 決着（耐久成功の行）から本体を始めるまでの間も描かれるので、最初のポーズ（advance(0) と同じ）を先に決めておく
	_key = "awaken/1" if not awake else "awaken/5"
	var f := ClockFx.new()
	f.build_fn = _fx_build
	f.step_fn = _fx_step
	make_fx(f)
	keep_aura()

func _pose(seq: String, n: int) -> Texture2D:
	var k := "%s/%d" % [seq, n]
	if not _tex.has(k):
		_tex[k] = load(RBMClockMotion.pose_path(seq, n))
	return _tex[k]

func advance(t: float, _dt: float) -> void:
	age = t
	step_fx(t)
	bs.foot = home()
	# 頭を抱えるポーズ（awaken/2）は使わない（2026-12-04 ユーザー）。背筋を伸ばした立ち姿のまま
	if not awake:
		_key = "awaken/1"
	else:
		_key = "awaken/5" if t < BOW else "awaken/4"
	for k in range(6):
		p.at(DIAL + 0.11 * k, "tick%d" % k, func(): p.sfx.play("enc:watch_tick", -8.0, 0.0, -1.0, 1.0 + 0.04 * k))
	for k in range(3):
		p.at(NOON + 0.42 * k - 0.02, "bell%d" % k, func():
			p.sfx.play("enc:gent_bell", -6.0 - 2.0 * k, 0.0, 1.6, 1.0)
			p.camera.shake(1, 0.15))
	p.at(SHUT, "shut", func():
		p.sfx.play("enc:sheathe", -2.0, 0.0, -1.0, 0.8)
		p.sfx.play("enc:watch_tick", -2.0, 0.0, -1.0, 0.7)
		p.camera.shake(2, 0.18))
	p.at(VANISH, "vanish", func(): p.sfx.play("enc:sparkle", -10.0, 0.0, -1.0, 1.1))
	if awake:
		fade_aura(1.0 - smoothstep(LID, SHUT, t))
	if t >= SHUT:
		gone = true

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	var parts := _key.split("/")
	draw_keypose(ci, _pose(parts[0], int(parts[1])), RBMClockMotion.ORIGIN, Vector2(bs.foot), mod)

func _fx_build(fx) -> void:
	fx.parts.dial = fx.dial_quad(fx.back, {"seed": 1.3})
	fx.parts.lid = fx.dial_quad(fx.front, {"seed": 2.1, "plain": 1.0})
	fx.parts.rings = []
	for i in range(3):
		fx.parts.rings.append(fx.ring_quad(fx.back, RBMHeroFx.A4_AMBER if not awake else ["#0e3a3a", "#2a9a9a", "#a0f0f0", "#ffffff"], {"squash": 1.0, "breakup": .25, "seed": 1.0 + i, "glow": .4, "glow_col": Vector3(1., .85, .5) if not awake else Vector3(.5, 1., .95)}))
	fx.parts.crown = fx.batch(fx.back, false)
	fx.parts.b = fx.batch(fx.front)

func _fx_step(fx, t: float) -> void:
	var b: RBMHeroFxBatch = fx.parts.b
	var cr: RBMHeroFxBatch = fx.parts.crown
	b.reset()
	cr.reset()
	var f: Vector2 = fx.foot
	var c := f + Vector2(4, -62)
	var r := 62.0
	var glow_col := Vector3(1.0, 0.85, 0.5) if not awake else Vector3(0.5, 1.0, 0.95)
	var appear := RBMHeroFx.ramp(t, DIAL, DIAL + 0.3)
	var vanish := RBMHeroFx.ramp(t, VANISH, VANISH + 0.35)
	# 針が12時へ（分針は少し手前から刻んで進む）
	var q := RBMHeroFx.ramp(t, DIAL, NOON)
	var ticks := floorf(q * 6.0) / 6.0
	var minute := lerpf(-0.9, 0.0, ticks)
	var hour := lerpf(-0.12, 0.0, ticks)
	var bell := 0.0
	for k in range(3):
		bell = maxf(bell, RBMHeroFx.env(t, NOON + 0.42 * k, NOON + 0.42 * k + 0.04, NOON + 0.42 * k + 0.1, NOON + 0.42 * k + 0.35))
	if appear > 0.0 and t < SHUT + 0.02:
		fx.show_dial(fx.parts.dial, c, r, {"squash": 0.98, "hour": hour, "minute": minute, "second": minute * 12.0, "fade": appear * 0.92,
			"glow": 0.15 + 0.5 * bell, "glow_col": glow_col, "dark": 0.25 if awake else 0.0, "hot_mark": 0.0, "hot_col": glow_col, "hot": 0.4 + 0.6 * bell})
	else:
		fx.parts.dial.visible = false
	for k in range(3):
		fx.show_ring(fx.parts.rings[k], c, t - (NOON + 0.42 * k), 0.7, 120.0, 3.0, 5.0, 0.0)
	# 懐中時計の竜頭と吊り輪（文字盤の上。懐中時計だと分かるように）
	var ca := appear * (1.0 - vanish)
	if ca > 0.0:
		var brass := Color(0.86, 0.68, 0.34, ca)
		var dark := Color(0.32, 0.22, 0.1, ca)
		var top := c + Vector2(0, -r * 1.06)
		cr.quad(top + Vector2(-5, 0), top + Vector2(5, 0), top + Vector2(5, -8), top + Vector2(-5, -8), dark, dark, dark, dark)
		cr.quad(top + Vector2(-4, -1), top + Vector2(4, -1), top + Vector2(4, -7), top + Vector2(-4, -7), brass, brass, brass, brass)
		fx.ring_line(cr, top + Vector2(0, -15), 7.0, 3.0, dark)
		fx.ring_line(cr, top + Vector2(0, -15), 7.0, 1.6, brass)
	# 真鍮の蓋が左の蝶番から閉じる（横に縮めた円盤が広がって文字盤と体を覆う）
	var lid := RBMHeroFx.ramp(t, LID, SHUT)
	lid = lid * lid
	if lid > 0.0 and vanish < 1.0:
		var hinge := c + Vector2(-r * 1.05, 0)
		var lc := hinge.lerp(c, lid)
		fx.show_dial(fx.parts.lid, lc, r * 1.04, {"squash": maxf(0.04, lid), "rot": PI * 0.5, "plain": 1.0, "fade": 1.0 - vanish,
			"glow": 0.2 + 0.6 * RBMHeroFx.env(t, SHUT, SHUT + 0.03, SHUT + 0.1, SHUT + 0.4), "glow_col": glow_col})
	else:
		fx.parts.lid.visible = false
	# 閉じた時計に光が一筋走る
	if t > SHUT + 0.05 and t < VANISH + 0.3:
		var g := RBMHeroFx.ramp(t, SHUT + 0.05, VANISH + 0.2)
		var x := lerpf(c.x - r, c.x + r, g)
		var a := sin(g * PI)
		b.line(Vector2(x - 10, c.y + r * 0.9), Vector2(x + 14, c.y - r * 0.9), 5.0, Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.55 * a))
	if vanish > 0.0 and vanish < 1.0:
		fx.embers(b, Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), t, 20, 5, 20.0, Color(Color(glow_col.x, glow_col.y, glow_col.z), 0.9), 1.0 - vanish, 1.4, 8.0)
	b.commit()
	cr.commit()
