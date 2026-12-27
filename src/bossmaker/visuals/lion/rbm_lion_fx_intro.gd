extends RBMLionFxBase
## 金環の聖獣の登場（流れ・時刻は 2026-11-13 ユーザーの案のまま。2026-12-27 エフェクトを作り直し）:
## 戦場が少し暗くなり、金の剣が空から次々と草原に突き刺さる（刺さるたびに土と草が跳ね、足元の金の輪が8分の1ずつ描かれていく）
## → 8本目で輪が閉じて光る → 光の柱の中に巨大な剣が現れ、一気に突き刺さる（地面が割れてめくれる・ヒットストップ）
## → 金の炎と土煙の大爆発（剣はすべて光になって砕ける）→ 炎の中から聖獣が現れて咆哮（草がちぎれて飛び、味方が押される）→ 立ち姿。
## 時刻は登場の再生の秒（rbm_intro_player.gd の age。0.30秒から始まる）。本体の絵は pre_all（3＝咆哮）と立ち姿（0）。
const Kit = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_stage_fx.gd")

const T := {"dim": 0.36, "swords": [0.78, 0.98, 1.15, 1.30, 1.43, 1.55, 1.65, 1.74], "giant_in": 1.98, "giant_fall": 2.40, "giant_hit": 2.56, "burst": 2.62,
	"reveal": 2.80, "roar": 3.05, "stance": 3.80, "end": 5.0}
## 剣が刺さる場所（足元からの論理ドット）と傾き（ラジアン）。円陣になるように前後左右へ散らす
const SPOTS := [[Vector2(-54, 6), -0.18], [Vector2(50, -8), 0.20], [Vector2(-22, 18), -0.08], [Vector2(70, 12), 0.26], [Vector2(-70, -10), -0.24], [Vector2(26, 20), 0.10], [Vector2(-40, -18), -0.14], [Vector2(36, -20), 0.16]]
const GOLD := Color("#ffd27a")
const HOT := Color("#fff1c8")
const AMBER := Color("#ff9f29")
const GRASS := [Color("#1f3d2a"), Color("#3f7044"), Color("#86b064")]
const RING := Vector2(88, 27)

var k: RBMHeroFxBase
var light: ColorRect
var b_floor: RBMHeroFxBatch
var b_beam: RBMHeroFxBatch
var b_back: RBMHeroFxBatch
var b_glow: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var kit := {}
var pops: Array = []
var pillar_q: ColorRect
var pf_b: RBMFxSprites
var pf_f: RBMFxSprites
var rk: RBMFxSprites

func duration() -> float:
	return T.end

## 巨大な剣が刺さった瞬間に止める
func stops() -> Array:
	return [[T.giant_hit, 0.10]]

func pose_keys() -> Array:
	return [[0.0, 3], [T.stance, 0]]

func _build() -> void:
	k = Kit.new()
	add_child(k)
	k.back = back
	k.front = front
	k.stage_bg()
	light = k.light_quad(back, 145.0, {"wall": 0.40})
	b_floor = pixel_batch(back)
	var warm := Vector3(1.0, 0.72, 0.30)
	kit = {"flip": true, "lit": warm, "slab": k.slab_quad(back, "slab_slam", RBMFxBook.SOLAR, RBMFxBook.MEADOW)}
	kit["db"] = book_quad(back, "dust_back", RBMFxBook.SOLAR, RBMFxBook.MEADOW, {"halo": 0.0, "seed": 8.0})
	pf_b = puff_layer(back, RBMFxBook.SOLAR, RBMFxBook.MEADOW)
	b_beam = batch(back)
	b_back = batch(back, false)
	b_glow = batch(back)
	pillar_q = book_quad(back, "column_back", RBMFxBook.SOLAR, RBMFxBook.SOLAR_HAZE, {"seed": 4.0, "halo": 0.7, "halo_col": warm})
	for i in range(4):
		pops.append(book_quad(back, "air_a" if i % 2 == 0 else "air_b", RBMFxBook.SOLAR, RBMFxBook.SOLAR_HAZE, {"seed": 3.0 + i * 1.9, "halo": 0.5, "halo_col": warm}))
	kit["main"] = book_quad(back, "burst_b", RBMFxBook.SOLAR, RBMFxBook.SOLAR_HAZE, {"seed": 6.0, "halo": 0.9, "halo_col": warm})
	kit["df"] = book_quad(front, "dust_front", RBMFxBook.SOLAR, RBMFxBook.MEADOW, {"halo": 0.0, "seed": 10.0})
	pf_f = puff_layer(front, RBMFxBook.SOLAR, RBMFxBook.MEADOW)
	rk = rock_layer(front, RBMFxBook.MEADOW, RBMFxBook.SOLAR)
	b_front = pixel_batch(front, false)
	b_add = pixel_batch(front)

## 本体が見えるか（爆発の中から現れる）
func body_alpha(t: float) -> float:
	return RBMHeroFx.ramp(t, T.reveal - 0.1, T.reveal + 0.1)

## 剣（tip が地面に刺さった先端、向きは ang、長さ length、幅 wide）。金色のオーラを周りに（描き方は RBMLionFxBase.draw_sword）。
func sword(tip: Vector2, ang: float, length: float, wide: float, aura: float, alpha: float = 1.0) -> void:
	draw_sword(b_back, b_glow, tip, ang, length, wide, aura, alpha)

func _on_ring(c: Vector2, th: float, r: float) -> Vector2:
	return c + Vector2(cos(th) * RING.x, sin(th) * RING.y) * r

## 足元の金の輪: 剣が刺さるたびに、その剣から8分の1ずつ弧が伸びる。8本そろうと閉じて光る
func _draw_ring(c: Vector2, t: float, power: float) -> void:
	if power <= 0.01:
		return
	var closed := RBMHeroFx.ramp(t, float(T.swords[7]) + 0.2, float(T.swords[7]) + 0.3)
	var pulse := closed * (0.25 + 0.75 * exp(-5.0 * maxf(0.0, t - float(T.swords[7]) - 0.25)))
	var charge := RBMHeroFx.ramp(t, T.giant_in, T.giant_fall)
	var turn := 0.35 * t
	for i in range(8):
		var s := t - float(T.swords[i])
		if s <= 0.0:
			continue
		var grow := 1.0 - pow(1.0 - clampf(s / 0.26, 0.0, 1.0), 2.0)
		var spot: Vector2 = SPOTS[i][0]
		var th0 := atan2(spot.y / RING.y, spot.x / RING.x)
		var hot := exp(-6.0 * s)
		var a := power * (0.42 + 0.58 * hot + 0.5 * pulse + 0.25 * charge)
		var col := GOLD.lerp(HOT, clampf(hot + pulse, 0.0, 1.0))
		var n := 12
		for side in [-1.0, 1.0]:
			for j in range(n):
				var u0 := float(j) / n
				var u1 := float(j + 1) / n
				if u0 > grow:
					break
				var t0: float = th0 + float(side) * u0 * PI / 8.0
				var t1: float = th0 + float(side) * minf(u1, grow) * PI / 8.0
				b_floor.line(_on_ring(c, t0, 1.0), _on_ring(c, t1, 1.0), 1.6, Color(col, a), Color(col, a))
				b_floor.line(_on_ring(c, t0, 0.76), _on_ring(c, t1, 0.76), 1.0, Color(col, a * 0.7), Color(col, a * 0.7))
				b_floor.line(_on_ring(c, t0, 1.06), _on_ring(c, t1, 1.06), 3.0, Color(AMBER, a * 0.16), Color(AMBER, a * 0.16))
		# 2つの輪の間の目盛りと、ひし形の印
		for j in range(3):
			var th: float = th0 + (float(j) - 1.0) * PI / 14.0
			b_floor.line(_on_ring(c, th, 0.80), _on_ring(c, th, 0.95), 1.0, Color(col, a * 0.8 * grow), Color(col, a * 0.8 * grow))
		var m := _on_ring(c, th0 + turn, 0.55)
		var ds := 3.2 * grow
		var dc := Color(col, a * 0.85)
		b_floor.tri(m + Vector2(-ds * 1.5, 0), m + Vector2(0, -ds * 0.6), m + Vector2(0, ds * 0.6), dc, dc, dc)
		b_floor.tri(m + Vector2(ds * 1.5, 0), m + Vector2(0, -ds * 0.6), m + Vector2(0, ds * 0.6), dc, dc, dc)

## 剣が1本刺さった時の土と草
func _sword_hit(i: int, tip: Vector2, s: float) -> void:
	if s < 0.0 or s > 0.9:
		return
	for j in range(7):
		var u := (s - 0.03 * RBMHeroFx.r(j, 40 + i)) / (0.40 + 0.24 * RBMHeroFx.r(j, 50 + i))
		if u <= 0.0 or u >= 1.0:
			continue
		var side := RBMHeroFx.r(j, 60 + i) * 2.0 - 1.0
		var at_ := tip + Vector2(side * (5.0 + 22.0 * (1.0 - pow(1.0 - u, 2.0))), 1.0 - 9.0 * u * RBMHeroFx.r(j, 70 + i))
		book_puff(pf_f if j % 2 == 0 else pf_b, at_, 20.0 * (0.5 + 0.7 * sqrt(u)), 0.10 + 0.86 * u, i * 7 + j, 0.0, 0.86, 1.0)
	k.leaves(b_front, s, 6, 90 + i, Rect2(tip + Vector2(-8, -4), Vector2(16, 6)), Vector2(-46 if i % 2 == 0 else 46, -52), 0.62, GRASS, 2.6, 5.0)
	flecks(b_add, tip, s, 0.38, 12, 11 + i, 190.0, HOT, AMBER, -PI * 0.5, PI * 0.9, 300.0, 1.2)
	k.twinkle(b_add, tip + Vector2(0, -2), 15.0 * exp(-13.0 * s), HOT)
	k.lamp(tip, 14.0, 70.0, Color(1.0, 0.78, 0.40), 0.34 * exp(-8.0 * s))

func _step(t: float) -> void:
	for b in [b_floor, b_beam, b_back, b_glow, b_front, b_add, pf_b, pf_f, rk]:
		b.reset()
	k.lights = []
	k.waves = []
	k.view = view
	var a := t - T.giant_hit
	var ab := t - T.burst
	var ground := HOME + Vector2(0, 2)
	var gone := RBMHeroFx.ramp(a, 0.04, 0.16)
	var set_ := 0.0
	for at_t in T.swords:
		set_ += RBMHeroFx.ramp(t, float(at_t), float(at_t) + 0.08) / float(T.swords.size())
	var charge := RBMHeroFx.ramp(t, T.giant_in, T.giant_fall)
	# 戦場が少し暗くなる（剣の光が映えるように）。爆発で明るくなって戻る
	view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [T.dim, 0.0], [T.dim + 0.4, 0.42], [T.giant_hit, 0.55], [T.giant_hit + 0.3, 0.2], [T.stance, 0.0]])
	view["dim_col"] = Color(0.02, 0.02, 0.05)
	_draw_ring(ground, t, 1.0 - gone)
	k.lamp(ground, 22.0, 130.0, Color(1.0, 0.76, 0.36), (0.16 * set_ + 0.16 * charge) * (1.0 - gone))
	k.motes(b_add, Rect2(ground.x - 84, ground.y - 96, 168, 110), -t * 1.6, 44, 31, Color(GOLD, 0.85 * set_ * (1.0 - gone)), 0.30)
	# 剣が次々と空から突き刺さる（刺さった後は残る。巨大な剣の一撃で光になって砕ける）
	for i in range(T.swords.size()):
		var at_t := float(T.swords[i])
		var spot: Vector2 = SPOTS[i][0]
		var ang := float(SPOTS[i][1])
		var tip := ground + spot
		var up := Vector2(sin(ang), -cos(ang))
		var fall := 0.16
		if t < at_t - fall:
			continue
		var u := RBMHeroFx.ramp(t, at_t - fall, at_t)
		var pos := tip + up * 260.0 * (1.0 - u * u)
		var s := t - at_t
		# 刺さった勢いで少しだけ震える
		if s >= 0.0 and s < 0.16:
			pos += up.orthogonal() * sin(s * 95.0) * 1.4 * (1.0 - s / 0.16)
		if s >= 0.0:
			b_back.quad(tip + Vector2(-9, 1), tip + Vector2(9, 1), tip + Vector2(6, 3), tip + Vector2(-6, 3), Color(0.03, 0.06, 0.04, 0.55 * (1.0 - gone)), Color(0.03, 0.06, 0.04, 0.55 * (1.0 - gone)), Color(0.03, 0.06, 0.04, 0.0), Color(0.03, 0.06, 0.04, 0.0))
		sword(pos, ang, 46.0, 5.0, 1.0 + 0.5 * charge, 1.0 - gone)
		if t < at_t:
			soft_band(b_glow, pos + up * 120.0, pos + up * 10.0, 9.0, Color(AMBER, 0.0), Color(GOLD, 0.55))
			soft_band(b_glow, pos + up * 90.0, pos + up * 10.0, 3.5, Color(GOLD, 0.0), Color(HOT, 0.85))
		_sword_hit(i, tip, s)
		if s >= 0.0:
			view["shake"] += hit_shake(s, 4.0 + i * 0.6, 90.0, 0.18)
		# 砕けて光の破片になる
		if a >= 0.03:
			for j in range(3):
				shards(b_add, tip + up * (10.0 + 14.0 * j), a - 0.03 - 0.02 * j, 0.75, 4, 200 + i * 5 + j, 300.0, 3.4, HOT, GOLD, 220.0, (up + spot.normalized()).angle(), PI * 0.9)
	# 巨大な剣: 光の柱の中に現れ、溜めてから一気に突き刺さる
	if t >= T.giant_in and gone < 1.0:
		var appear := RBMHeroFx.ramp(t, T.giant_in, T.giant_in + 0.3)
		var hover := ground + Vector2(0, -150.0 - 30.0 * (1.0 - appear))
		var u2 := RBMHeroFx.ramp(t, T.giant_fall, T.giant_hit)
		var pos2 := hover.lerp(ground + Vector2(0, 2), u2 * u2 * u2) if t < T.giant_hit else ground + Vector2(0, 2)
		var pillar := appear * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.10))
		k.beam(b_beam, Vector2(ground.x, -12), ground + Vector2(0, 5), 30.0, 58.0, Color(1.0, 0.78, 0.40, (0.16 + 0.22 * charge) * pillar), t, 0.9)
		k.beam(b_beam, Vector2(ground.x, -12), ground + Vector2(0, 3), 11.0, 21.0, Color(1.0, 0.93, 0.70, (0.10 + 0.26 * charge) * pillar), t * 1.8, 0.9, 2.0)
		if t < T.giant_fall:
			k.gather(b_add, pos2 + Vector2(0, -34), t, 46, 21, 120.0, GOLD, charge, 1.5, 0.8)
			k.twinkle(b_add, pos2 + Vector2(0, 2), 5.0 + 11.0 * charge * (0.7 + 0.3 * sin(t * 40.0)), HOT)
		elif t < T.giant_hit:
			for side in [-1.0, 1.0]:
				for j in range(3):
					var x: float = float(side) * (12.0 + 9.0 * j)
					soft_band(b_glow, pos2 + Vector2(x, -250.0 + 26.0 * j), pos2 + Vector2(x, -46.0 + 20.0 * j), 3.5, Color(AMBER, 0.0), Color(HOT, 0.55 - 0.12 * j))
		sword(pos2, 0.0, 150.0, 14.0, 0.6 + 0.8 * charge, appear * (1.0 - gone))
	# 一撃: 地面が割れてめくれ、土と岩が跳ぶ
	if a >= 0.0:
		k.lamp(ground, 46.0, 260.0, Color(1.0, 0.74, 0.36), 0.62 * exp(-3.0 * a))
		if a < 0.16:
			k.twinkle(b_add, ground + Vector2(0, -4), 52.0 * (1.0 - a / 0.16), HOT)
		k.ripple(ground, 30.0 + 420.0 * (1.0 - exp(-2.6 * maxf(ab, 0.0))), 0.55 * exp(-3.2 * a), Color(1.0, 0.86, 0.52))
		view["shake"] += hit_shake(a, 20.0, 70.0, 0.6)
		debris(rk, null, ground, a, 26, 71, {"speed": 230.0, "up": 360.0, "size": 15.0, "life": 1.35, "hot": 0.35, "area": Vector2(40, 10), "shadow": b_back})
		for side in [-1.0, 1.0]:
			k.leaves(b_front, a, 22, 75 + int(side), Rect2(ground + Vector2(-50, -16), Vector2(100, 22)), Vector2(170.0 * float(side), -84.0), 1.0, GRASS, 3.6, 9.0)
	show_book(pillar_q, ground + Vector2(0, 4), 1.45, ab - 0.02, {"speed": 1.25, "start": 0.12, "kick": 0.12, "heat": 1.1 - 0.6 * smoothstep(0.25, 0.8, ab), "erode": smoothstep(0.50, 1.10, ab), "light": 0.95, "stretch": Vector2(1.25, 1.0)})
	show_kit(kit, ground, 2.10, ab, {"life": 1.10, "dust": 1.90, "start": 0.10, "kick": 0.16, "speed": 1.05, "flare": 0.35, "cool": 0.45, "light": 0.95, "dust_life": 1.25, "dust_flash": 0.8, "dust_heat": 0.35, "slab_heat": 0.8})
	# 割れた地面は一撃から出し、題字のころに元の草原へ戻す
	k.show_slab(kit["slab"], ground, a, {"speed": 1.2, "start": 0.03, "flip": true, "heat": 0.8 * (1.0 - smoothstep(0.10, 0.8, a)), "fade": 1.0 - smoothstep(1.0, 1.6, a), "lit": Color(0.55, 0.36, 0.14) * exp(-4.0 * a)})
	for i in range(4):
		var q: ColorRect = pops[i]
		var pb := ab - 0.05 - 0.05 * i
		show_pop(q, ground + [Vector2(-92, -44), Vector2(88, -58), Vector2(-40, -124), Vector2(48, -134)][i], [0.70, 0.76, 0.66, 0.60][i], pb, {"life": 0.70})
	if ab >= 0.0:
		flecks(b_add, ground + Vector2(0, -50), ab, 1.15, 90, 33, 620.0, HOT, AMBER, -PI * 0.5, TAU, 150.0, 1.5)
		for j in range(6):
			shards(b_add, ground + Vector2(0, -20.0 - 22.0 * j), ab, 1.0, 6, 300 + j, 560.0, 4.0, HOT, AMBER, 190.0)
		if ab < 0.8:
			refract_wave(ground + Vector2(0, -40), ab, 0.8, 560.0, 5.0, 0.010)
	# 本体: 爆発の中から白金の光で現れ、光が引いて咆哮 → 立ち姿
	var reveal := RBMHeroFx.ramp(t, T.reveal - 0.1, T.reveal + 0.1)
	body["alpha"] = reveal
	body["hidden"] = reveal <= 0.0
	view["hero"]["flash"] = 1.0 - RBMHeroFx.ramp(t, T.reveal + 0.02, T.reveal + 0.37)
	view["hero"]["flash_col"] = HOT
	view["hero"]["lit"] = 0.5 * RBMHeroFx.env(t, T.reveal, T.reveal + 0.3, T.roar + 0.4, T.stance + 0.3)
	view["hero"]["lit_col"] = GOLD
	# 咆哮: 空気がゆがみ、草がちぎれて飛び、床の土が外へ走る
	var mouth := at("front", 3, 6, -26)
	var ar := t - T.roar
	if ar >= 0.0 and t < T.stance + 0.3:
		for j in range(3):
			if j < 2 and ar - 0.05 - j * 0.24 >= 0.0:
				refract_wave(mouth + Vector2(-24, 0), ar - j * 0.24, 0.7, 300.0, 4.0, 0.009)
			k.ripple(ground, 24.0 + 300.0 * (1.0 - exp(-3.0 * maxf(0.0, ar - j * 0.18))), 0.34 * exp(-4.0 * maxf(0.0, ar - j * 0.18)) * float(ar >= j * 0.18), Color(1.0, 0.86, 0.52))
		view["shake"] += hit_shake(ar, 8.0, 70.0, 0.5)
		k.leaves(b_front, ar, 30, 81, Rect2(ground + Vector2(-70, -26), Vector2(60, 34)), Vector2(-300, -26), 0.9, GRASS, 3.4, 9.0)
		k.leaves(b_front, ar - 0.2, 20, 87, Rect2(ground + Vector2(10, -26), Vector2(70, 34)), Vector2(250, -34), 0.9, GRASS, 3.4, 9.0)
		k.dust_run(pf_f, ground, ar, 20, 85, 150.0, 24.0, 26.0, 0.75, 12.0, 0.88)
	for i in range(4):
		var cur: Dictionary = view["allies"][i]
		cur["force"] = 0.75 * RBMHeroFx.env(ab - 0.06 - 0.03 * i, 0.0, 0.06, 0.24, 0.6) + 0.42 * RBMHeroFx.env(ar - 0.05 - 0.03 * i, 0.0, 0.08, 0.30, 0.66)
		cur["lit"] = maxf(0.8 * exp(-3.2 * maxf(a, 0.0)) * float(a >= 0.0), 0.22 * charge * (1.0 - gone))
		cur["lit_col"] = Color("#ffdf9a")
	k.motes(b_add, Rect2(HOME.x - 170, HOME.y - 190, 340, 190), t, 60, 41, Color(GOLD, 0.9 * RBMHeroFx.env(ab, 0.3, 0.6, 1.5, 2.0)), 0.34)
	k.show_lights(light, k.lights, k.waves)
	k.light_slabs()
	for b in [b_floor, b_beam, b_back, b_glow, b_front, b_add, pf_b, pf_f, rk]:
		b.commit()
