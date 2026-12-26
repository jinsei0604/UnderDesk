extends RBMLavaFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音は前と同じ）:
## 熔鉱炉の番人 → 噴界炉の巨神「噴界の覚醒」。地面が震え、炉が熱を帯びる → 闇が落ち、巨人は影になって炉の口の火と目だけが光る
## → 鼓動のたびに足元の床が1枚ずつ割れて浮き、割れ目の奥から赤い光がもれる → 溶岩がせり上がり、割れ目から噴き出す
## → 床を吹き飛ばして、巨人ごと天まで噴火する（ここで絵が変わる）→ 火が引くと、割れた床の溶岩の中に覚醒後の姿が立つ → 灰と火の粉が降る。

const T := {"curl": 0.45, "dark": 0.90, "beats": [1.40, 1.90, 2.35, 2.75], "caldera": 2.45, "rise": 3.30, "erupt": 3.95, "reveal": 4.75, "done": 4.85, "end": 7.30}
const HOT := Color("#ffe08a")
const ORANGE := Color("#f07a20")
const EMBER := Color("#ff9a24")
const WHITE := Color("#fff6d8")
const ASH_COL := Color(0.62, 0.57, 0.54)
## 構え（2枚目）の目（兜の穴）と炉の口（絵の画素）
const EYES := [Vector2(157, 90), Vector2(164, 90)]
const MOUTH := Vector2(164, 112)
## 床が割れていく段（時刻と、割れる床の本の何コマ目か）。鼓動と揺れの山に合わせて、1段ずつ割れる
const CRACKS := [[1.40, 0], [1.90, 1], [2.35, 2], [2.75, 3], [3.30, 4], [3.52, 5], [3.74, 6]]

var light: ColorRect
var slab: ColorRect
var pool: RBMFxLiquid
var liquid: RBMFxLiquid
var plume: ColorRect
var boom_b: ColorRect
var boom_f: ColorRect
var col_b: ColorRect
var col_f: ColorRect
var ring_b: ColorRect
var ring_f: ColorRect
var pf_back: RBMFxSprites
var pf_front: RBMFxSprites
var rk_back: RBMFxSprites
var rk_front: RBMFxSprites
var b_back: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var b_eye: RBMHeroFxBatch

func duration() -> float:
	return T.end

func impact() -> float:
	return T.done

func stops() -> Array:
	return [[T.erupt, 0.12]]

## 絵が変わる（2 → 4 → 5）のは、噴火の中で見えない間だけ
func pose_keys() -> Array:
	return [[0.0, 1], [T.curl, 2], [float(T.erupt) + 0.1, 4], [float(T.reveal) - 0.15, 5]]

func _build() -> void:
	light = light_quad(back, 130.0, {"wall": 0.5})
	slab = slab_quad(back, "slab_up")
	b_back = pixel_batch(back, false)
	pool = RBMFxLiquid.make(back, RBMHeroFx.pal(RBMFxBook.MAGMA), {"shine": 0.5, "glow": 1.0})
	ring_b = book_quad(back, "dust_back", RBMFxBook.FIRE, RBMFxBook.ASH, {"halo": 0.0, "seed": 3.0})
	pf_back = puff_layer(back)
	boom_b = book_quad(back, "burst_b", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 4.0, "halo": .9})
	col_b = book_quad(back, "column_back", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 1.0, "halo": .6})
	rk_back = rock_layer(back)
	col_f = book_quad(front, "column_front", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 1.0, "halo": 0.0})
	boom_f = book_quad(front, "burst_a", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 6.0, "halo": .4})
	ring_f = book_quad(front, "dust_front", RBMFxBook.FIRE, RBMFxBook.ASH, {"halo": 0.0, "seed": 5.0})
	liquid = RBMFxLiquid.make(front, RBMHeroFx.pal(RBMFxBook.MAGMA))
	pf_front = puff_layer(front)
	rk_front = rock_layer(front)
	b_front = pixel_batch(front, false)
	b_eye = batch(front)
	b_add = pixel_batch(front)

func _beat_k(t: float) -> float:
	var k := 0.0
	for b in T.beats:
		if t >= float(b):
			k = maxf(k, 1.0 - RBMHeroFx.ramp(t - float(b), 0.0, 0.34))
	return k

func _step(t: float) -> void:
	for b in [b_back, b_add, b_front, b_eye, pf_back, pf_front, rk_back, rk_front, pool, liquid]:
		b.reset()
	var ae := t - T.erupt
	var ar := t - T.reveal
	var dark := RBMHeroFx.ramp(t, T.dark, T.dark + 0.5) * (1.0 - RBMHeroFx.ramp(ae, 0.02, 0.1))
	var beat := _beat_k(t)
	var ground := HOME + Vector2(4, 4)
	var lights := []
	var waves := []
	view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [T.dark, 0.2], [float(T.dark) + 0.5, 0.82], [T.erupt, 0.85], [float(T.erupt) + 0.05, 0.30], [T.reveal, 0.45], [T.end, 0.25]])
	view["dim_col"] = Color(0.05, 0.01, 0.0)
	view["shake"] += Vector2(sin(t * 33.0), cos(t * 27.0) * 0.6) * (0.6 * RBMHeroFx.ramp(t, 0.1, T.dark) + 1.4 * RBMHeroFx.ramp(t, T.rise, T.erupt)) * (1.0 - RBMHeroFx.ramp(ae, 0.0, 0.05))
	# 影になって、炉の口の火と目だけが光る
	var mouth := px(MOUTH) if t >= T.curl else at("center", 1, -14, 8)
	var warm := RBMHeroFx.ramp(t, 0.1, T.dark)
	view["hero"]["silhouette"] = dark
	view["hero"]["sil_col"] = Color(0.05, 0.01, 0.01)
	view["hero"]["lit"] = 0.55 * beat * dark + 0.3 * warm * (1.0 - dark)
	view["hero"]["lit_col"] = ORANGE
	if ae < 0.0:
		var mk := maxf(0.45 * warm, dark) * (0.75 + 0.4 * beat)
		var k0 := int(t / 0.022)
		for k in range(maxi(0, k0 - 16), k0 + 1):
			var u := (t - k * 0.022) / 0.30
			book_puff(pf_front, mouth + Vector2((RBMHeroFx.r(k, 3) - 0.5) * 13.0, 3.0 + (RBMHeroFx.r(k, 4) - 0.5) * 6.0 - u * u * 13.0), (6.0 + 9.0 * mk) * (0.7 + 0.5 * RBMHeroFx.r(k, 5)), u, k, 0.55 + 0.6 * mk, 0.4)
		for e in EYES:
			eye_glow(b_eye, px(e), dark * (0.9 + 0.5 * beat), Color(1.0, 0.55, 0.12))
		lights.append([HOME + Vector2(-8, 6), 40.0, 56.0, EMBER, (0.5 + 0.5 * beat) * mk])
	embers(b_add, Rect2(HOME.x - 80, HOME.y - 100, 160, 104), t, 40, 3, 80.0, EMBER, warm * (1.0 - RBMHeroFx.ramp(ae, 0.0, 0.2)), 1.2, 8.0)
	# 鼓動のたびに床が1段ずつ割れ、奥の溶岩が見えていく
	var frame := -1.0
	var since := 9.0
	for c in CRACKS:
		if t >= float(c[0]):
			frame = float(c[1])
			since = t - float(c[0])
	if ae >= 0.0:
		frame = minf(6.0 + ae * 30.0, 29.0)
	var rise := RBMHeroFx.ramp(t, T.rise, T.erupt)
	var cool := RBMHeroFx.ramp(ar, 0.6, 2.4)
	var out := 1.0 - RBMHeroFx.ramp(t, T.end - 0.5, T.end)
	var deep := 0.45 + 0.55 * RBMHeroFx.ramp(t, T.beats[0], T.erupt)
	if frame >= 0.0:
		show_slab_frame(slab, ground, frame, {"fade": out, "heat": clampf(0.72 + 0.55 * beat + 0.5 * rise, 0.0, 1.2) if ae < 0.0 else 1.0 - 0.4 * cool, "lit": Color(1.0, 0.45, 0.14) * (0.5 + 1.1 * beat + 0.9 * rise if ae < 0.0 else 0.9 * exp(-1.6 * ae) + 0.25)})
		if ae < 0.0:
			lights.append([ground, 9.0, 56.0 + 80.0 * deep, ORANGE, (1.0 + 2.4 * beat) * (0.30 + 0.70 * deep) + 1.6 * rise])
			# 割れた拍子に跳ねる小石と土ぼこり
			debris(rk_back if int(frame) % 2 == 0 else rk_front, null, ground, since, 10 + int(frame) * 2, 40 + int(frame) * 7, {"speed": 90.0 + 12.0 * frame, "up": 130.0 + 26.0 * frame, "size": 7.0 + frame, "life": 0.8, "hot": 0.9, "shadow": b_back})
	for b in T.beats:
		var bt := t - float(b)
		waves.append([ground, 20.0 + 300.0 * bt, 0.85 * exp(-6.0 * bt) if bt >= 0.0 else 0.0])
		view["shake"] += hit_shake(bt, 6.0, 50.0, 0.25)
	for c in CRACKS.slice(4):
		view["shake"] += hit_shake(t - float(c[0]), 7.0, 55.0, 0.2)
	# せり上がる溶岩（割れ目の奥）
	var well := RBMHeroFx.ramp(t, T.caldera, T.erupt)
	if well > 0.0:
		var hot := 1.0 - 0.45 * cool
		for i in range(40):
			var ring := sqrt((i + 0.5) / 40.0)
			var th := i * 2.39996 + t * (1.5 - ring)
			var d := 50.0 * ring * (0.55 + 0.45 * well)
			var q := ground + Vector2(cos(th) * d * 1.25, sin(th) * d * 0.36 + 3.0 - 7.0 * rise * (1.0 - ring) * float(ae < 0.0))
			pool.add(q, (6.0 + 5.0 * well) * (0.8 + 0.4 * RBMHeroFx.r(i, 7)) * out, clampf(hot * (0.72 + 0.28 * sin(t * 3.0 + i)), 0.0, 1.0), 0.3 + 0.4 * sin(t * 1.6 + i * 1.3) + 0.3 * cool, Vector2.ZERO, 0.45)
	# 割れ目から噴き出すしずくと煙
	if t >= T.caldera and ae < 0.0:
		for i in range(7):
			var ang := i * 0.897 + 0.4
			var vent := ground + Vector2(cos(ang) * 78.0, sin(ang) * 25.0)
			var born: float = T.caldera + 0.10 * i
			var power := 0.35 + 0.65 * rise
			for k in range(int(maxf(0.0, t - born) / 0.034) - 16, int(maxf(0.0, t - born) / 0.034) + 1):
				if k < 0:
					continue
				var g := t - born - k * 0.034
				if g < 0.0 or g > 0.55 or RBMHeroFx.r(k, 11 + i) > 0.35 + 0.65 * power:
					continue
				var v := Vector2((RBMHeroFx.r(k, 12 + i) - 0.5) * 70.0, -(110.0 + 150.0 * RBMHeroFx.r(k, 13 + i)) * (0.5 + 0.7 * power))
				liquid.add(vent + v * g + Vector2(0, 300.0 * g * g), (1.5 + 2.6 * RBMHeroFx.r(k, 14 + i)) * (1.0 - g / 0.6), 1.0 - 0.8 * g, 0.0, (v + Vector2(0, 600.0 * g)) * 0.014)
			for k in range(10):
				var u := fmod((t - born) * 0.75 + k * 0.1, 1.0)
				if t - born > u / 0.75:
					book_puff(pf_back if i < 4 else pf_front, vent + Vector2((RBMHeroFx.r(k, 21 + i) - 0.5) * 18.0 + 10.0 * u, -u * (62.0 + 30.0 * RBMHeroFx.r(k, 22))), 15.0 + 30.0 * u, 0.30 + 0.68 * u, k + i, 0.6, 0.62)
	if t >= T.rise and ae < 0.0:
		inward(b_add, mouth, t, 70, 15, 8.0, 220.0, 2.0, HOT, rise, 1.4)
	# 噴火: 床を吹き飛ばし、巨人を包んで天まで（中で絵が変わる）→ 火が引く
	body["hidden"] = ae >= 0.07 and ar < -0.12
	show_book(boom_b, ground + Vector2(0, 4), 2.05, ae, {"speed": 1.15, "start": 0.13, "kick": 0.10, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(ae, 0.45, 1.1), "erode": RBMHeroFx.ramp(ae, 0.55, 1.5), "light": 0.85, "under": Vector3(0.6, 0.2, 0.05) * exp(-1.5 * maxf(ae, 0.0))})
	show_book(boom_f, ground + Vector2(-2, 8), 1.86, ae, {"speed": 1.2, "start": 0.0, "kick": 0.30, "heat": 1.04 - 0.5 * RBMHeroFx.ramp(ae, 0.45, 1.0), "erode": RBMHeroFx.ramp(ae, 0.34, 0.95), "light": 0.85, "under": Vector3(0.6, 0.2, 0.05), "flip": true})
	var csim := {"speed": 1.35, "start": 0.05, "kick": 0.42, "light": 0.9, "under": Vector3(0.6, 0.2, 0.05) * exp(-0.9 * maxf(ae, 0.0)), "stretch": Vector2(1.18, 1.0)}
	csim["lit"] = Vector3(1.0, 0.58, 0.20)
	csim["lit_k"] = 0.45 * exp(-1.0 * maxf(ae, 0.0))
	var cb := csim.duplicate()
	cb["erode"] = RBMHeroFx.ramp(ae, 1.15, 2.6)
	cb["heat"] = 1.05 - 0.55 * RBMHeroFx.ramp(ae, 0.8, 1.7)
	show_book(col_b, ground + Vector2(0, -2), 1.62, ae, cb)
	var cf := csim.duplicate()
	cf["erode"] = RBMHeroFx.ramp(ae, 0.55, 1.05)
	cf["heat"] = 1.08 - 0.6 * RBMHeroFx.ramp(ae, 0.4, 0.95)
	show_book(col_f, ground + Vector2(0, 4), 1.62, ae, cf)
	for q in [ring_b, ring_f]:
		show_book(q, ground, 1.55, ae, {"speed": 0.8, "start": 0.05, "erode": RBMHeroFx.ramp(ae, 0.35, 1.3), "light": 0.95, "lit": Vector3(1.0, 0.58, 0.20), "lit_k": 0.9 * exp(-1.8 * maxf(ae, 0.0)), "under": Vector3(0.6, 0.22, 0.06) * exp(-1.4 * maxf(ae, 0.0))})
	if ae >= 0.0:
		debris(rk_front, pf_front, ground, ae, 20, 33, {"speed": 215.0, "up": 520.0, "size": 17.0, "life": 2.3, "trail": 0.34, "shadow": b_back, "glow": 0.5})
		debris(rk_back, pf_back, ground + Vector2(0, -8), ae, 20, 53, {"speed": 250.0, "up": 610.0, "size": 14.0, "life": 2.4, "trail": 0.30, "shadow": b_back, "glow": 0.4})
		drops(liquid, ground + Vector2(0, -8), ae, 64, 61, {"speed": 640.0, "size": 7.0, "life": 1.5, "spread": PI * 0.95, "area": Vector2(56, 16), "floor": ground.y + 60.0})
		flecks(b_add, ground + Vector2(0, -30), ae - 0.05, 0.9, 40, 71, 820.0, HOT, ORANGE, -PI * 0.5, PI * 1.3, 380.0, 1.2)
		lights.append([ground, 40.0, 260.0, Color(1.0, 0.56, 0.2), 1.9 * exp(-2.6 * ae) + 0.75 * exp(-0.55 * ae) * out * (0.94 + 0.06 * sin(t * 17.0))])
		waves.append([ground, 40.0 + 700.0 * (1.0 - exp(-2.6 * ae)), 1.0 * exp(-3.0 * ae)])
		ally_light(0.6 * RBMHeroFx.env(ae, 0.0, 0.05, 0.6, 1.8), ORANGE, 0.0)
	view["shake"] += hit_shake(ae, 22.0, 55.0, 0.9)
	# 覚醒後の姿: 溶岩の色のオーラ・縁の光・灰と火の粉
	if ar >= -0.15:
		view["hero"]["sun_aura"] = RBMHeroFx.ramp(ar, -0.1, 0.5)
		view["hero"]["lit"] = 0.35 + 0.5 * (1.0 - RBMHeroFx.ramp(ar, 0.3, 1.6))
		view["hero"]["lit_col"] = EMBER
	embers(b_front, Rect2(-20, 0, 680, 330), t, 130, 47, -46.0, ASH_COL, RBMHeroFx.env(ar, -0.2, 0.5, 2.0, 2.5), 1.3, 20.0)
	embers(b_add, Rect2(-20, 90, 680, 260), t, 110, 49, 120.0, ORANGE, RBMHeroFx.env(ae, 0.3, 0.6, 2.4, 3.1), 1.3, 18.0)
	set_post({"vig": 0.5 * dark + 0.15, "vig_col": Vector3(.06, .01, .0), "vig_r": .26})
	show_lights(light, lights, waves.slice(-3))
	for b in [b_back, b_add, b_front, b_eye, pf_back, pf_front, rk_back, rk_front, pool, liquid]:
		b.commit()

func show_slab_frame(q: ColorRect, center: Vector2, frame: float, opt: Dictionary) -> void:
	show_slab(q, center, 0.0, opt)
	if q.visible:
		sp(q, {"frame": floorf(frame)})
