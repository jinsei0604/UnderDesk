extends "res://src/bossmaker/visuals/encounter/rbm_defeat_plush_body.gd"
## 忘れ去られたぬいぐるみの撃破（覚醒前。2026-12-27 採用。体のコマ絵と時刻はそれまでの撃破と同じで、エフェクトを作り直した）:
## 腹の縫い目がほつれて綿と布きれがはじけ出る → へたりこんでほこりが舞う → 月明かりの中を綿がゆっくり降り、最後のひとつが頭にのる。
## 覚醒後は rbm_defeat_plush_awakened.gd。

const VFX_PATHS := [POSES]
const SOUNDS := ["enc:slime_stretch", "game:neutral_impact_light", "enc:sparkle"]
const MOON := Color(0.66, 0.78, 1.0)
const WHITE := Color("#f6f8ff")
## ほつれる・座る・綿が頭にのる
const RIP := 0.18
const SIT := 0.96
const CROWN := 2.75

func duration() -> float:
	return 3.6

func build(f: RBMHeroFxBase) -> void:
	f.parts["patch"] = f.live(f.pixel_batch(f.back, false))
	f.parts["beam"] = f.live(f.pixel_batch(f.back))
	f.parts["dust_b"] = f.book_quad(f.back, "dust_back", RBMFxBook.COTTONLIT, RBMFxBook.ATTICDUST, {"seed": 2.0, "halo": 0.0})
	f.parts["cotton_b"] = f.live(f.puff_layer(f.back, RBMFxBook.COTTONLIT, RBMFxBook.COTTON))
	f.parts["cotton"] = f.live(f.puff_layer(f.front, RBMFxBook.COTTONLIT, RBMFxBook.COTTON))
	f.parts["cloth"] = f.live(f.pixel_batch(f.front, false))
	f.parts["dust_f"] = f.book_quad(f.front, "dust_front", RBMFxBook.COTTONLIT, RBMFxBook.ATTICDUST, {"seed": 2.0, "halo": 0.0})
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, dt: float) -> void:
	_t = t
	bs.foot = home() + Vector2(18.0 - 10.0 * smoothstep(0.0, 0.5, t), 0).snapped(Vector2(2, 2))
	p.at(RIP, "rip", func(): p.sfx.play("enc:slime_stretch", -3.0, 0.0, -1.0, 1.35))
	p.at(SIT, "sit", func(): p.sfx.play("game:neutral_impact_light", -5.0, 0.0, -1.0, 0.75))
	p.at(CROWN, "crown", func(): p.sfx.play("enc:sparkle", -9.0, 0.0, -1.0, 1.2))

## 光の筋の横の濃さ。両端はなめらかに消え、窓の桟の影が2本、ゆっくり揺らぐ
static func _beam(u: float, t: float) -> float:
	var soft := smoothstep(0.0, 0.26, u) * smoothstep(1.0, 0.74, u)
	var bars := 1.0 - 0.45 * exp(-pow((u - 0.36) / 0.045, 2.0)) - 0.45 * exp(-pow((u - 0.64) / 0.045, 2.0))
	return soft * bars * (0.88 + 0.12 * sin(t * 1.3 + u * 9.0))

## 床に落ちた窓の形の月明かり（背景の絵の床の明かりと同じ形。床の板が青白く見える）
func _window_light(f: RBMHeroFxBase, c: Vector2, power: float) -> void:
	var b: RBMHeroFxBatch = f.parts["patch"]
	for r in range(2):
		for i in range(4):
			var u0 := -44.0 + 23.0 * i
			var y0 := -11.0 + 13.0 * r
			var col := Color(0.66, 0.72, 0.98, (0.46 if i == 1 or i == 2 else 0.30) * minf(power, 1.0))
			var a := c + Vector2(u0 - y0 * 0.9, y0)
			var d := c + Vector2(u0 - (y0 + 11.0) * 0.9, y0 + 11.0)
			b.quad(a, a + Vector2(20, 0), d + Vector2(20, 0), d, col, col, col, col)

func _moonbeam(f: RBMHeroFxBase, t: float, power: float) -> void:
	if power <= 0.01:
		return
	var b: RBMHeroFxBatch = f.parts["beam"]
	var g := dot(Vector2(bs.foot))
	var src := Vector2(424, -6)
	# 窓から体へ射す光。縁へいくほど薄い帯を重ね、格子の影を2本残す
	for i in range(28):
		var u0 := float(i) / 28.0
		var u1 := float(i + 1) / 28.0
		var k0 := power * _beam(u0, t)
		var k1 := power * _beam(u1, t)
		var a0 := src + Vector2(lerpf(-34, 34, u0), 0)
		var a1 := src + Vector2(lerpf(-34, 34, u1), 0)
		var c0 := g + Vector2(lerpf(-52, 46, u0), 5.0 - 9.0 * absf(u0 - 0.5))
		var c1 := g + Vector2(lerpf(-52, 46, u1), 5.0 - 9.0 * absf(u1 - 0.5))
		b.quad(a0, a1, c1, c0, Color(MOON, 0.09 * k0), Color(MOON, 0.09 * k1), Color(MOON, 0.27 * k1), Color(MOON, 0.27 * k0))
	_window_light(f, g + Vector2(-4, 3), power)
	f.lamp(g, 30.0, 90.0, MOON, 0.16 * power)
	for i in range(26):
		var s := fmod(t * (0.05 + 0.05 * n1(i, 601)) + n1(i, 602), 1.0)
		var u := n1(i, 603)
		var q := src.lerp(g, s) + Vector2(lerpf(-34, 34, u) + (u - 0.5) * 40.0 * s + 5.0 * sin(t * 0.8 + i), 0)
		(f.parts["add"] as RBMHeroFxBatch).dot_px(q, 1.0 if i % 3 != 0 else 1.6, Color(WHITE, power * 0.75 * sin(PI * s) * (0.6 + 0.4 * sin(t * 2.2 + i * 2.0))))

func _sit_dust(f: RBMHeroFxBase, a: float, k: float) -> void:
	var g := dot(Vector2(bs.foot))
	var o := {"speed": 1.15, "start": 0.04, "kick": 0.10, "light": 1.0, "fade": 0.42, "erode": RBMHeroFx.ramp(a, 0.20, 0.80)}
	f.show_book(f.parts["dust_b"], g + Vector2(2, 4), k, a, o)
	f.show_book(f.parts["dust_f"], g + Vector2(2, 6), k, a, o)
	if a >= 0.0:
		f.view["shake"] += f.hit_shake(a, 3.0, 70.0, 0.20)

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(Vector2(bs.foot))
	var o := g + Vector2(-2, -34)
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [0.7, 0.24], [2.6, 0.30], [3.6, 0.10]])
	f.view["dim_col"] = Color(0.04, 0.02, 0.09)
	var a := t - RIP
	_cotton(f, o, a, 24, 701, 1.05, 9.0)
	_scraps(f, o, a, 15, 731, 1.0, 1.0)
	if a >= 0.0:
		f.lamp(g, 34.0, 110.0, Color(0.86, 0.86, 0.96), 0.40 * exp(-6.0 * a))
		f.flecks(f.parts["add"], o, a, 0.7, 16, 761, 170.0, Color("#fff4e0"), Color("#c8b08a"), -PI * 0.5, PI * 1.4, 90.0, 1.2)
		f.view["shake"] += f.hit_shake(a, 3.0, 80.0, 0.14)
	_sit_dust(f, t - SIT, 0.60)
	_moonbeam(f, t, 0.75 * smoothstep(0.9, 1.9, t))
	# 最後の綿がゆらゆら降りてきて、頭の上にのる
	var s := RBMHeroFx.ramp(t, 1.35, CROWN)
	if s > 0.0:
		var head := g + Vector2(-13, -61)
		var from := head + Vector2(26, -96)
		var q := from.lerp(head, s) + Vector2(15.0 * sin(s * 8.5) * (1.0 - s), 4.0 * absf(cos(s * 8.5)) * (1.0 - s))
		var bob := -2.0 * exp(-7.0 * maxf(t - CROWN, 0.0)) * absf(sin(maxf(t - CROWN, 0.0) * 16.0))
		f.book_puff(f.parts["cotton"], q + Vector2(0, bob), 15.0, 0.20, 3, 0.0, 1.0, minf(s * 8.0, 1.0))
		if t >= CROWN and t < CROWN + 0.4:
			f.twinkle(f.parts["add"], head + Vector2(6, -7), 7.0 * sin(PI * (t - CROWN) / 0.4), WHITE)
