extends RBMLavaFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）:
## 熔鉱炉の番人・覚醒前全体「炉門開放」。構え → 炉を抱えて溜める → 腹の炉門を開くと溶岩が噴き出して四人の上空へ集まり、うねる塊になる
## → 塊から一人ずつの上へ溶岩が垂れてちぎれ落ちる（当たり）→ 塊が崩れ落ち、地面で王冠のように跳ね上がって広がる（最後の一撃）→ 冷えていく。
## 溶岩は最後まで1つの液体（何百もの粒が溶け合う）として描く: 噴き出し・塊・しずく・落下・床の広がりが同じ物に見える。

const T := {"charge": 0.30, "release": 1.05, "gather_end": 2.00, "drips": [2.12, 2.30, 2.48, 2.66], "drop": 2.92, "impact": 3.16, "settle": 3.70, "end": 4.80}
const HOT := Color("#ffe08a")
const ORANGE := Color("#f07a20")
const EMBER := Color("#ff9a24")
## 流れの1粒が腹から塊まで飛ぶ秒
const TRAVEL := 0.42
const MASS_N := 58

var light: ColorRect
var pool: RBMFxLiquid
var liquid: RBMFxLiquid
var steam_b: ColorRect
var heart: ColorRect
var crown_b: ColorRect
var crown_f: ColorRect
var crown2: ColorRect
var pf_back: RBMFxSprites
var pf_front: RBMFxSprites
var rk_front: RBMFxSprites
var b_back: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var pops: Array = []
var final_share := 0.45

func duration() -> float:
	return T.end

func impact() -> float:
	return T.impact

func hits() -> Array:
	var out := []
	for i in range(4):
		out.append([float(T.drips[i]) + 0.14, i])
	return out

func stops() -> Array:
	return [[T.impact, 0.12]]

func pose_keys() -> Array:
	return [[0.0, 1], [T.charge, 2], [T.release, 3], [T.settle, 1]]

func _center() -> Vector2:
	var c := Vector2.ZERO
	for i in range(4):
		c += Vector2(targets[i])
	return c * 0.25

func gather_point() -> Vector2:
	return _center() + Vector2(6, -120)

func _build() -> void:
	light = light_quad(back, 130.0, {"wall": 0.5})
	b_back = pixel_batch(back, false)
	pool = RBMFxLiquid.make(back, RBMHeroFx.pal(RBMFxBook.MAGMA), {"shine": 0.4})
	steam_b = book_quad(back, "dust_back", RBMFxBook.FIRE, RBMFxBook.ASH, {"halo": 0.0, "seed": 3.0})
	pf_back = puff_layer(back)
	heart = book_quad(back, "burst_b", RBMFxBook.FIRE, RBMFxBook.ASH, {"seed": 4.0, "halo": .8})
	crown_b = book_quad(back, "splash_a_back", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 1.0, "halo": 0.0, "warp": 0.0, "grain": 0.03})
	crown2 = book_quad(front, "splash_b", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 2.0, "halo": 0.0, "warp": 0.0, "grain": 0.03})
	crown_f = book_quad(front, "splash_a_front", RBMFxBook.MAGMA, RBMFxBook.ASH, {"seed": 1.0, "halo": .5, "warp": 0.0, "grain": 0.03})
	rk_front = rock_layer(front)
	liquid = RBMFxLiquid.make(front, RBMHeroFx.pal(RBMFxBook.MAGMA))
	for i in range(4):
		pops.append(pop_quad(front, i))
	pf_front = puff_layer(front)
	b_add = pixel_batch(front)

## 腹から塊への弧（u: 0〜1）
func arc_at(core: Vector2, g: Vector2, u: float) -> Vector2:
	var ctrl := Vector2((core.x + g.x) * 0.5 + 40.0, minf(core.y, g.y) - 70.0)
	return core.lerp(ctrl, u).lerp(ctrl.lerp(g, u), u)

## 上空の塊の i 番目の粒の、中心からのずれ（うねって回る）
func mass_offset(i: int, t: float) -> Vector2:
	var ring := sqrt((i + 0.5) / MASS_N)
	var spin := (0.9 - 0.7 * ring) * (1.0 if i % 7 != 0 else -0.6)
	var a := i * 2.39996 + t * spin * 1.6 + 0.5 * sin(t * 1.7 + i * 0.7)
	var d := 30.0 * ring * (1.0 + 0.16 * sin(t * 2.3 + i * 1.9) + 0.10 * sin(t * 3.7 + i * 0.6))
	return Vector2(cos(a) * d * 1.45, sin(a) * d * 0.82 + 3.0 * sin(t * 2.0 + cos(a) * 2.0))

func _step(t: float) -> void:
	for b in [b_back, b_add, pf_back, pf_front, rk_front, liquid, pool]:
		b.reset()
	var core := at("center", 3, -14, 8) if t >= T.release else at("center", 2, -14, 8)
	var center := _center()
	var g := gather_point()
	var ch := RBMHeroFx.ramp(t, T.charge, T.release)
	var a := t - T.impact
	var lights := []
	var waves := []
	view["dim"] = 0.3 * ch + 0.25 * RBMHeroFx.env(t, T.release, T.release + 0.3, T.impact, T.settle)
	view["dim_col"] = Color(0.06, 0.02, 0.01)
	# 溜め: 腹の炉が脈打って燃え、火の粉が吸い込まれる
	var pulse := 0.6 + 0.4 * sin(t * 14.0)
	if ch > 0.0 and t < T.release:
		inward(b_add, core, t, 40, 7, 4.0, 74.0, 1.2, HOT, ch, 1.2)
		var k1 := int((t - T.charge) / 0.02)
		for k in range(maxi(0, k1 - 18), k1 + 1):
			var u := (t - (T.charge + k * 0.02)) / 0.32
			book_puff(pf_front, core + Vector2((RBMHeroFx.r(k, 3) - 0.5) * 22.0, (RBMHeroFx.r(k, 4) - 0.5) * 12.0 - u * u * 26.0), (7.0 + 12.0 * ch) * (0.7 + 0.6 * RBMHeroFx.r(k, 5)), u, k, 0.7 + 0.4 * ch)
		lights.append([HOME + Vector2(-14, 2), 44.0, 62.0, EMBER, (0.35 + 0.35 * pulse) * ch])
	view["hero"]["lit"] = 0.35 * ch * (0.8 + 0.2 * pulse) + 0.35 * RBMHeroFx.env(t, T.release, T.release + 0.1, T.gather_end, T.gather_end + 0.3)
	view["hero"]["lit_col"] = EMBER
	# 炉門が開く: 溶岩が噴き出して、弧を描いて上空へ集まる
	var ra := t - T.release
	var s1 := float(T.gather_end) - 0.15
	if ra >= 0.0 and t < s1 + TRAVEL + 0.1:
		var step := 0.0062
		var k2 := int(ra / step)
		for k in range(maxi(0, k2 - int(TRAVEL * 1.15 / step)), k2 + 1):
			var st: float = T.release + k * step
			if st > s1:
				continue
			var gush := 0.62 + 0.38 * sin(st * 23.0) * sin(st * 9.0)
			var u := (t - st) / (TRAVEL * (0.86 + 0.28 * RBMHeroFx.r(k, 13)))
			if u < 0.0 or u > 1.0:
				continue
			var wide := (RBMHeroFx.r(k, 15) - 0.5) * (9.0 + 24.0 * sin(u * PI)) + sin(st * 17.0) * 5.0 * u
			var p := arc_at(core, g, u)
			var q := arc_at(core, g, minf(1.0, u + 0.03))
			var dirv := (q - p)
			p += Vector2(wide * 0.45, wide + 26.0 * u * (1.0 - u) * RBMHeroFx.r(k, 17))
			liquid.add(p, (3.0 + 5.6 * pow(RBMHeroFx.r(k, 11), 1.5)) * gush * (1.25 - 0.35 * u), 0.98 - 0.40 * u, RBMHeroFx.r(k, 19) * (0.3 + 0.6 * u), dirv.limit_length(5.0))
		# 口から噴く火と煙
		for k in range(maxi(0, int(ra / 0.016) - 20), int(ra / 0.016) + 1):
			var tb := k * 0.016
			if T.release + tb > s1:
				continue
			var u2 := (ra - tb) / 0.32
			var p2 := arc_at(core, g, u2 * 0.42) + Vector2((RBMHeroFx.r(k, 21) - 0.5) * 20.0, (RBMHeroFx.r(k, 22) - 0.5) * 18.0 - 10.0 * u2)
			book_puff(pf_back if k % 3 == 0 else pf_front, p2, 14.0 + 26.0 * u2 + 8.0 * RBMHeroFx.r(k, 23), u2, k, 1.05)
		if t < T.gather_end:
			view["shake"] += Vector2(sin(t * 40.0), 0.0) * 1.5
		var flow_k := RBMHeroFx.env(t, T.release, T.release + 0.08, s1, s1 + 0.25)
		lights.append([HOME + Vector2(-24, 4), 50.0, 92.0, EMBER, (0.75 + 0.2 * pulse) * flow_k])
		view["shake"] += hit_shake(ra, 7.0, 60.0, 0.25)
	# 上空の塊
	var grow := RBMHeroFx.ramp(t, T.release + TRAVEL * 0.8, T.gather_end)
	var fall_t := t - T.drop
	if grow > 0.0 and a < 0.05:
		var shown := int(MASS_N * (1.0 - pow(1.0 - grow, 1.6)))
		for i in range(shown):
			var o := mass_offset(i, t)
			var r := (6.6 + 5.0 * RBMHeroFx.r(i, 31)) * minf(1.0, (grow * MASS_N * 1.3 - i) / 9.0)
			var p := g + o
			var v := Vector2.ZERO
			if fall_t > 0.0:
				var delay := clampf((28.0 - o.y) / 56.0, 0.0, 1.0) * 0.075 + 0.02 * RBMHeroFx.r(i, 33)
				var ft := maxf(0.0, fall_t - delay)
				p.y += 0.5 * 6400.0 * ft * ft
				p.x += o.x * ft * 0.6
				v = Vector2(0, minf(6400.0 * ft * 0.014, 20.0))
				if p.y > center.y - 2.0:
					continue
			var hot := 0.62 + 0.38 * sin(t * 2.6 + i * 2.1)
			liquid.add(p, r, lerpf(0.74, 0.40, sqrt((i + 0.5) / MASS_N)) + 0.30 * hot * hot, (0.30 + 0.60 * sin(t * 1.3 + i * 1.7)) * float(fall_t < 0.0), v)
		# 塊の下から滴る細かい粒・火の粉
		if fall_t < 0.0:
			for k in range(10):
				var c := fmod(t * 1.7 + k * 0.37, 1.0)
				liquid.add(g + Vector2((RBMHeroFx.r(k + int(t * 1.7 + k * 0.37) * 11, 41) - 0.5) * 70.0, 20.0 + 150.0 * c * c), 1.9 * grow * (1.0 - c * 0.5), 0.9, 0.0, Vector2(0, 6.0 * c))
			embers(b_add, Rect2(g.x - 50, g.y - 34, 100, 60), t, 22, 43, 40.0, EMBER, grow, 1.2, 8.0)
		var hang := grow * (1.0 if fall_t < 0.0 else 1.0)
		lights.append([center + Vector2(4, 4), maxf(12.0, 118.0 - 118.0 * RBMHeroFx.ramp(fall_t, 0.05, 0.24)), 104.0, EMBER, 1.35 * hang * (0.92 + 0.08 * sin(t * 9.0))])
		for i in range(4):
			view["allies"][i]["lit"] = 0.45 * hang
			view["allies"][i]["lit_col"] = ORANGE
		ellipse_shadow(center + Vector2(4, 6), 60.0 * grow, 0.34 * grow)
	# 一人ずつの上へ垂れてちぎれ落ちる（当たり）
	for i in range(4):
		if not present[i]:
			continue
		var foot: Vector2 = targets[i]
		var chest := target_chest(i)
		var dt := t - float(T.drips[i])
		var top := g + Vector2(clampf(foot.x - g.x, -36.0, 36.0), 21.0)
		if dt >= -0.18 and dt < 0.14:
			var sw := RBMHeroFx.ramp(dt, -0.18, 0.0)
			for k in range(9):
				var u := float(k) / 8.0
				var y := 26.0 * sw * u
				if dt > 0.0:
					var uu := clampf((dt - 0.018 * (1.0 - u)) / 0.14, 0.0, 1.0)
					y = lerpf(26.0 * u, chest.y - top.y, uu * uu * (0.35 + 0.65 * u * u))
					if k == 8:
						y = lerpf(26.0, chest.y - top.y, uu * uu)
				liquid.add(top + Vector2(sin(k * 1.3 + i) * 1.6, y), lerpf(7.0, 3.0, sin(u * PI)) * (0.5 + 0.5 * sw) + (3.2 if k == 8 else 0.0), 0.95, 0.0, Vector2(0, 5.0 if dt > 0.0 else 0.0))
		var ht := dt - 0.14
		if ht >= 0.0 and ht < 0.7:
			for k in range(16):
				var th := -PI * 0.5 + (RBMHeroFx.r(k, 51 + i) - 0.5) * PI * 1.35
				var sp_ := 210.0 * (0.35 + 0.75 * RBMHeroFx.r(k, 53 + i))
				var p := chest + Vector2(0, 4) + Vector2.from_angle(th) * sp_ * ht + Vector2(0, 270.0 * ht * ht)
				if p.y < foot.y + 6.0:
					liquid.add(p, (1.6 + 3.0 * RBMHeroFx.r(k, 55 + i)) * (1.0 - ht / 0.7), 1.0 - ht * 0.9, 0.0, (Vector2.from_angle(th) * sp_ + Vector2(0, 540.0 * ht)) * 0.016)
			flecks(b_add, chest, ht, 0.32, 12, 37 + i, 240.0, HOT, ORANGE, 0.0, TAU, 160.0, 1.1)
			lights.append([foot, 22.0, 44.0, EMBER, 0.9 * exp(-7.0 * ht)])
			view["shake"] += hit_shake(ht, 4.5, 70.0, 0.2)
		show_pop(pops[i], chest + Vector2(0, 2), 0.40, ht)
		# 足元に残る小さな溶岩
		if ht >= 0.0 and a < 0.0:
			for k in range(5):
				var th2 := k * 1.257 + i
				var d := 11.0 * RBMHeroFx.burst(ht, 7.0) * (0.5 + 0.6 * RBMHeroFx.r(k, 61 + i))
				pool.add(foot + Vector2(cos(th2) * d * 1.5, 2.0 + sin(th2) * d * 0.4), 5.0, 0.85 - 0.5 * minf(1.0, ht), 0.3 + ht, Vector2.ZERO, 0.42)
	var evs := []
	for i in range(4):
		evs.append([float(T.drips[i]) + 0.14, i])
	ally_hits(t, evs, 0.8)
	# 崩れ落ちた塊が地面で王冠のように跳ね上がり、床を広がって、冷えて固まる
	for i in range(4):
		if not present[i]:
			pops[i].visible = false
	for q in [crown_b, crown_f]:
		show_book(q, center + Vector2(4, 10), 1.62, a, {"speed": 0.95, "start": 0.07, "kick": 0.08, "heat": 1.06 - 0.75 * RBMHeroFx.ramp(a, 0.5, 1.0), "light": 0.55, "erode": RBMHeroFx.ramp(a, 0.7, 1.15), "stretch": Vector2(1.12, 1.0)})
	show_book(crown2, center + Vector2(-18, 14), 1.15, a - 0.03, {"speed": 0.95, "start": 0.05, "heat": 1.04 - 0.75 * RBMHeroFx.ramp(a, 0.45, 0.9), "light": 0.55, "erode": RBMHeroFx.ramp(a, 0.6, 1.0), "flip": true, "stretch": Vector2(1.5, 0.8)})
	show_book(heart, center + Vector2(4, 4), 1.12, a, {"speed": 1.1, "start": 0.07, "kick": 0.1, "heat": 1.0 - 0.65 * RBMHeroFx.ramp(a, 0.3, 0.9), "erode": RBMHeroFx.ramp(a, 0.45, 1.2), "stretch": Vector2(1.5, 0.95), "light": 0.85, "under": Vector3(0.5, 0.16, 0.04) * exp(-2.2 * maxf(a, 0.0))})
	for q in [steam_b]:
		show_book(q, center + Vector2(4, 4), 1.55, a - 0.02, {"speed": 0.8, "start": 0.04, "erode": RBMHeroFx.ramp(a, 0.3, 1.1), "light": 0.9, "lit": Vector3(1.0, 0.58, 0.20), "lit_k": 0.8 * exp(-2.0 * maxf(a, 0.0)), "under": Vector3(0.6, 0.22, 0.06) * exp(-1.6 * maxf(a, 0.0))})
	if a >= 0.0:
		var cool := RBMHeroFx.ramp(a, 0.15, 1.25)
		var out := 1.0 - RBMHeroFx.ramp(t, T.end - 0.45, T.end - 0.05)
		for k in range(104):
			var ring := sqrt((k + 0.5) / 104.0)
			var th3 := k * 2.39996
			var reach := 92.0 * ring * RBMHeroFx.burst(a, 6.5) * (1.0 + 0.16 * sin(th3 * 3.0 + 1.0) + 0.10 * sin(th3 * 5.0))
			var p3 := center + Vector2(4.0 + cos(th3) * reach * 1.35, 8.0 + sin(th3) * reach * 0.40)
			pool.add(p3, (9.6 + 2.6 * RBMHeroFx.r(k, 65) + 3.6 * ring) * out * (0.75 + 0.25 * RBMHeroFx.burst(a, 8.0)), lerpf(1.0, 0.10 + 0.55 * pow(RBMHeroFx.r(k, 66), 2.0), cool), lerpf(0.0, 0.3 + 0.6 * RBMHeroFx.r(k, 67), minf(1.0, cool * 1.4)), Vector2.ZERO, 0.42)
		drops(liquid, center + Vector2(2, -4), a, 46, 71, {"speed": 460.0, "size": 5.8, "life": 1.2, "spread": PI * 1.05, "area": Vector2(60, 14), "grav": 660.0, "floor": center.y + 40.0})
		debris(rk_front, pf_front, center, a, 12, 41, {"speed": 170.0, "up": 330.0, "size": 9.0, "life": 1.3, "trail": 0.2, "shadow": b_back})
		lights.append([center, 24.0, 165.0, Color(1.0, 0.55, 0.2), 1.9 * exp(-4.0 * a) + 0.5 * exp(-1.1 * a) * out])
		waves.append([center, 40.0 + 620.0 * (1.0 - exp(-3.2 * a)), 0.95 * exp(-4.2 * a)])
		ally_light(RBMHeroFx.env(a, 0.0, 0.05, 0.35, 0.9), ORANGE, 0.0)
		for i in range(4):
			view["allies"][i]["force"] = maxf(float(view["allies"][i].get("force", 0.0)), RBMHeroFx.env(a, 0.0, 0.05, 0.15, 0.55) * 1.1)
		view["hero"]["lit"] = maxf(float(view["hero"]["lit"]), 0.6 * RBMHeroFx.env(a, 0.0, 0.03, 0.25, 0.9))
		# 冷えていく床から上がる湯気と火の粉
		for k in range(26):
			var tb2 := 0.35 + k * 0.045
			var u5 := (a - tb2) / 0.75
			var x := (RBMHeroFx.r(k, 81) - 0.5) * 230.0
			book_puff(pf_back if k % 2 == 0 else pf_front, center + Vector2(x, 8.0 + (RBMHeroFx.r(k, 82) - 0.5) * 50.0 - 46.0 * u5), 20.0 + 22.0 * u5, 0.35 + 0.65 * u5 if u5 >= 0.0 else -1.0, k, 0.25, 0.75, out)
		embers(b_add, Rect2(center.x - 150, center.y - 90, 300, 110), t, 60, 45, 60.0, ORANGE, RBMHeroFx.env(a, .1, .4, 1.0, 1.5), 1.2, 12.0)
	view["shake"] += hit_shake(a, 20.0, 60.0, 0.6)
	show_lights(light, lights, waves)
	for b in [b_back, b_add, pf_back, pf_front, rk_front, liquid, pool]:
		b.commit()

func ellipse_shadow(c: Vector2, r: float, alpha: float) -> void:
	disc(b_back, c, r, Color(0.04, 0.02, 0.02, alpha), 0.24)
