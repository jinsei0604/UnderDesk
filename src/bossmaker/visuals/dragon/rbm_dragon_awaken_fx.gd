extends RBMDragonFxBase
## 竜の覚醒の炎・煙・暗転・解放の絵（2026-12-26。体の動き・時刻・音・黒い雷は前と同じ。表示専用）。
## 足元から黒い炎が噴き上がって体を包む → 咆哮で炎が大きくなり、黒い雷が落ちるたびに床が紅く照らされる
## → 暗転の中に目だけが残る → 炎の殻が内側から弾け、床が割れ、黒紅の火柱と衝撃の波が広がる → 煙が晴れて火の粉が昇る。

const REVEAL := 3.04
const Bolts := preload("res://src/bossmaker/visuals/dragon/rbm_dragon_awaken_bolts.gd")

var light: ColorRect
var blaze_back: ColorRect
var blaze_front: ColorRect
var blaze_low: ColorRect
var pf_back: RBMFxSprites
var pf_front: RBMFxSprites
var roar: Array = []
var kit: Dictionary
var column: ColorRect
var air: ColorRect
var gusts: Array = []
var rings: Array = []
var rk: RBMFxSprites
var rk_back: RBMFxSprites
var b_back: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var b_eye: RBMHeroFxBatch
var veil: ColorRect

const EMBER := Color("#ff5a48")
const EMBER_HOT := Color("#ffd0b4")

func _build() -> void:
	light = light_quad(back, 133.0, {"wall": 0.55})
	gusts.append(wave_quad(back, wave5(), {"seed": 2.6, "gaps": .42}))
	gusts.append(wave_quad(back, wave5(), {"seed": 5.2, "gaps": .55}))
	column = book_quad(back, "column", fire9(), smoke7(), {"seed": 2.0, "halo": .8, "halo_col": glow3()})
	air = book_quad(back, "air_b", fire9(), smoke7(), {"seed": 7.0, "halo": .9, "halo_col": glow3()})
	kit = boom_kit("burst_b", fire9(), smoke7(), {"seed": 6.0, "slab": "slab_slam", "rock": RBMFxBook.CASTLESTONE, "dust": false, "halo_col": glow3(), "lit": glow3() * 0.45, "halo": 1.0})
	rk_back = rock_layer(back, RBMFxBook.CASTLESTONE, fire9())
	pf_back = puff_layer(back, RBMFxBook.BLACKFLAME, RBMFxBook.BLACKSMOKE)
	blaze_back = book_quad(back, "blaze_back", RBMFxBook.BLACKFLAME, RBMFxBook.BLACKSMOKE, {"seed": 1.0, "halo": .6, "halo_col": Vector3(1.0, .16, .20)})
	b_back = batch(back)
	blaze_front = book_quad(front, "blaze_front", RBMFxBook.BLACKFLAME, RBMFxBook.BLACKSMOKE, {"seed": 4.0, "halo": .4, "halo_col": Vector3(1.0, .16, .20)})
	blaze_low = book_quad(front, "blaze_front", RBMFxBook.BLACKFLAME, RBMFxBook.BLACKSMOKE, {"seed": 9.0, "halo": .3, "halo_col": Vector3(1.0, .16, .20)})
	pf_front = puff_layer(front, RBMFxBook.BLACKFLAME, RBMFxBook.BLACKSMOKE)
	rk = rock_layer(front, RBMFxBook.CASTLESTONE, fire9())
	for i in range(3):
		roar.append(wave_quad(front, ["#2a0614", "#7e1028", "#d62a3e", "#ff8a6a", "#ffe0d0"], {"seed": 3.0 + i * 2.1, "gaps": .82}))
	for i in range(2):
		rings.append(wave_quad(front, wave5(), {"seed": 8.0 + i * 3.1, "gaps": .82}))
	b_front = batch(front)
	veil = ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.position = Vector2(-40, -40)
	veil.size = Vector2(720, 440)
	veil.color = Color(0, 0, 0, 0)
	front.add_child(veil)
	b_eye = batch(front)

func _step(t: float) -> void:
	for b in [b_back, b_front, b_eye]:
		(b as RBMHeroFxBatch).reset()
	for s in [pf_back, pf_front, rk, rk_back]:
		(s as RBMFxSprites).reset()
	var lights := []
	_cocoon(t, lights)
	_roar(t)
	_bolt_lights(t, lights)
	_release(t, lights)
	_eye(t)
	for b in [b_back, b_front, b_eye]:
		(b as RBMHeroFxBatch).commit()
	for s in [pf_back, pf_front, rk, rk_back]:
		(s as RBMFxSprites).commit()

## 黒い炎の殻: 足元から噴き上がり、体を包み、咆哮のたびに大きくなる
func _cocoon(t: float, lights: Array) -> void:
	var rise := RBMHeroFx.ramp(t, 0.42, 1.05)
	var grow := 0.62 + 0.16 * RBMHeroFx.ramp(t, 0.95, 1.4) + 0.20 * RBMHeroFx.ramp(t, 1.6, 2.1)
	var pull := RBMHeroFx.ramp(t, 2.86, REVEAL)
	var alive := rise if t < REVEAL else 0.0
	# 集まる: 床を這って足元へ寄る黒い火と火の粉
	var gather := RBMHeroFx.env(t, 0.06, 0.4, 0.62, 0.95)
	if gather > 0.0:
		inward(b_front, home + Vector2(0, -10), t, 22, 5, 26.0, 120.0, 1.2, Color(EMBER, 0.85), gather * 0.8, 1.6)
		lights.append([home + Vector2(0, 6), 30.0, 130.0, Color(1.0, 0.22, 0.24), 0.7 * gather])
	for q in [blaze_back, blaze_front, blaze_low]:
		(q as ColorRect).visible = false
	if alive > 0.0:
		# 暗転が明けた後は、弾ける直前に内側へ締まる
		var squeeze := 1.0 - 0.22 * pull * pull
		var sc := grow * (0.30 + 0.70 * rise)
		var hot := 1.12 + 0.14 * RBMHeroFx.env(t, 1.28, 1.34, 1.5, 1.8) + 0.25 * pull
		var st := Vector2(1.46 * squeeze, (0.50 + 0.36 * rise) * (1.0 + 0.10 * pull))
		show_loop(blaze_back, home + Vector2(0, -3), 1.34 * sc, t, {"rate": 1.0, "heat": hot, "light": 0.75, "stretch": st, "tail": 1.0, "foot": 1.0, "cover": 0.50, "fade": minf(1.0, alive * 2.0)})
		show_loop(blaze_front, home + Vector2(0, 0), 1.26 * sc, t + 0.37, {"rate": 1.12, "heat": hot, "light": 0.75, "stretch": st, "tail": 1.0, "foot": 1.0, "cover": 0.50, "flip": true, "fade": minf(1.0, alive * 2.0)})
		show_loop(blaze_low, home + Vector2(4, 6), 0.92 * sc, t + 0.81, {"rate": 1.3, "heat": hot * 1.05, "light": 0.8, "stretch": st * Vector2(1.36, 0.72), "tail": 1.0, "foot": 1.0, "cover": 0.52, "fade": minf(1.0, alive * 2.0)})
		# 炎の上へちぎれて昇る黒い煙
		for i in range(26):
			var q := fposmod(t * 0.55 + RBMHeroFx.r(i, 21), 1.0)
			var side := (RBMHeroFx.r(i, 22) - 0.5) * 2.0
			var p := home + Vector2(side * (34.0 + 40.0 * q) * squeeze + sin(q * 5.0 + i) * 7.0, -96.0 * sc - q * 110.0 * sc)
			book_puff(pf_front if i % 2 else pf_back, p, (50.0 + 66.0 * q) * sc * sin(minf(1.0, q * 3.0) * PI * 0.5), 0.36 + 0.62 * q, i, 0.62 - 0.8 * q, 0.7)
		var flick := 0.85 + 0.15 * sin(t * 9.0) * sin(t * 5.3)
		lights.append([home + Vector2(0, 6), 34.0, 120.0 + 60.0 * grow, Color(1.0, 0.22, 0.24), (0.75 + 0.35 * grow) * rise * flick])
	embers(b_front, Rect2(home + Vector2(-90, -40), Vector2(180, 46)), t, 34, 71, 150.0, EMBER, RBMHeroFx.env(t, 0.5, 0.9, 4.0, 4.6), 1.5, 12.0)

## 咆哮の声の波（口から）
func _roar(t: float) -> void:
	for i in range(roar.size()):
		show_wave(roar[i], mouth, t - 1.28 - 0.24 * i, {"reach": 210.0 + 40.0 * i, "speed": 3.6, "life": 0.72, "trail": 36.0, "lead": 2.0, "squash": 0.82, "power": 0.9})
	for i in range(2):
		show_wave(rings[i], mouth, t - 3.12 - 0.26 * i, {"reach": 420.0, "speed": 3.2, "life": 0.85, "trail": 60.0, "lead": 2.6, "squash": 0.82, "power": 0.75})

## 黒い雷が落ちた所の床が紅く照らされる
func _bolt_lights(t: float, lights: Array) -> void:
	for k in range(Bolts.STRIKES.size()):
		var s: Array = Bolts.STRIKES[k]
		var a := t - float(s[0])
		if a < 0.0 or a > 0.5 or t > 2.32:
			continue
		var p: Vector2 = home + Vector2(0, 4) if str(s[1]) == "cocoon" else Vector2(30.0 + 520.0 * RBMHeroFx.r(k, 5), 250.0 + 50.0 * RBMHeroFx.r(k, 6))
		if lights.size() < 6:
			lights.append([p, 20.0, 80.0 + 70.0 * int(s[3]), Color(1.0, 0.26, 0.30), (1.3 + 0.7 * int(s[3])) * exp(-9.0 * a)])
		if str(s[1]) == "ground" and a < 0.45:
			for j in range(6):
				var th := RBMHeroFx.r(k * 6 + j, 41) * TAU
				var rr := (3.0 + 16.0 * RBMHeroFx.burst(a, 9.0)) * (0.4 + 0.6 * RBMHeroFx.r(k * 6 + j, 42))
				book_puff(pf_front, p + Vector2(cos(th) * rr, sin(th) * rr * 0.4 - 5.0 - 20.0 * a), 18.0 + 14.0 * RBMHeroFx.r(k * 6 + j, 43), a / 0.46, k + j, 1.3 - 1.2 * RBMHeroFx.ramp(a, 0.05, 0.3), 0.8)
			debris(rk, null, p, a, 5, 300 + k, {"speed": 90.0, "up": 170.0, "size": 6.0, "life": 0.5, "area": Vector2(8, 4), "hot": 0.5})

## 解放: 殻が弾け、床が割れ、火柱が立つ
func _release(t: float, lights: Array) -> void:
	var a := t - REVEAL
	var ground := home + Vector2(0, 5)
	show_book(column, ground, 1.12, a, {"speed": 1.35, "start": 0.10, "kick": 0.42, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(a, 0.35, 0.95), "erode": RBMHeroFx.ramp(a, 0.5, 1.35), "light": 0.95, "stretch": Vector2(1.55, 1.05)})
	show_book(air, home + Vector2(0, -56), 1.95, a, {"speed": 1.3, "start": 0.08, "kick": 0.13, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(a, 0.18, 0.62), "erode": RBMHeroFx.ramp(a, 0.32, 1.05), "light": 0.95})
	show_kit(kit, ground, 2.35, a, {"life": 1.35, "out": 1.0 - RBMHeroFx.ramp(a, 1.05, 1.5), "dust": 2.0, "speed": 1.15, "heat": 1.0, "cool": 0.7})
	show_wave(gusts[0], ground, a, {"reach": 860.0, "speed": 2.8, "life": 1.05, "trail": 150.0, "lead": 4.8})
	show_wave(gusts[1], ground, a - 0.14, {"reach": 520.0, "speed": 3.4, "life": 0.85, "trail": 80.0, "lead": 2.8})
	if a < 0.0:
		return
	debris(rk, null, ground, a, 18, 400, {"speed": 260.0, "up": 420.0, "size": 10.0, "life": 1.35, "area": Vector2(56, 14), "hot": 0.5})
	debris(rk_back, null, ground + Vector2(0, -8), a, 18, 420, {"speed": 280.0, "up": 480.0, "size": 9.0, "life": 1.35, "area": Vector2(56, 14), "hot": 0.5})
	flecks(b_front, home + Vector2(0, -50), a, 1.0, 90, 440, 900.0, EMBER_HOT, EMBER, -PI * 0.5, TAU, 150.0, 1.7)
	# 弾けた殻の黒い炎が、四方へちぎれ飛んで煙になる
	for i in range(34):
		var life := 0.60 + 0.45 * RBMHeroFx.r(i, 51)
		var b := a - 0.05 * RBMHeroFx.r(i, 52)
		if b <= 0.0 or b >= life:
			continue
		var th := (float(i) + RBMHeroFx.r(i, 53)) / 34.0 * TAU
		var far := (70.0 + 130.0 * RBMHeroFx.r(i, 54)) * RBMHeroFx.burst(b, 3.4)
		var o := home + Vector2(cos(th) * 48.0, -44.0 + sin(th) * 38.0)
		var p := o + Vector2(cos(th), sin(th) * 0.62) * far + Vector2(0, -16.0 * b)
		book_puff(pf_back, p, (70.0 + 70.0 * RBMHeroFx.r(i, 55)) * (0.6 + 0.6 * RBMHeroFx.burst(b, 6.0)), 0.14 + 0.82 * b / life, i, 0.95 - 1.2 * b / life, 0.8)
	lights.push_front([ground, 40.0, 260.0, Color(1.0, 0.30, 0.30), 2.1 * exp(-2.4 * a) + 0.35 * (1.0 - RBMHeroFx.ramp(a, 0.6, 1.5))])
	if lights.size() > 6:
		lights.resize(6)

## 暗転の中に残る目: 紅い光がにじみ、縦に細い瞳が開いている
func _eye(t: float) -> void:
	var dark := 0.0
	if t >= 2.16 and t < 2.87:
		dark = smoothstep(2.16, 2.32, t) if t < 2.32 else (1.0 if t < 2.68 else 1.0 - smoothstep(2.68, 2.87, t))
	veil.color = Color(0.004, 0.0, 0.004, dark)
	veil.visible = dark > 0.0
	if dark <= 0.0:
		return
	var open := RBMHeroFx.ramp(t, 2.18, 2.34)
	var glare := 0.75 + 0.25 * sin(t * 13.0)
	disc(b_eye, eye, 34.0, 13.0, Color(0.55, 0.02, 0.07, 0.42 * dark * glare), Color(0.3, 0.0, 0.03, 0.0), 26)
	disc(b_eye, eye, 13.0, 6.0, Color(0.95, 0.06, 0.12, 0.55 * dark * glare), Color(0.6, 0.0, 0.05, 0.0), 22)
	for i in range(-6, 7):
		var h := roundf(3.0 * sqrt(maxf(0.0, 1.0 - pow(float(i) / 6.6, 2.0))) * open)
		if h < 1.0:
			continue
		var c := Color("#ff3b3f") if absf(i) > 2 else Color("#ffd9b0")
		if i == 0:
			c = Color("#2a0006")
		c.a = dark
		b_eye.quad(eye + Vector2(i, -h), eye + Vector2(i + 1, -h), eye + Vector2(i + 1, h), eye + Vector2(i, h), c, c, c, c)
	b_eye.streak(eye + Vector2(30, -1), eye + Vector2(6, 0), 1.0, Color(1.0, 0.16, 0.2, 0.7 * dark), Color(1.0, 0.1, 0.1, 0.0))
	b_eye.streak(eye + Vector2(-22, 1), eye + Vector2(-6, 0), 1.0, Color(1.0, 0.16, 0.2, 0.6 * dark), Color(1.0, 0.1, 0.1, 0.0))
