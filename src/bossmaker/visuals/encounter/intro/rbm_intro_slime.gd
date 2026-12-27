extends "res://src/bossmaker/visuals/encounter/rbm_intro_stage_base.gd"
## スライムの登場（流れと時刻は案B・第2版のまま。2026-12-27 エフェクトを作り直し）。赤い粘体のねばっこい不気味さと弾む重さ。
## 寄り: 糸を引いた赤いしずくが一滴ずつ落ち、粘液の水たまりが波紋を立てて広がり、真ん中がふくらむ。
## 引き: 水たまりから体が盛り上がる（根元で粘液が波打つ）→ 高く伸びて溜める → どすんと落ちて粘液の冠が上がり、しずくが床に散る
## → にらむ → 題字。
const SOUNDS := ["enc:slime_drip", "enc:slime_bubble", "enc:slime_stretch", "enc:slime_splat", "enc:slime_glare"]
const JELLY := ["#6e2029", "#8f2d33", "#ab3939", "#c04440", "#d1524a", "#e06558", "#f28a78", "#ffc0ac", "#fff2ea"]
## 飛び散る冠（体より明るい、光の透ける粘液）
const CROWN := ["#94303a", "#ab3d42", "#c24a49", "#d35850", "#e26a5c", "#ee806e", "#f89c88", "#ffcab8", "#fff4ee"]
const CROWN_DARK := ["#8e2e38", "#a63c41", "#bc4948", "#ce564f", "#de685a", "#ec7e6c", "#f8a28e"]
const DARK_JELLY := ["#6e2029", "#872a31", "#a0353a", "#b64142", "#c94f4a", "#dc6558", "#f08a78"]
const DROPS := [0.45, 0.67, 0.89, 1.11]
const FALL := 0.18
const SLAM := 2.35

func prepare() -> void:
	super.prepare()
	eye_color = Color(1.0, 0.5, 0.45)

func duration() -> float:
	return 4.45

func build(f: RBMHeroFxBase) -> void:
	f.parts["floor"] = f.live(RBMFxLiquid.make(f.back, hexes(JELLY), {"glow": 0.0, "thresh": 0.15}))
	f.parts["crown_b"] = f.book_quad(f.back, "splash_b_back", CROWN, CROWN_DARK, {"halo": 0.0, "seed": 3.0})
	f.parts["crown_f"] = f.book_quad(f.front, "splash_b_front", CROWN, CROWN_DARK, {"halo": 0.0, "seed": 3.0})
	f.parts["drops"] = f.live(RBMFxLiquid.make(f.front, hexes(JELLY), {"glow": 0.0, "thresh": 0.15}))

func act(t: float, _dt: float) -> void:
	var home: Vector2 = p.boss_foot()
	open_from_list(t)
	fade_in(t, 0.36, 0.25)
	bars(t, 0.30)
	if t < 1.40:
		p.camera.cut(2, home + Vector2(-30, -70))
		dark_bg = 0.5
		ally_tint(Color(0.35, 0.35, 0.45))
		bs = {}
		for i in range(4):
			p.at(float(DROPS[i]) + FALL, "plop%d" % i, func(): p.sfx.play("enc:slime_drip", -4.0 + i, 0.0, -1.0, 1.0 + i * 0.06))
		return
	p.at(1.40, "cut2", func(): p.camera.cut(1, Vector2(640, 360)))
	var lift := smoothstep(1.40, 1.6, t)
	dark_bg = 0.5 * (1.0 - lift)
	ally_tint(Color(0.35, 0.35, 0.45).lerp(Color.WHITE, lift))
	if t < 1.95:
		var rise_k := ease_out((t - 1.42) / 0.5)
		bs = {"pose": 6, "foot": home + Vector2(0, roundf(150.0 * (1.0 - rise_k) / 2.0) * 2.0), "ground": home.y + 2}
		p.se(1.42, "enc:slime_bubble", -2.0)
	elif t < SLAM:
		bs = {"pose": 9 if t >= 2.05 else 0, "foot": home}
		p.se(2.05, "enc:slime_stretch", -3.0)
	else:
		bs = {"pose": 0, "foot": home}
	if t >= SLAM and t < SLAM + 0.22:
		bs = {"pose": 10, "foot": home}
	p.at(SLAM, "slam", func():
		p.sfx.play("enc:slime_splat", 0.0)
		p.camera.shake(4, 0.35))
	p.at(SLAM + 0.05, "brace", func(): allies_brace(true, 4.0))
	p.at(SLAM + 0.25, "glare", func(): p.sfx.play("enc:slime_glare", -4.0))
	if t >= SLAM + 0.22 and t < SLAM + 0.36:
		bs = {"pose": 4, "foot": home}
	p.at(3.5, "relax", func(): allies_brace(false))
	title_card(t, 2.75, Color(1.0, 0.5, 0.45))

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(p.boss_foot())
	var fl: RBMFxLiquid = f.parts["floor"]
	var dr: RBMFxLiquid = f.parts["drops"]
	# 糸を引いて落ちるしずくと、はねる小さなしずく
	for i in range(4):
		var at := g + Vector2(-5.0 + 3.0 * i, 0)
		var s := (t - float(DROPS[i])) / FALL
		if s > 0.0 and s < 1.0:
			var y := lerpf(-118.0, -2.0, s * s)
			dr.add(at + Vector2(0, y), 5.4, 0.85, 0.0, Vector2(0, 11.0 * s))
			for k in range(7):
				dr.add(at + Vector2(0.7 * sin(k * 1.7 + t * 20.0), y - 6.0 - 6.4 * k * (0.5 + 0.6 * s)), 3.4 - 0.34 * k, 0.6, 0.0, Vector2(0, 6.5))
		f.drops(dr, at + Vector2(0, -2), t - float(DROPS[i]) - FALL, 10 if i < 3 else 5, 71 + i * 5, {"speed": 135.0 + 12.0 * i, "size": 3.8, "life": 0.55 if i < 3 else 0.36, "grav": 560.0, "spread": 1.9, "area": Vector2(5, 2), "floor": g.y + 4.0, "stretch": 0.02, "cool": 0.55})
	# 水たまり: 落ちるたびに波紋が走って広がる。体が起き上がると吸い込まれる
	var pool := smoothstep(0.60, 1.35, t) * (1.0 - smoothstep(1.72, 2.12, t))
	if pool > 0.0:
		for i in range(32):
			var th := TAU * float(i) / 32.0 + 0.5 * n1(i, 41)
			var rr := pow(n1(i, 42), 0.6) * 46.0 * pool
			var heat := 0.50 + 0.16 * n1(i, 45)
			for j in range(4):
				var a0 := t - float(DROPS[j]) - FALL
				if a0 > 0.0:
					heat += 0.30 * exp(-pow((rr - 95.0 * a0) / 6.0, 2.0)) * exp(-3.0 * a0)
			fl.add(g + Vector2(cos(th) * rr, sin(th) * rr * 0.30), (7.0 + 6.0 * n1(i, 43)) * (0.35 + 0.65 * pool) * smoothstep(0.0, 0.08, pool), heat, 0.0, Vector2.ZERO, 0.42)
	# 真ん中がふくらむ
	var bulge := RBMHeroFx.env(t, 1.14, 1.40, 1.62, 1.82)
	if bulge > 0.10:
		# 山のすそ: 水たまりへなだらかに続く
		for i in range(9):
			var far := (float(i) - 4.0) / 4.0
			dr.add(g + Vector2(far * (33.0 + 5.0 * bulge), 4.5 - 3.5 * far * far), (13.0 - 4.5 * absf(far)) * (0.88 + 0.12 * bulge), 0.50 + 0.05 * sin(t * 11.0 + i), 0.0, Vector2.ZERO, 0.30 + 0.32 * smoothstep(0.10, 0.55, bulge))
		for i in range(5):
			var off := float(i) - 2.0
			dr.add(g + Vector2(off * 9.0 + 1.5 * sin(t * 17.0 + i), 2.0 - 20.0 * bulge * (1.0 - 0.24 * absf(off))), (11.0 + 4.0 * bulge) * (0.88 + 0.12 * bulge), 0.52 + 0.10 * sin(t * 13.0 + i), 0.0, Vector2.ZERO, 0.42 + 0.58 * smoothstep(0.10, 0.60, bulge))
	# 起き上がる体の根元で粘液が波打つ
	var lip := RBMHeroFx.env(t, 1.42, 1.50, 1.82, 2.10)
	if lip > 0.0:
		for i in range(16):
			var th := PI * (float(i) + 0.5) / 16.0
			dr.add(g + Vector2(cos(th) * (36.0 + 10.0 * lip), 1.0 + sin(th) * 6.0), (7.5 + 3.5 * n1(i, 51) + 1.8 * sin(t * 15.0 + i * 1.9)) * lip, 0.50 + 0.18 * n1(i, 52), 0.0, Vector2.ZERO, 0.62)
	f.drops(dr, g + Vector2(0, -16), t - 1.50, 18, 91, {"speed": 200.0, "size": 4.8, "life": 0.85, "grav": 560.0, "spread": 2.2, "area": Vector2(30, 6), "floor": g.y + 8.0, "stretch": 0.02, "cool": 0.55})
	# 伸び上がった体の脇からたれる
	for i in range(4):
		var side := -1.0 if i % 2 == 0 else 1.0
		f.drops(dr, g + Vector2(side * (15.0 + 5.0 * i), -52.0 + 8.0 * i), t - 2.06 - 0.05 * i, 4, 131 + i * 5, {"speed": 60.0, "size": 4.2, "life": 0.7, "grav": 620.0, "spread": 1.2, "area": Vector2(4, 3), "floor": g.y + 3.0, "stretch": 0.02, "cool": 0.55})
	# どすん
	var a := t - SLAM
	if a < 0.0:
		return
	var o := {"speed": 1.15, "start": 0.05, "erode": smoothstep(0.42, 0.88, a), "light": 1.05, "heat": 1.0, "heat_cut": 0.02}
	f.show_book(f.parts["crown_b"], g + Vector2(0, 3), 1.02, a, o)
	f.show_book(f.parts["crown_f"], g + Vector2(0, 7), 1.02, a, o)
	var od := {"speed": 430.0, "size": 6.2, "life": 1.15, "grav": 760.0, "spread": PI * 1.15, "area": Vector2(36, 10), "floor": g.y + 20.0, "stretch": 0.02, "cool": 0.55}
	f.drops(dr, g + Vector2(0, -14), a, 58, 51, od)
	var os := od.duplicate()
	os.merge({"size": 5.4, "floor": g.y + 4.0, "depth": 24.0, "stay": 0.75, "heat": 0.72}, true)
	f.stains(fl, g + Vector2(0, -14), a, 58, 51, os)
	f.lamp(g, 26.0, 170.0, Color(1.0, 0.36, 0.40), 0.34 * exp(-6.0 * a))
	f.view["shake"] += f.hit_shake(a, 13.0, 80.0, 0.35)
	gust(f, a, 0.5)
	ally_glow(f, Color("#ff8a70"), 0.6 * exp(-5.0 * a))
	# にらむ間も、体の縁からしずくがひとつふたつ落ちる
	for i in range(3):
		f.drops(dr, g + Vector2(-30.0 + 30.0 * i, -18.0 - 8.0 * n1(i, 141)), t - 2.95 - 0.24 * i, 2, 151 + i * 4, {"speed": 30.0, "size": 4.0, "life": 0.6, "grav": 560.0, "spread": 0.8, "area": Vector2(3, 2), "floor": g.y + 3.0, "stretch": 0.02, "cool": 0.55})
