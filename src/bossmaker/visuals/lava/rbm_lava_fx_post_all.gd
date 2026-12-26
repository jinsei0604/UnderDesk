extends RBMLavaFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）:
## 噴界炉の巨神・覚醒後全体「噴界の大火砕流」。炉を抱えて溜める → 炉を開くと熱の波が床を走り、四人の足元が下から赤く光る
## → 四人の下の床が割れて浮き上がり、溶岩がのぞく → 一人ずつの足元から炎が噴く（当たり）
## → 床を吹き飛ばす大噴火が四人を突き抜けて天へ（最後の一撃）→ 噴煙が崩れ、火砕流になって左右へなだれ落ちる → 灰が降り、火口が冷えていく。

const T := {"charge": 0.35, "open_furnace": 1.20, "glow": 1.30, "open": 1.80, "jets": [2.10, 2.26, 2.42, 2.58], "erupt": 2.95, "surge": 3.45, "settle": 4.20, "end": 6.30}
const HOT := Color("#ffe08a")
const ORANGE := Color("#f07a20")
const EMBER := Color("#ff9a24")
const ASH_COL := Color(0.62, 0.57, 0.54)
## 床が割れていく段（時刻と、割れる床の本の何コマ目か）
const CRACKS := [[1.80, 1], [1.90, 2], [2.10, 3], [2.26, 4], [2.42, 5], [2.58, 6], [2.78, 7]]

var light: ColorRect
var slab: ColorRect
var pool: RBMFxLiquid
var liquid: RBMFxLiquid
var jets_b: Array = []
var jets_f: Array = []
var boom_b: ColorRect
var boom_f: ColorRect
var col_b: ColorRect
var col_f: ColorRect
var surge_l: ColorRect
var surge_r: ColorRect
var pf_back: RBMFxSprites
var pf_front: RBMFxSprites
var rk_back: RBMFxSprites
var rk_front: RBMFxSprites
var b_back: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var final_share := 0.4

func duration() -> float:
	return T.end

func impact() -> float:
	return T.erupt

func hits() -> Array:
	var out := []
	for i in range(4):
		out.append([float(T.jets[i]), i])
	return out

func stops() -> Array:
	return [[T.erupt, 0.14]]

func pose_keys() -> Array:
	return [[0.0, 1], [T.charge, 2], [T.open_furnace, 3], [T.settle, 4]]

func _center() -> Vector2:
	var c := Vector2.ZERO
	for i in range(4):
		c += Vector2(targets[i])
	return c * 0.25

func _build() -> void:
	light = light_quad(back, 130.0, {"wall": 0.5})
	slab = slab_quad(back, "slab_up")
	b_back = pixel_batch(back, false)
	pool = RBMFxLiquid.make(back, RBMHeroFx.pal(RBMFxBook.MAGMA), {"shine": 0.5, "glow": 0.9})
	surge_r = book_quad(back, "surge", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 2.0, "halo": .5})
	surge_l = book_quad(back, "surge", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 5.0, "halo": .5})
	pf_back = puff_layer(back)
	boom_b = book_quad(back, "burst_a", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 4.0, "halo": .9})
	col_b = book_quad(back, "column_back", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 1.0, "halo": .6})
	rk_back = rock_layer(back)
	for i in range(4):
		jets_b.append(book_quad(back, "column_back", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 11.0 + i, "halo": .5}))
		jets_f.append(book_quad(front, "column_front", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 11.0 + i, "halo": 0.0}))
	col_f = book_quad(front, "column_front", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 1.0, "halo": 0.0})
	boom_f = book_quad(front, "splash_b_front", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 6.0, "halo": .3, "warp": 0.0, "grain": 0.03})
	liquid = RBMFxLiquid.make(front, RBMHeroFx.pal(RBMFxBook.MAGMA))
	pf_front = puff_layer(front)
	rk_front = rock_layer(front)
	b_front = pixel_batch(front, false)
	b_add = pixel_batch(front)

func _step(t: float) -> void:
	for b in [b_back, b_add, b_front, pf_back, pf_front, rk_back, rk_front, pool, liquid]:
		b.reset()
	var center := _center()
	var ground := center + Vector2(0, 6)
	var core := at("mark", 3) if t >= T.open_furnace else at("center", 2, -14, 8)
	var ch := RBMHeroFx.ramp(t, T.charge, T.open_furnace)
	var ae := t - T.erupt
	var as_ := t - T.surge
	var cool := RBMHeroFx.ramp(ae, 1.0, 3.0)
	var out := 1.0 - RBMHeroFx.ramp(t, T.end - 0.5, T.end)
	var lights := []
	var waves := []
	view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [float(T.charge) + 0.3, 0.45], [T.open, 0.58], [T.erupt, 0.64], [float(T.erupt) + 0.08, 0.25], [T.surge, 0.42], [T.end, 0.15]])
	view["dim_col"] = Color(0.06, 0.015, 0.0)
	# 溜め: オーラが燃え上がり、炉が唸る
	view["hero"]["sun_aura"] = 1.0 + 0.9 * ch * (1.0 - RBMHeroFx.ramp(t, T.open_furnace, float(T.open_furnace) + 0.5))
	view["hero"]["lit"] = 0.3 + 0.45 * ch * (1.0 - RBMHeroFx.ramp(t, T.open_furnace, float(T.open_furnace) + 0.4))
	view["hero"]["lit_col"] = EMBER
	var furnace := ch * (1.0 - RBMHeroFx.ramp(ae, 0.0, 0.3))
	if furnace > 0.0:
		var k0 := int(t / 0.02)
		for k in range(maxi(0, k0 - 17), k0 + 1):
			var u := (t - k * 0.02) / 0.32
			book_puff(pf_front, core + Vector2((RBMHeroFx.r(k, 3) - 0.5) * 20.0, 4.0 + (RBMHeroFx.r(k, 4) - 0.5) * 10.0 - u * u * 22.0), (8.0 + 13.0 * ch) * (0.7 + 0.5 * RBMHeroFx.r(k, 5)) * furnace, u, k, 0.75 + 0.4 * ch, 0.5)
		lights.append([HOME + Vector2(-16, 4), 44.0, 84.0, EMBER, (0.65 + 0.2 * sin(t * 23.0)) * furnace])
	inward(b_add, core, t, 60, 3, 6.0, 140.0, 1.6, HOT, ch * (1.0 - RBMHeroFx.ramp(t, T.open_furnace, float(T.open_furnace) + 0.1)), 1.3)
	view["shake"] += Vector2(sin(t * 29.0), cos(t * 21.0) * 0.6) * (1.0 * ch * (1.0 - RBMHeroFx.ramp(t, T.open_furnace, float(T.open_furnace) + 0.2)) + 1.6 * RBMHeroFx.env(t, T.open, float(T.open) + 0.3, T.erupt, float(T.erupt) + 0.05))
	# 炉を開く: 熱の波が床を走って四人の足元へ
	var of := t - T.open_furnace
	if of >= 0.0 and of < 0.7:
		var run := RBMHeroFx.ramp(of, 0.0, 0.38)
		var head := (HOME + Vector2(-20, 4)).lerp(ground, run)
		lights.append([head, 14.0, 74.0, EMBER, 1.5 * (1.0 - RBMHeroFx.ramp(of, 0.4, 0.7))])
		waves.append([HOME + Vector2(-20, 4), 20.0 + 330.0 * run, 0.9 * (1.0 - RBMHeroFx.ramp(of, 0.3, 0.6))])
		for k in range(34):
			var tb := k * 0.011
			var u2 := (of - tb) / 0.34
			var pp := (HOME + Vector2(-20, 4)).lerp(ground, minf(1.0, tb / 0.38)) + Vector2((RBMHeroFx.r(k, 7) - 0.5) * 16.0, (RBMHeroFx.r(k, 8) - 0.5) * 20.0 - 18.0 * u2)
			book_puff(pf_front if k % 2 == 0 else pf_back, pp, 13.0 + 12.0 * u2 + 6.0 * RBMHeroFx.r(k, 9), u2, k, 1.0)
		view["shake"] += hit_shake(of, 8.0, 70.0, 0.3)
	# 足元が下から赤く光る → 床が割れて浮き上がる
	var glow_k := RBMHeroFx.ramp(t, T.glow, float(T.glow) + 0.4)
	var frame := 0.0 if glow_k > 0.0 else -1.0
	var since := 9.0
	for c in CRACKS:
		if t >= float(c[0]):
			frame = float(c[1])
			since = t - float(c[0])
	if ae >= 0.0:
		frame = minf(7.0 + ae * 30.0, 29.0)
	var press := RBMHeroFx.ramp(t, T.open, T.erupt)
	if frame >= 0.0:
		show_slab(slab, ground, 0.0, {"fade": minf(out, 1.0 if t >= T.open else 0.0), "heat": 1.0 - 0.6 * cool, "lit": Color(1.0, 0.45, 0.14) * (0.5 + 0.8 * press if ae < 0.0 else 0.9 * exp(-1.4 * ae) + 0.2)})
		if slab.visible:
			sp(slab, {"frame": floorf(frame)})
		if ae < 0.0:
			lights.append([ground, 9.0, 80.0 + 60.0 * press, ORANGE, (0.75 + 0.25 * sin(t * 13.0)) * glow_k + 1.3 * press])
			if t >= T.open:
				debris(rk_back if int(frame) % 2 == 0 else rk_front, null, ground, since, 12 + int(frame), 40 + int(frame) * 7, {"speed": 130.0, "up": 170.0 + 20.0 * frame, "size": 8.0, "life": 0.8, "hot": 0.9, "shadow": b_back})
	for c in CRACKS:
		view["shake"] += hit_shake(t - float(c[0]), 4.0, 60.0, 0.16)
	# 割れ目の奥の溶岩
	var well := RBMHeroFx.ramp(t, float(T.open) + 0.1, T.erupt)
	if well > 0.0:
		for i in range(44):
			var ring := sqrt((i + 0.5) / 44.0)
			var th := i * 2.39996 + t * (1.4 - ring)
			var d := 56.0 * ring * (0.5 + 0.5 * well)
			pool.add(ground + Vector2(cos(th) * d * 1.25, sin(th) * d * 0.36 + 3.0 - 8.0 * press * (1.0 - ring) * float(ae < 0.0)), (6.0 + 5.0 * well) * (0.8 + 0.4 * RBMHeroFx.r(i, 7)) * out, clampf((1.0 - 0.65 * cool) * (0.74 + 0.26 * sin(t * 3.0 + i)), 0.0, 1.0), 0.3 + 0.4 * sin(t * 1.6 + i * 1.3) + 0.3 * cool, Vector2.ZERO, 0.45)
	# 一人ずつの足元から炎が噴く（当たり）
	for i in range(4):
		var jt := t - float(T.jets[i])
		var foot: Vector2 = targets[i]
		if not present[i] or jt < 0.0 or ae > 0.2:
			jets_b[i].visible = false
			jets_f[i].visible = false
			continue
		var o := {"speed": 2.0, "start": 0.05, "kick": 0.36, "heat": 1.05 - 0.6 * RBMHeroFx.ramp(jt, 0.25, 0.6), "light": 0.85, "flip": i % 2 == 1, "stretch": Vector2(0.80, 1.0)}
		o["erode"] = RBMHeroFx.ramp(jt, 0.26, 0.72)
		show_book(jets_b[i], foot + Vector2(0, 0), 0.72, jt, o)
		var o2 := o.duplicate()
		o2["erode"] = RBMHeroFx.ramp(jt, 0.12, 0.45)
		show_book(jets_f[i], foot + Vector2(0, 5), 0.62, jt, o2)
		drops(liquid, foot + Vector2(0, -6), jt, 16, 31 + i * 9, {"speed": 260.0, "size": 4.0, "life": 0.7, "spread": PI * 0.9, "area": Vector2(10, 4), "floor": foot.y + 10.0})
		lights.append([foot, 26.0, 52.0, EMBER, 1.1 * exp(-5.0 * jt)])
		view["shake"] += hit_shake(jt, 5.0, 70.0, 0.22)
	ally_hits(t, hits(), 0.9)
	if t >= T.open and ae < 0.0:
		inward(b_add, ground + Vector2(0, -20), t, 60, 41, 8.0, 200.0, 1.8, HOT, RBMHeroFx.ramp(t, float(T.jets[3]), T.erupt), 1.4)
	# 大噴火: 床を吹き飛ばして四人を突き抜け、天へ
	show_book(boom_b, ground + Vector2(0, 4), 1.95, ae, {"speed": 1.1, "start": 0.10, "kick": 0.14, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(ae, 0.4, 1.0), "erode": RBMHeroFx.ramp(ae, 0.5, 1.3), "light": 0.88, "under": Vector3(0.6, 0.2, 0.05) * exp(-1.6 * maxf(ae, 0.0))})
	show_book(boom_f, ground + Vector2(0, 6), 1.35, ae, {"speed": 1.05, "start": 0.05, "heat": 1.06 - 0.75 * RBMHeroFx.ramp(ae, 0.45, 0.9), "light": 0.55, "erode": RBMHeroFx.ramp(ae, 0.6, 1.0)})
	var csim := {"speed": 1.35, "start": 0.08, "kick": 0.42, "light": 0.9, "lit": Vector3(1.0, 0.58, 0.20), "lit_k": 0.45 * exp(-1.0 * maxf(ae, 0.0)), "under": Vector3(0.6, 0.2, 0.05) * exp(-0.8 * maxf(ae, 0.0)), "stretch": Vector2(1.15, 1.0)}
	var cb := csim.duplicate()
	cb["erode"] = RBMHeroFx.ramp(ae, 1.0, 2.5)
	cb["heat"] = 1.05 - 0.55 * RBMHeroFx.ramp(ae, 0.8, 1.6)
	show_book(col_b, ground + Vector2(0, -2), 1.62, ae, cb)
	var cf := csim.duplicate()
	cf["erode"] = RBMHeroFx.ramp(ae, 0.42, 1.0)
	cf["heat"] = 1.08 - 0.6 * RBMHeroFx.ramp(ae, 0.35, 0.9)
	show_book(col_f, ground + Vector2(0, 6), 1.55, ae, cf)
	if ae >= 0.0:
		debris(rk_front, pf_front, ground, ae, 18, 63, {"speed": 230.0, "up": 520.0, "size": 16.0, "life": 2.2, "trail": 0.34, "shadow": b_back, "glow": 0.5})
		debris(rk_back, pf_back, ground + Vector2(0, -8), ae, 18, 83, {"speed": 260.0, "up": 610.0, "size": 13.0, "life": 2.3, "trail": 0.30, "shadow": b_back, "glow": 0.4})
		drops(liquid, ground + Vector2(0, -8), ae, 60, 61, {"speed": 640.0, "size": 7.0, "life": 1.5, "spread": PI * 0.95, "area": Vector2(56, 16), "floor": ground.y + 60.0})
		ally_light(RBMHeroFx.env(ae, 0.0, 0.05, 0.4, 1.4), ORANGE, 0.0)
		for i in range(4):
			view["allies"][i]["force"] = maxf(float(view["allies"][i].get("force", 0.0)), RBMHeroFx.env(ae, 0.0, 0.05, 0.25, 0.7) * 1.4)
		lights.append([ground, 40.0, 250.0, Color(1.0, 0.56, 0.2), 2.0 * exp(-2.6 * ae) + 0.7 * exp(-0.7 * ae) * out * (0.94 + 0.06 * sin(t * 17.0))])
		waves.append([ground, 40.0 + 720.0 * (1.0 - exp(-2.6 * ae)), 1.0 * exp(-3.0 * ae)])
		view["hero"]["lit"] = maxf(float(view["hero"]["lit"]), 0.8 * RBMHeroFx.env(ae, 0.0, 0.03, 0.4, 1.4))
	view["shake"] += hit_shake(ae, 22.0, 55.0, 0.8)
	# 火砕流: 噴煙が崩れて、灰と炎の壁が床を左右へなだれ落ちる
	var so := {"sim": 0.10 + 1.02 * (1.0 - exp(-1.75 * maxf(as_, 0.0))), "heat": 1.08 - 0.6 * RBMHeroFx.ramp(as_, 0.7, 1.4), "erode": RBMHeroFx.ramp(as_, 0.85, 1.9), "light": 0.88, "lit": Vector3(1.0, 0.58, 0.20), "lit_k": 0.4 * exp(-1.2 * maxf(as_, 0.0)), "under": Vector3(0.55, 0.18, 0.04) * exp(-0.9 * maxf(as_, 0.0))}
	show_book(surge_l, ground + Vector2(26, 26), 1.12, as_, so)
	var so2 := so.duplicate()
	so2["flip"] = true
	show_book(surge_r, ground + Vector2(-20, 10), 1.28, as_ - 0.03, so2)
	if as_ >= 0.0:
		view["shake"] += Vector2(sin(t * 41.0), cos(t * 33.0) * 0.5) * 3.0 * (1.0 - RBMHeroFx.ramp(as_, 0.0, 1.0))
		for k in range(40):
			var side := -1.0 if k % 2 == 0 else 1.0
			var tb := k * 0.016
			var u3 := (as_ - tb) / 0.6
			var x := side * (30.0 + 330.0 * (1.0 - exp(-2.6 * tb)))
			book_puff(pf_front, ground + Vector2(x, 26.0 + RBMHeroFx.r(k, 91) * 20.0 - 20.0 * u3), 20.0 + 26.0 * u3, u3, k, 1.1, 0.8)
	embers(b_front, Rect2(-20, 0, 680, 330), t, 140, 47, -46.0, ASH_COL, RBMHeroFx.env(as_, 0.3, 0.9, 2.2, 2.8), 1.3, 20.0)
	embers(b_add, Rect2(-20, 90, 680, 260), t, 110, 49, 120.0, ORANGE, RBMHeroFx.env(ae, 0.3, 0.6, 2.2, 2.8), 1.3, 18.0)
	set_post({"vig": 0.45 * ch * (1.0 - RBMHeroFx.ramp(ae, 0.0, 0.5)) + 0.1, "vig_col": Vector3(.06, .01, .0), "vig_r": .26})
	show_lights(light, lights.slice(-6), waves.slice(-3))
	for b in [b_back, b_add, b_front, pf_back, pf_front, rk_back, rk_front, pool, liquid]:
		b.commit()
