extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## スライムが倒れる「はじける」（2026-12-26 作り直し。2026-12-27 ユーザーの希望で、後に残る紅玉をやめた）:
## 体の中が赤く光って膨らみ、表面から粘液がこぼれる → ぺたんとつぶれて溜める → 粘液の冠を上げてはじけ、しずくが床じゅうに落ちる
## → 水たまりが湯気を立てて、その場で乾いて消える（後には何も残らない）。

const SOUNDS := ["enc:slime_wobble", "enc:slime_splat", "enc:slime_fizz", "enc:slime_bubble", "enc:slime_stretch"]
const JELLY := ["#6e2029", "#8f2d33", "#ab3939", "#c04440", "#d1524a", "#e06558", "#f28a78", "#ffc0ac", "#fff2ea"]
## 飛び散る冠（体より明るい、光の透ける粘液）
const CROWN := ["#94303a", "#ab3d42", "#c24a49", "#d35850", "#e26a5c", "#ee806e", "#f89c88", "#ffcab8", "#fff4ee"]
const CROWN_DARK := ["#8e2e38", "#a63c41", "#bc4948", "#ce564f", "#de685a", "#ec7e6c", "#f8a28e"]
const DARK_JELLY := ["#6e2029", "#872a31", "#a0353a", "#b64142", "#c94f4a", "#dc6558", "#f08a78"]
const RED := Color("#ff6a58")
const SWELL := 0.30
const SQUASH := 0.72
const POP := 0.86

func duration() -> float:
	return 2.5

func prepare() -> void:
	blow = {"hot": Color("#ffd0bd"), "cool": Color("#d95a4f"), "light": Color(1.0, 0.42, 0.34), "chips": [], "count": 0, "size": 0.0, "dust": DARK_JELLY, "spark": 10, "glare": 0.34}

func build(f: RBMHeroFxBase) -> void:
	f.parts = {}
	f.parts["floor"] = f.live(RBMFxLiquid.make(f.back, hexes(JELLY), {"glow": 0.0, "thresh": 0.15}))
	f.parts["crown_b"] = f.book_quad(f.back, "splash_a_back", CROWN, CROWN_DARK, {"halo": 0.0, "seed": 3.0})
	f.parts["crown_f"] = f.book_quad(f.front, "splash_a_front", CROWN, CROWN_DARK, {"halo": 0.0, "seed": 3.0})
	f.parts["drops"] = f.live(RBMFxLiquid.make(f.front, hexes(JELLY), {"glow": 0.0, "thresh": 0.15}))
	f.parts["steam"] = f.live(f.puff_layer(f.front, RBMFxBook.FIRE, ["#8a5a5c", "#a27274", "#b98b8c", "#cda5a4", "#dfbfbc", "#eed7d3", "#fbeeea"]))

func act(t: float, _dt: float) -> void:
	var h := home() + Vector2(18, 0)
	p.at(0.0, "wobble", func(): p.sfx.play("enc:slime_wobble", -2.0))
	p.at(SWELL, "swell", func(): p.sfx.play("enc:slime_bubble", -3.0, 0.0, -1.0, 0.8))
	p.at(SQUASH - 0.05, "squeeze", func(): p.sfx.play("enc:slime_stretch", -5.0, 0.0, 0.3))
	p.at(POP, "splat", func():
		p.sfx.play("enc:slime_splat", 2.0)
		p.camera.shake(5, 0.35))
	p.at(POP + 0.70, "fizz", func(): p.sfx.play("enc:slime_fizz", -6.0))
	if t >= POP:
		gone = true
		return
	var jit := 2.0 if int(t / 0.035) % 2 == 0 else -2.0
	if t < SWELL:
		bs.pose = 11 if int(t / 0.07) % 2 == 0 else 10
		bs.foot = h + Vector2(jit, 0)
	elif t < SQUASH:
		bs.pose = 9 if t > SWELL + 0.10 else 0
		bs.foot = h + Vector2(jit if t > SWELL + 0.2 else 0.0, 0)
	else:
		bs.pose = 3
		bs.foot = h
	var r := body_rect()
	body["heat"] = 0.9 * smoothstep(SWELL, SQUASH, t)
	body["heat_col"] = Vector3(1.35, 0.55, 0.42)
	body["heat_low"] = 0.35
	body["heat_y"] = Vector2(r.position.y, r.end.y)

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(home()) + Vector2(9, 0)
	var a := t - POP
	var floor_l: RBMFxLiquid = f.parts["floor"]
	var dr: RBMFxLiquid = f.parts["drops"]
	f.view["dim"] = 0.34 * RBMHeroFx.env(t, SWELL, SQUASH, POP + 0.12, POP + 0.7)
	f.view["dim_col"] = Color(0.07, 0.01, 0.03)
	# 膨らむ間: 体の中の赤い光が床へもれ、粘液が脇からたれて足元にたまる
	var glow := RBMHeroFx.env(t, SWELL, SQUASH, POP, POP + 0.05)
	f.lamp(g, 34.0, 110.0, Color(1.0, 0.30, 0.34), 0.28 * glow * (0.85 + 0.15 * sin(t * 40.0)))
	if t < POP + 0.4:
		for i in range(7):
			var side := -1.0 if i % 2 == 0 else 1.0
			f.drops(dr, g + Vector2(side * (15.0 + 13.0 * n1(i, 31)), -30.0 - 22.0 * n1(i, 32)), t - 0.06 - 0.10 * i, 3, 71 + i * 5, {"speed": 110.0, "size": 4.2, "life": 0.8, "grav": 620.0, "spread": 1.1, "area": Vector2(4, 3), "floor": g.y + 3.0, "stretch": 0.02, "cool": 0.55})
	var pool := smoothstep(0.1, POP, t) * 0.45 + 0.55 * (1.0 - exp(-7.0 * maxf(a, 0.0)))
	if t < POP:
		pool = smoothstep(0.1, POP, t) * 0.45
	var dry := smoothstep(0.62, 1.52, a)
	for i in range(30):
		var th := TAU * float(i) / 30.0 + 0.5 * n1(i, 41)
		var rr := pow(n1(i, 42), 0.6) * (66.0 if a > 0.0 else 36.0) * pool * (1.0 - 0.14 * dry)
		var s := (7.0 + 6.5 * n1(i, 43)) * (0.4 + 0.6 * pool) * (1.0 - smoothstep(0.04 + 0.50 * n1(i, 44), 0.42 + 0.58 * n1(i, 44), dry))
		floor_l.add(g + Vector2(cos(th) * rr, sin(th) * rr * 0.30), s, 0.62 + 0.18 * n1(i, 45), 0.0, Vector2.ZERO, 0.42)
	if a < 0.0:
		return
	# はじける: 粘液の冠と、床じゅうへ飛ぶしずく
	var o := {"speed": 1.05, "start": 0.05, "erode": smoothstep(0.50, 1.02, a), "light": 1.05, "heat": 1.0, "heat_cut": 0.02}
	f.show_book(f.parts["crown_b"], g + Vector2(0, 3), 1.05, a, o)
	f.show_book(f.parts["crown_f"], g + Vector2(0, 5), 1.05, a, o)
	f.drops(dr, g + Vector2(0, -16), a, 64, 51, {"speed": 430.0, "size": 6.6, "life": 1.25, "grav": 760.0, "spread": PI * 1.15, "area": Vector2(30, 12), "floor": g.y + 20.0, "stretch": 0.02, "cool": 0.55})
	f.stains(floor_l, g + Vector2(0, -16), a, 64, 51, {"speed": 430.0, "size": 5.6, "grav": 760.0, "spread": PI * 1.15, "area": Vector2(30, 12), "floor": g.y + 4.0, "depth": 24.0, "stay": 0.62, "heat": 0.74})
	f.lamp(g, 26.0, 190.0, Color(1.0, 0.36, 0.40), 0.5 * exp(-6.0 * a))
	f.view["shake"] += f.hit_shake(a, 12.0, 80.0, 0.35)
	gust(f, a, 0.55)
	ally_glow(f, Color("#ff8a70"), 0.8 * exp(-5.0 * a))
	# 乾く: 湯気が低く立つ
	var pf: RBMFxSprites = f.parts["steam"]
	for i in range(24):
		var b := a - 0.62 - 0.036 * i
		var u := b / (0.55 + 0.3 * n1(i, 61))
		if u <= 0.0 or u >= 1.0:
			continue
		f.book_puff(pf, g + Vector2((n1(i, 62) - 0.5) * 124.0, 4.0 - 10.0 * n1(i, 63) - 20.0 * u), 9.0 + 12.0 * sqrt(u), 0.25 + 0.7 * u, i, 0.0, 1.0, 0.5)
