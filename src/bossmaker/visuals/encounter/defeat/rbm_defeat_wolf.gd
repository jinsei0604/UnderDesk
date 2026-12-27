extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## 狼が倒れる「銀の炎」（2026-12-27 ユーザーの指示: 銀色の炎が出て、そのまま消える）: 打たれた勢いで土を削って下がり、力が抜けて座り込む
## → 天を仰いで最後の遠吠え。足元から銀の炎が立ち、声と一緒に大きくなる → 炎が体を包み、足元から燃え尽きる
## → 炎も細くなって消え、あとには何も残らない（遠吠えの響きだけが残る）。

const SOUNDS := ["enc:wolf_yelp", "enc:wolf_down", "enc:wolf_howl", "enc:wolf_fade", "enc:dragon_burn"]
const EARTH := ["#2a1f22", "#3a2c2e", "#4d3b3b", "#624d4a", "#79625c", "#927a71", "#ae968b"]
## 銀の炎: 縁は暗い鋼、中ほどは銀、芯は白
const SILVER := ["#1b1f2a", "#343b4e", "#555f76", "#78839c", "#9aa5bc", "#bac4d6", "#d5dde9", "#ebf0f8", "#ffffff"]
const SMOKE := ["#262c3a", "#363e50", "#4a5469", "#626d84", "#7d89a1", "#9ca8be", "#c0cadb"]
const LIGHT := Color(0.60, 0.80, 1.0)
const SKID := 0.34
const HOWL := 0.78
## 炎が体へ移る → 体が燃え尽きる → 炎が消える
const TAKE := 1.50
const GONE := 2.32
const OUT := 2.86

func duration() -> float:
	return 3.05

func prepare() -> void:
	blow = {"hot": Color("#ffffff"), "cool": Color("#b8c0d2"), "light": Color(0.80, 0.86, 1.0), "chips": [], "count": 0, "size": 0.0, "dust": EARTH, "spark": 16}

func build(f: RBMHeroFxBase) -> void:
	var fire := SILVER
	f.parts["blaze_b"] = f.book_quad(f.back, "blaze_back", fire, SMOKE, {"halo": 0.0, "seed": 2.0})
	f.parts["dust"] = f.live(f.puff_layer(f.front, fire, EARTH))
	f.parts["blaze_f"] = f.book_quad(f.front, "blaze_back", fire, SMOKE, {"halo": 0.0, "seed": 5.0})
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	var h := home() + Vector2(18, 0)
	p.at(0.0, "yelp", func(): p.sfx.play("enc:wolf_yelp", -1.0))
	p.at(SKID, "down", func():
		p.sfx.play("enc:wolf_down", -1.0)
		p.camera.shake(3, 0.3))
	p.at(HOWL, "howl", func(): p.sfx.play("enc:wolf_howl", -2.0))
	p.at(HOWL + 0.10, "fire", func(): p.sfx.play("enc:dragon_burn", 0.0, 0.0, -1.0, 1.15))
	p.at(TAKE, "take", func(): p.sfx.play("enc:wolf_fade", -3.0))
	var slide := roundf(11.0 * (1.0 - pow(1.0 - minf(t / SKID, 1.0), 3.0))) * 2.0
	bs.foot = h + Vector2(slide, 0)
	if t < SKID:
		bs.pose = 11
	elif t < HOWL:
		bs.pose = 6
		bs.foot += Vector2(0, 2.0 if t < SKID + 0.07 else 0.0)
	else:
		bs.pose = 5
	var r := body_rect()
	body["heat"] = 0.90 * smoothstep(HOWL + 0.10, TAKE + 0.15, t)
	body["heat_col"] = Vector3(1.12, 1.18, 1.30)
	body["heat_low"] = 1.0 - 0.7 * smoothstep(HOWL + 0.35, TAKE + 0.25, t)
	body["heat_y"] = Vector2(r.position.y, r.end.y)
	body["pal"] = hexes(["#ffffff", "#dfe4ee", "#9aa3b6", "#565d70", "#262a38"])
	body["burn"] = RBMHeroFx.ramp(t, TAKE, GONE)
	body["burn_from"] = Vector2(r.get_center().x, r.end.y)
	body["burn_axis"] = Vector2(0, -1)
	body["burn_reach"] = r.size.y
	body["burn_dir"] = 0.72
	body["burn_grain"] = 0.085
	gone = t > GONE + 0.02

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(home()) + Vector2(20, 0)
	var pf: RBMFxSprites = f.parts["dust"]
	var b: RBMHeroFxBatch = f.parts["add"]
	_earth(f, g, t, pf)
	# 銀の炎: 声と一緒に大きくなり、体を包み、体が燃え尽きると細くなって消える
	var fire := RBMHeroFx.env(t, HOWL + 0.06, TAKE + 0.10, GONE + 0.02, OUT)
	var grow := smoothstep(HOWL, TAKE + 0.30, t)
	var thin := 1.0 - 0.55 * smoothstep(GONE - 0.05, OUT, t)
	var flick := 0.90 + 0.06 * sin(t * 27.0) + 0.04 * sin(t * 43.0)
	f.view["dim"] = 0.42 * RBMHeroFx.env(t, HOWL - 0.1, HOWL + 0.5, GONE, OUT + 0.15)
	f.view["dim_col"] = Color(0.012, 0.016, 0.03)
	var kb := lerpf(0.72, 1.12, grow) * thin
	f.blaze(f.parts["blaze_b"], g + Vector2(2, 1), kb, t, fire, false, {"stretch": Vector2(0.94, 1.22)})
	# 手前の炎は、体が燃えはじめてから下から立ち上がり、体を包んで隠す（奥の炎と1つの炎に見える）
	var u0 := RBMHeroFx.ramp(t, TAKE - 0.16, GONE - 0.20)
	f.blaze(f.parts["blaze_f"], g + Vector2(-3, 7), lerpf(0.42, 0.94, u0) * thin, t + 0.35, fire * smoothstep(0.0, 0.25, u0), false, {"stretch": Vector2(lerpf(1.16, 0.96, u0), lerpf(0.70, 1.10, u0)), "flip": true})
	# 炎の中で、銀がきらりと光る
	for i in range(9):
		var u := fposmod(t * (1.1 + 0.5 * n1(i, 121)) + n1(i, 122), 1.0)
		var s := int(t * (1.1 + 0.5 * n1(i, 121)) + n1(i, 122))
		f.twinkle(b, g + Vector2((n1(i + s * 9, 123) - 0.5) * 74.0 * (1.0 - 0.4 * u), -14.0 - 92.0 * n1(i + s * 9, 124) - 16.0 * u) * Vector2(1.0, 1.0), 9.0 * sin(PI * u) * fire, Color(0.95, 0.98, 1.0, 1.0))
	# 炎の中を、細い銀の筋が駆け上がる
	for i in range(18):
		var u := fposmod(t * (1.5 + 0.8 * n1(i, 41)) + n1(i, 42), 1.0)
		var x := (n1(i, 43) - 0.5) * 58.0 * (1.0 - 0.55 * u) + 3.0 * sin(t * 6.0 + i)
		var at := g + Vector2(x, -8.0 - 104.0 * grow * u)
		b.streak(at + Vector2(0, 5.0 + 9.0 * n1(i, 44)), at, 1.2, Color(1.0, 1.0, 1.0, 0.85 * fire * sin(PI * u)), Color(0.75, 0.84, 1.0, 0.0))
	f.embers(b, Rect2(g.x - 52, g.y - 76, 104, 76), t, 46, 51, 96.0, Color("#eef2fc"), fire, 1.5, 8.0)
	f.lamp(g, 30.0, 210.0, LIGHT, 0.85 * fire * flick)
	ally_glow(f, Color("#e2e9fa"), 0.65 * fire)
	# 体へ燃え移る瞬間に、ひと息強くなる
	var a := t - TAKE
	f.flecks(b, g + Vector2(0, -26), a, 0.95, 44, 61, 270.0, Color("#ffffff"), Color("#9aa6c0"), -PI * 0.5, PI * 0.95, -50.0, 1.5)
	f.view["shake"] += f.hit_shake(a, 5.0, 70.0, 0.4)
	gust(f, a, 0.40, 0.7)
	# 最後の火の粉が、上へ流れて消える
	f.embers(b, Rect2(g.x - 40, g.y - 110, 80, 90), t, 18, 81, 60.0, Color("#dfe6f4"), RBMHeroFx.env(t, GONE - 0.2, GONE + 0.1, OUT, OUT + 0.45), 1.3, 10.0)

## 土を削って下がる → 座り込む
func _earth(f: RBMHeroFxBase, g: Vector2, t: float, pf: RBMFxSprites) -> void:
	for i in range(22):
		var b0 := t - SKID * float(i) / 22.0
		var u := b0 / (0.5 + 0.35 * n1(i, 21))
		if b0 <= 0.0 or u >= 1.0:
			continue
		var x := g.x - 40.0 + 13.0 * float(i) / 22.0 + 24.0 * n1(i, 22)
		f.book_puff(pf, Vector2(x + 10.0 * u, g.y + 3.0 - 8.0 * u - 3.0 * n1(i, 23)), (14.0 + 12.0 * n1(i, 24)) * (0.5 + 0.7 * sqrt(u)), 0.2 + 0.76 * u, i, 0.0, 0.95, 0.9)
	var ad := t - SKID
	for i in range(20):
		var u := (ad - 0.02 * n1(i, 31)) / (0.5 + 0.4 * n1(i, 32))
		if u <= 0.0 or u >= 1.0:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		f.book_puff(pf, g + Vector2(side * (14.0 + 40.0 * (1.0 - exp(-4.0 * ad)) * (0.4 + 0.6 * n1(i, 33))), 4.0 - 7.0 * n1(i, 34) - 7.0 * u), (15.0 + 12.0 * n1(i, 35)) * (0.45 + 0.8 * sqrt(u)), 0.2 + 0.76 * u, i + 3, 0.0, 0.95, 0.9)
