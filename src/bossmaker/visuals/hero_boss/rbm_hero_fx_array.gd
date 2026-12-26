extends RBMHeroFxBase
## 2026-12-26 爆発を作り直した（動き・時刻・音・当たりは前と同じ）
## ② 覚醒前・全体「救難照射」: 体に沿う青い炎でめいっぱい溜め、両手から一本の巨大なビームを撃ち切る。玉や鏡は使わない。
## 溜めは三段階（体に炎→大地が応える→両手へ集める）、踏み出す直前に全部を引き込んでから発射する。
## ビームと爆光は mid の層（味方より前・ボスより後ろ）へ置いて、撃っている姿が見えるようにしている。

const T := RBMHeroFxTiming.ARRAY
const BURST := Vector2(178, 228)
## ビームの狙い。全体攻撃なのでほぼ真横に撃ち、太さで四人全員を包む。
const AIM := Vector2(175, 184)
## 最後の爆発の芯（ビームの中）
const CORE := Vector2(178, 188)
const BEAM_LEN := 900.0
const BEAM_HALF := 130.0
## 手元からビームの太さになるまでの長さ（経路に対する割合）
const ROOT_LEN := .17
## 両手を前へ伸ばしたまま照射を撃ち切るコマ
const PALM_POSE := "array_standing_palms"

var b_back: RBMHeroFxBatch
var b_mid: RBMHeroFxBatch
var b_mid_mix: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var cracks_charge: ColorRect
var blast: ColorRect
var plume: ColorRect
var light: ColorRect
var kit: Dictionary
var gust: ColorRect
var gust2: ColorRect
var palm_wave: ColorRect
var rk: RBMFxSprites
var rk_front: RBMFxSprites
var beam_out: RBMHeroFxRibbon
var beam_main: RBMHeroFxRibbon
var beam_core: RBMHeroFxRibbon
var b_under: RBMHeroFxBatch

func _build() -> void:
	cracks_charge = quad(back, RBMHeroFx.WORLD, "cracks", {"size": RBMHeroFx.WORLD.size, "pal": RBMHeroFx.pal(RBMHeroFx.A4_BLUE), "seed": 5.2, "squash": .32, "line_w": .038, "glow_col": Vector3(.3, .65, 1.), "glow": .2})
	light = light_quad(back, 150.0, {"wall": 0.6})
	palm_wave = wave_quad(back, ["#0e2a66", "#1c56b8", "#4fb4ff", "#c4f2ff", "#ffffff"], {"seed": 1.6, "gaps": .5})
	gust = wave_quad(back, ["#6a2008", "#b8480e", "#ff9a30", "#ffe0a0", "#ffffff"], {"seed": 2.7, "gaps": .45})
	gust2 = wave_quad(back, ["#6a2008", "#b8480e", "#ff9a30", "#ffe0a0", "#ffffff"], {"seed": 5.3, "gaps": .55})
	kit = boom_kit("burst_b", RBMFxBook.BEAMFIRE, RBMFxBook.BEAMSMOKE, {"seed": 4.0, "dust": false, "slab": "slab_slam", "rock": RBMFxBook.ROOFTOP, "halo_col": Vector3(1.0, 0.58, 0.18), "lit": Vector3(1.0, 0.58, 0.18), "halo": 1.0})
	plume = book_quad(back, "column_back", RBMFxBook.BEAMFIRE, RBMFxBook.BEAMSMOKE, {"seed": 2.0, "halo": .8, "halo_col": Vector3(1.0, 0.58, 0.18)})
	blast = book_quad(back, "air_a", RBMFxBook.BEAMFIRE, RBMFxBook.BEAMSMOKE, {"seed": 7.0, "halo": .9, "halo_col": Vector3(1.0, 0.58, 0.18)})
	rk = rock_layer(back, RBMFxBook.ROOFTOP, RBMFxBook.BEAMFIRE)
	b_back = batch(back)
	b_under = batch(mid, false)
	beam_out = ribbon(mid, RBMHeroFx.R_AMBER, {"root_len": ROOT_LEN, "taper": .34, "skew": .3, "rough": .32, "rough_freq": 20., "streak": .3, "glow": 1.0, "glow_col": Vector3(1., .5, .12), "seed": 1.0})
	beam_main = ribbon(mid, RBMHeroFx.R_BLUE, {"root_len": ROOT_LEN, "taper": .3, "skew": .3, "rough": .12, "streak": .3, "gain": 1.3, "glow": .8, "glow_col": Vector3(.35, .75, 1.), "seed": 2.0})
	beam_core = ribbon(mid, ["#9fe6ff", "#c8f4ff", "#e6fbff", "#ffffff", "#ffffff", "#ffffff"], {"root_len": ROOT_LEN, "taper": .3, "skew": .3, "streak": .1, "gain": 2.0, "glow": .5, "glow_col": Vector3(.7, .9, 1.), "seed": 3.0})
	b_mid = batch(mid)
	b_mid_mix = batch(mid, false)
	rk_front = rock_layer(front, RBMFxBook.ROOFTOP, RBMFxBook.BEAMFIRE)
	b_front = batch(front)

func _step(t: float) -> void:
	for b: RBMHeroFxBatch in [b_back, b_under, b_mid, b_mid_mix, b_front]:
		b.reset()
	rk.reset(); rk_front.reset()
	var F: float = T.fire
	var E: float = T.final
	var CT: float = T.cut
	var f := t - F
	var a := t - E
	view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [.9, .25], [T.palms, .5], [T.pinch, .72], [F, .8], [F + .2, .62], [E, .62], [E + .3, .5], [5.2, .34], [T.end, 0.0]])
	view["dim_col"] = Color(.02, .04, .12)

	var chest := anchor("chest")
	var palm := anchor("tip") if pose == PALM_POSE else chest
	var focus := chest.lerp(palm, RBMHeroFx.ramp(t, T.palms, T.palms + .1))
	var s1 := RBMHeroFx.ramp(t, T.charge, T.stage2)
	var s2 := RBMHeroFx.ramp(t, T.stage2, T.palms)
	var s3 := RBMHeroFx.ramp(t, T.palms, T.pinch)
	var pinch := RBMHeroFx.ramp(t, T.pinch, F - .03)
	var after := RBMHeroFx.ramp(t, F, F + .2)

	# 体の炎: 三段階で膨らみ、発射の直前に引き込まれ、撃っている間は残る
	var aura_p := (.45 * s1 + .35 * s2 + .6 * s3) * (1.0 - .55 * pinch)
	view["hero"]["dark_aura"] = lerpf(aura_p, .85, after) * (1.0 - RBMHeroFx.ramp(t, CT, CT + .3))

	if t < F:
		_charge(t, focus, chest, s1, s2, s3, pinch)
		beam_out.visible = false
		beam_main.visible = false
		beam_core.visible = false
	else:
		_beam(t, f, palm)
	cracks_charge.visible = s2 > 0.0 and after < 1.0
	if cracks_charge.visible:
		sp(cracks_charge, {"center": w(foot + Vector2(0, 2)), "reveal": 30.0 + 100.0 * s2 + 120.0 * s3, "fade": 1.0 - after})

	# 両手を突き出した瞬間の圧
	var ps := t - float(T.palms)
	show_wave(palm_wave, foot, ps, {"reach": 260.0, "speed": 5.0, "life": 0.6, "trail": 60.0, "lead": 2.4})

	_final(a)

	# 味方への命中
	var events := []
	var pulses: Array = T.pulses
	for j in range(4):
		events.append([pulses[j], j])
		events.append([E, j])
		var s: float = t - float(pulses[j])
		var dst := target_chest(j)
		if not present[j]:
			continue
		if s >= 0.0 and s < .3:
			star(b_mid, dst, RBMHeroFx.burst(s, 34.0) * (1.0 - RBMHeroFx.ramp(s, .08, .26)), 6, 33 + j, 34.0, 7.0, [Color(RBMHeroFx.C_BLUE, .9), RBMHeroFx.C_CYAN, RBMHeroFx.C_WHITE])
		sparks(b_mid, dst, s, .55, 46, 201 + j * 9, 460.0, RBMHeroFx.C_PALE, RBMHeroFx.C_CYAN, 0.0, TAU, 140.0, 2.0)
		sparks(b_mid, dst, s, .45, 26, 241 + j * 9, 360.0, RBMHeroFx.C_GOLD, RBMHeroFx.C_ORANGE, 0.0, TAU, 120.0, 1.8)
	ally_hits(t, events, 1.0)
	ally_launch(t, E, .71, 24.0, 16.0)
	var beam_light := RBMHeroFx.env(t, F, F + .06, CT, CT + .2)
	var fire_light := RBMHeroFx.env(a, 0.0, .08, .6, 1.2)
	ally_light(maxf(beam_light * .7, fire_light), RBMHeroFx.C_GOLD if fire_light > beam_light * .7 else RBMHeroFx.C_PALE)
	# 溜めの間は体の輪郭を薄く光らせて、構えを際立たせる
	var rim := .6 * s3 * (1.0 - after)
	if rim > float(view["hero"].get("lit", 0.0)):
		view["hero"]["lit"] = rim
		view["hero"]["lit_col"] = RBMHeroFx.C_PALE
		view["hero"]["lit_side"] = 0.0
	if t < F:
		view["shake"] = Vector2(sin(t * 29.0), cos(t * 23.0) * .6) * (.35 * s2 + s3)
	else:
		view["shake"] = hit_shake(f, 12.0, 72.0, .5) + hit_shake(a, 15.0, 72.0, .85)
	for b: RBMHeroFxBatch in [b_back, b_under, b_mid, b_mid_mix, b_front]:
		b.commit()
	rk.commit(); rk_front.commit()

## 溜め。玉は作らず、光の線・放電・持ち上がる岩・地割れで「集まっている」ことを見せる。
func _charge(t: float, focus: Vector2, chest: Vector2, s1: float, s2: float, s3: float, pinch: float) -> void:
	inward(b_mid, focus, t, 60, 5, 12.0, 200.0, 2.2, RBMHeroFx.C_CYAN, s1 * (1.0 - s3 * .4))
	inward(b_mid, focus, t + .4, 36, 13, 10.0, 160.0, 1.8, RBMHeroFx.C_AMBER, s2 * (1.0 - s3 * .4))
	inward(b_mid, focus, t * 1.4, 110, 21, 10.0, 430.0, 2.8, RBMHeroFx.C_PALE, s3, 2.6)
	inward(b_mid, focus, t * 1.4 + .2, 60, 29, 10.0, 380.0, 2.2, RBMHeroFx.C_AMBER, s3, 2.4)
	inward(b_mid, focus, t * 2.2, 80, 37, 6.0, 300.0, 3.0, RBMHeroFx.C_WHITE, pinch, 5.0)
	# 放電（溜まるほど増える。発射の直前は手の先へ縮む）
	var sd := int(t * 10.0)
	var count := int(1.0 + s2 * 2.0 + s3 * 5.0)
	if s2 > 0.0:
		for i in range(count):
			var reach := (18.0 + 40.0 * RBMHeroFx.r(i, sd + 3)) * (1.0 - .8 * pinch)
			var from := focus + Vector2(RBMHeroFx.r(i, sd + 7) * 10.0 - 5.0, RBMHeroFx.r(i, sd + 9) * 12.0 - 6.0)
			arc(b_mid, from, from + Vector2.from_angle(RBMHeroFx.r(i, sd) * TAU) * reach, sd + i * 13, 1.0, Color(RBMHeroFx.C_CYAN, .75), RBMHeroFx.C_WHITE, 7, .2)
	# 地面の岩が持ち上がり、発射の直前に手へ吸い込まれる
	for i in range(20):
		var age: float = t - (float(T.stage2) + RBMHeroFx.r(i, 3) * 1.4)
		if age < 0.0:
			continue
		var base := Vector2(foot.x + (RBMHeroFx.r(i, 5) - .5) * 250.0, foot.y + 4.0 + RBMHeroFx.r(i, 7) * 24.0)
		var up := base + Vector2(0, -18.0 - 52.0 * RBMHeroFx.r(i, 9))
		var p := base.lerp(up, RBMHeroFx.ramp(age, 0.0, .9)) + Vector2(sin(t * 1.7 + float(i)) * 2.0, sin(t * 2.3 + float(i)) * 2.0)
		p = p.lerp(focus, pinch * pinch)
		b_mid_mix.shard(p, (2.5 + 4.0 * RBMHeroFx.r(i, 11)) * (1.0 - pinch * .8) * RBMHeroFx.ramp(age, 0.0, .15), t * 1.2 + float(i), i, Color("#6b6880"), Color("#2c2a3a"))
	embers(b_back, Rect2(foot.x - 90, foot.y - 34, 180, 34), t, 70, 3, 190.0, RBMHeroFx.C_PALE, s1 * (1.0 - pinch), 2.0)
	# 地面から立ち上る光（溜まるほど増えて高くなる）
	var rise_p := (s2 * .5 + s3 * .8) * (1.0 - pinch)
	if rise_p > 0.0:
		for i in range(36):
			var q := fmod(t * (.9 + .8 * RBMHeroFx.r(i, 51)) + RBMHeroFx.r(i, 53), 1.0)
			var x := foot.x + (RBMHeroFx.r(i, 55) - .5) * 2.0 * (60.0 + 70.0 * s3)
			var y0 := foot.y + 8.0 - q * (40.0 + 170.0 * RBMHeroFx.r(i, 57))
			var length := 14.0 + 40.0 * RBMHeroFx.r(i, 59)
			var c := Color(RBMHeroFx.C_PALE if i % 3 == 0 else RBMHeroFx.C_CYAN, .7 * sin(q * PI) * rise_p)
			b_back.streak(Vector2(x, y0 + length), Vector2(x, y0), 1.6, c, Color(c, 0.0))
	# 手の先の細い光（玉にしない）
	if s3 > 0.0:
		var glow_s := (.35 + .65 * s3) * (1.0 - .4 * pinch)
		b_front.streak(focus + Vector2(-46.0 * glow_s, 0), focus + Vector2(46.0 * glow_s, 0), 3.0, Color(RBMHeroFx.C_PALE, .85), Color(RBMHeroFx.C_PALE, .85))
		b_front.streak(focus + Vector2(0, -18.0 * glow_s), focus + Vector2(0, 18.0 * glow_s), 2.0, Color(RBMHeroFx.C_WHITE, .85), Color(RBMHeroFx.C_WHITE, .85))
	# 発射の直前、空気が手へ引き込まれる
	if pinch > 0.0:
		view["rings"].append(Vector4(focus.x, focus.y, lerpf(240.0, 8.0, pinch), .03 * pinch))
	var unused_chest := chest
	unused_chest = unused_chest

func _beam(t: float, f: float, palm: Vector2) -> void:
	var CT: float = T.cut
	var d := (AIM - palm).normalized()
	var nv := Vector2(-d.y, d.x)
	var path := RBMHeroFx.bow(palm, palm + d * BEAM_LEN, 0.0, 28)
	var head := RBMHeroFx.burst(f, 26.0)
	var grow := RBMHeroFx.ramp(f, 0.0, .1)
	var pulse := 0.0
	for p in T.pulses:
		pulse = maxf(pulse, RBMHeroFx.env(t - float(p), 0.0, .03, .06, .2))
	var climax := RBMHeroFx.env(t, float(T.final) - .06, float(T.final) + .02, CT - .06, CT + .02)
	var thin := (1.0 - .72 * RBMHeroFx.ramp(t, float(T.final) + .08, CT)) * (1.0 - RBMHeroFx.ramp(t, CT - .02, CT + .16))
	var k := (.35 + .65 * grow) * (1.0 + .08 * pulse + .18 * climax) * thin
	var fd := 1.0 - RBMHeroFx.ramp(t, CT + .04, CT + .2)
	var on := fd > 0.0
	for r: RBMHeroFxRibbon in [beam_out, beam_main, beam_core]:
		r.visible = on
	if not on:
		return
	beam_out.set_path(path, BEAM_HALF)
	beam_main.set_path(path, BEAM_HALF)
	beam_core.set_path(path, BEAM_HALF)
	sp(beam_out, {"head": head, "tail": 0.0, "body": .62 * k, "flow": t * 2.0, "fade": fd})
	sp(beam_main, {"head": head, "tail": 0.0, "body": .52 * k, "flow": t * 2.4, "fade": fd})
	sp(beam_core, {"head": head, "tail": 0.0, "body": .26 * k, "flow": t * 1.6, "fade": fd})
	# ビームの中を走る光の線
	var line_p := RBMHeroFx.ramp(f, .04, .16) * thin
	if line_p > .01:
		for i in range(16):
			var q := fmod(t * (1.6 + 1.2 * RBMHeroFx.r(i, 41)) + RBMHeroFx.r(i, 43), 1.0)
			var off := (RBMHeroFx.r(i, 45) - .5) * 124.0 * k * minf(q * 6.0, 1.0)
			var p0 := palm + d * q * 620.0 + nv * off
			var c := Color(RBMHeroFx.C_WHITE, .55 * sin(q * PI) * line_p)
			b_mid.streak(p0, p0 + d * (60.0 + 90.0 * RBMHeroFx.r(i, 47)), 2.0, c, Color(c, 0.0))
	# 銃口の光（手の奥）
	star(b_mid, palm, (.7 + .3 * pulse) * thin, 10, 31, 74.0, 13.0, [Color(RBMHeroFx.C_BLUE, .85), Color(RBMHeroFx.C_AMBER, .9), RBMHeroFx.C_PALE, RBMHeroFx.C_WHITE])
	# ビームの進行に沿って走る輪（発射と各命中で一つずつ）
	_travel_ring(palm, d, nv, f)
	for p in T.pulses:
		_travel_ring(palm, d, nv, t - float(p))
	# ビームの下で地面がめくれる
	for i in range(6):
		var x := lerpf(300.0, -10.0, float(i) / 5.0)
		var g := Vector2(x, 262.0 + float(i) * 2.0)
		rocks(b_under, g, f - float(i) * .05, .8, 6, 301 + i * 3, 300.0, 4.5)
		sparks(b_mid, g, f - float(i) * .05, .5, 22, 321 + i * 5, 320.0, RBMHeroFx.C_PALE, RBMHeroFx.C_CYAN, -PI * .5, 1.3, 240.0, 1.8)

## ビームの進行方向に垂直な輪。
func _travel_ring(palm: Vector2, d: Vector2, nv: Vector2, age: float) -> void:
	var life := .5
	if age < 0.0 or age > life:
		return
	var u := age / life
	var along := 30.0 + 560.0 * (1.0 - exp(-age * 4.0))
	var r := 66.0 + 44.0 * u
	var o := palm + d * along
	var c := Color(RBMHeroFx.C_PALE, .75 * (1.0 - u))
	var prev := o + nv * r
	for i in range(1, 25):
		var th := float(i) / 24.0 * TAU
		var p := o + nv * cos(th) * r + d * sin(th) * r * .28
		b_mid.line(prev, p, 2.0, c, c)
		prev = p

## 最後の爆発: ビームが届いた所で画面全体の爆炎になる。
func _final(a: float) -> void:
	# 照射が届いた所で、橙の爆炎が膨れ上がる。柱が画面の上まで抜け、冷えて煙になる
	var ground := BURST + Vector2(0, 18)
	var out2 := 1.0 - RBMHeroFx.ramp(a, 0.95, 1.3)
	show_book(plume, ground + Vector2(-2, -2), 1.60, a, {"speed": 1.5, "start": 0.10, "kick": 0.44, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(a, 0.3, 0.8), "erode": RBMHeroFx.ramp(a, 0.42, 1.15), "light": 1.0, "stretch": Vector2(1.35, 1.0)})
	show_book(blast, ground + Vector2(10, -58), 1.85, a, {"speed": 1.35, "start": 0.09, "kick": 0.13, "heat": 1.0 - 0.55 * RBMHeroFx.ramp(a, 0.2, 0.65), "erode": RBMHeroFx.ramp(a, 0.30, 0.95), "light": 0.95})
	show_kit(kit, ground, 2.65, a, {"life": 1.2, "out": out2, "speed": 1.15, "light": 0.95, "heat": 1.0, "cool": 0.7})
	show_wave(gust, ground, a, {"reach": 640.0, "speed": 3.6, "life": 0.9, "trail": 110.0, "lead": 3.8})
	show_wave(gust2, ground, a - 0.10, {"reach": 380.0, "speed": 4.0, "life": 0.7, "trail": 60.0, "lead": 2.4})
	var beam_on := RBMHeroFx.env(a + float(T.final) - float(T.fire), 0.0, 0.08, float(T.cut) - float(T.fire), float(T.cut) - float(T.fire) + 0.2)
	var lights := [[BURST + Vector2(60, 26), 30.0, 230.0, Color(0.45, 0.80, 1.0), 1.1 * beam_on]]
	if a >= 0.0:
		lights.append([ground, 42.0, 260.0, Color(1.0, 0.62, 0.24), 2.1 * exp(-2.4 * a) + 0.35 * exp(-0.8 * a) * out2])
	show_lights(light, lights, [[ground, 40.0 + 720.0 * (1.0 - exp(-2.8 * a)), 1.0 * exp(-3.0 * a)]] if a >= 0.0 else [], {"wave_col": Vector3(1.0, 0.58, 0.18)})
	if a < 0.0:
		return
	debris(rk_front, null, ground, a, 18, 61, {"speed": 240.0, "up": 440.0, "size": 10.0, "life": 1.2, "area": Vector2(56, 14), "hot": 0.5})
	debris(rk, null, ground + Vector2(0, -8), a, 14, 81, {"speed": 260.0, "up": 500.0, "size": 9.0, "life": 1.2, "area": Vector2(56, 14), "hot": 0.5})
	# 破片・火花
	flecks(b_mid, CORE, a, 1.2, 80, 81, 1300.0, RBMHeroFx.C_GOLD, RBMHeroFx.C_ORANGE, 0.0, TAU, 240.0, 1.8)
	flecks(b_mid, CORE, a, 1.0, 50, 87, 1120.0, RBMHeroFx.C_PALE, RBMHeroFx.C_CYAN, 0.0, TAU, 200.0, 1.6)
	var s_power := RBMHeroFx.env(a, .6, .9, 1.3, 1.9)
	embers(b_front, Rect2(-20, 150, 680, 180), a, 150, 99, 240.0, RBMHeroFx.C_AMBER, s_power, 2.4, 20.0)
