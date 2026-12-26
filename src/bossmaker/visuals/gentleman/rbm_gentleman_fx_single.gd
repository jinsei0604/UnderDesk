extends RBMGentlemanFxLayer
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）
## 異形紳士・覚醒前の単体「霧の決闘」のエフェクト（2026-11-23 強化。動きは rbm_gentleman_vfx.gd のまま）。
## 霧になって消える所・相手と同じ高さに現れる所で黒い墨が弾けて花びらが散り、赤い目の残像が霧の中を走る → 構えると世界が
## 暗くなり、銃口から相手の胸へ赤い照準の線がちらつく → 撃つと大きな銃火と光の筋、当たった所で深紅の墨が弾け、衝撃の輪・
## 屈折・火花・花びら → 銃口から硝煙が上り、また霧になって元の場所へ戻る。

const Vfx := preload("res://src/bossmaker/visuals/rbm_gentleman_vfx.gd")

var b_back: RBMHeroFxBatch
var b_back_add: RBMHeroFxBatch
var b_mid: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var vanish: ColorRect
var appear: ColorRect
var blast: ColorRect
var light: ColorRect
var step_wave: ColorRect

func _build() -> void:
	light = light_quad(back, 112.0, {"wall": 0.5})
	step_wave = wave_quad(back, ["#30060f", "#701222", "#d23446", "#ffa79c", "#fff0ea"], {"seed": 1.3, "gaps": .55})
	b_back = batch(back, false)
	b_back_add = batch(back)
	vanish = book_quad(mid, "air_a", RBMFxBook.GUNFIRE, RBMFxBook.INKSMOKE, {"seed": 3.0, "halo": .5, "halo_col": Vector3(1.0, 0.22, 0.28)})
	appear = book_quad(mid, "air_b", RBMFxBook.GUNFIRE, RBMFxBook.INKSMOKE, {"seed": 5.0, "halo": .5, "halo_col": Vector3(1.0, 0.22, 0.28)})
	b_mid = batch(mid, false)
	blast = book_quad(back, "air_a", RBMFxBook.GUNFIRE, RBMFxBook.INKSMOKE, {"seed": 7.0, "halo": .9, "halo_col": Vector3(1.0, 0.22, 0.28)})
	b_add = batch(front)
	b_front = batch(front, false)

func _ink_burst(q: ColorRect, c: Vector2, a: float, seed_: int) -> void:
	show_book(q, c + Vector2(0, 8), 0.66, a, {"speed": 1.5, "start": 0.06, "kick": 0.10, "heat": 0.42 * (1.0 - RBMHeroFx.ramp(a, 0.04, 0.3)), "erode": RBMHeroFx.ramp(a, 0.12, 0.62), "light": 0.95})

func _step(t: float) -> void:
	b_back.reset(); b_back_add.reset(); b_mid.reset(); b_add.reset(); b_front.reset()
	var boss_foot := vp(vfx.get("boss"))
	var duel := vp(vfx.call("duel_foot"))
	var h := host()
	var out0: float = Vfx.STEP_OUT[0]
	var in0: float = Vfx.STEP_IN[0]
	var back0: float = Vfx.BACK_OUT[0]
	var back1: float = Vfx.BACK_IN[0]
	var e: Dictionary = shots()[0]
	var shot: float = e.time
	var hit_t: float = e.hit
	var tgt: Vector2 = chest_of(0)
	var a := t - hit_t
	# 構えると世界が暗くなる（決闘）→ 当たった後に戻る
	view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [out0, 0.12], [in0 + 0.2, 0.3], [shot - 0.3, 0.42], [hit_t + 0.05, 0.3], [back0, 0.12], [back1 + 0.4, 0.0]])
	view["dim_col"] = Color(0.04, 0.0, 0.02)
	set_post({"vig": 0.15 + 0.35 * RBMHeroFx.env(t, in0, shot - 0.2, hit_t + 0.3, back0), "vig_col": Vector3(.15, .0, .03), "vig_r": .32})
	# 霧になって消える・現れる（行き・帰り）: 黒い墨が弾け、花びらが散る
	var vanish_at := out0 if t < back0 - 0.3 else back0
	var vanish_p := (boss_foot if t < back0 - 0.3 else duel) + Vector2(0, -26)
	_ink_burst(vanish, vanish_p, t - vanish_at, 31)
	var appear_at := in0 if t < back1 - 0.1 else back1
	var appear_p := (duel if t < back1 - 0.1 else boss_foot) + Vector2(0, -26)
	_ink_burst(appear, appear_p, t - appear_at, 47)
	show_wave(step_wave, appear_p + Vector2(0, 25), t - appear_at, {"reach": 86.0, "speed": 6.0, "life": 0.42, "trail": 18.0, "lead": 1.1, "power": 0.75})
	for k in range(2):
		var at: float = [out0, back0][k]
		var from: Vector2 = [boss_foot, duel][k] + Vector2(0, -30)
		petals(b_front, from, t - at, 1.1, 22, 300 + k * 10, 120.0, 0.9, 0.5)
		ink_puff(b_back, from + Vector2(0, 26), t - at, 0.8, 8, 320 + k * 10, 26.0, 6.0, 10.0)
	for k in range(2):
		var at2: float = [in0, back1][k]
		var to: Vector2 = [duel, boss_foot][k] + Vector2(0, -30)
		petals(b_front, to, t - at2, 1.0, 16, 340 + k * 10, 90.0, 0.8, 0.3)
		view["shake"] += hit_shake(t - at2, 2.5, 80.0, 0.18)
	# 霧の中を走る赤い目の残像（消えてから現れるまで）
	for k in range(2):
		var s0: float = [out0, back0][k]
		var s1: float = [in0 + 0.04, back1 + 0.04][k]
		var from_e := eye_of("hat_reach_00", [boss_foot, duel][k])
		var to_e := eye_of("hat_reach_00", [duel, boss_foot][k])
		if t >= s0 and t <= s1 + 0.12:
			var u := RBMHeroFx.ramp(t, s0 + 0.05, s1)
			var head := from_e.lerp(to_e, u * u * (3.0 - 2.0 * u))
			var tail := from_e.lerp(to_e, maxf(0.0, u - 0.45))
			var f := 1.0 - RBMHeroFx.ramp(t, s1, s1 + 0.12)
			for sgn in [-1.0, 1.0]:
				var o := Vector2(sgn * 1.6, 0)
				b_add.streak(tail + o, head + o, 1.2, Color(ROSE, f), Color(RED, 0.0))
			RBMHeroRooftop.glow(b_add, head, 5.0, Color(RED, 0.5 * f))
	# 本体の赤い目（構えている間は強く）
	var vis: float = vfx.call("host_alpha")
	var pose_now: String = Motion.frame("single", t)
	var glare := (0.45 + 0.55 * RBMHeroFx.env(t, in0 + 0.1, in0 + 0.4, hit_t + 0.4, back0)) * vis
	eyes(b_add, eye_of(pose_now, h), glare, 0.9)
	# 赤い照準の線（撃つ前にちらつく）と、相手の胸の小さな光
	var sight := RBMHeroFx.env(t, shot - 0.42, shot - 0.3, shot - 0.04, shot)
	if sight > 0.0:
		var flick := 0.55 + 0.45 * absf(sin(t * 47.0))
		b_add.line(e.mouth, e.dest, 0.7, Color(RED, 0.75 * sight * flick), Color(RED, 0.25 * sight * flick))
		RBMHeroRooftop.glow(b_add, e.dest, 3.5, Color(ROSE, 0.8 * sight * flick))
	# 撃つ: 大きな銃火・光の筋・本体の閃き
	var evs := draw_shot(e, t, b_add, b_front, b_mid, 1.25)
	view["hero"]["flash"] = 0.18 * (1.0 - RBMHeroFx.ramp(t - shot, 0.0, 0.08)) if t >= shot else 0.0
	view["hero"]["flash_col"] = Color(1.0, 0.85, 0.6)
	if t >= shot and t < shot + 0.08:
		set_post({"flash": 0.06 * (1.0 - (t - shot) / 0.08)})
	# 当たる: 深紅の墨の弾け・衝撃の輪・屈折・火花・花びら
	# 弾の力が背中へ抜ける: 黒い墨の煙の中で、深紅の火が一度だけ燃え上がる
	var ed: Vector2 = e.d
	var ground := tgt + Vector2(0, 20)
	show_book(blast, tgt + ed * 9.0, 0.98, a, {"speed": 1.6, "start": 0.08, "kick": 0.10, "heat": 0.84 - 0.6 * RBMHeroFx.ramp(a, 0.06, 0.34), "erode": RBMHeroFx.ramp(a, 0.22, 0.80), "light": 0.95})
	var lights := []
	if t >= shot and t < shot + 0.3:
		lights.append([duel, 18.0, 90.0, Color(1.0, 0.72, 0.42), 1.5 * exp(-22.0 * (t - shot))])
	if a >= 0.0:
		lights.append([ground, 20.0, 110.0, Color(1.0, 0.30, 0.32), 1.8 * exp(-4.4 * a)])
	show_lights(light, lights, [[ground, 16.0 + 220.0 * (1.0 - exp(-5.0 * a)), 0.7 * exp(-6.0 * a)]] if a >= 0.0 else [], {"wave_col": Vector3(1.0, 0.3, 0.34)})
	if a >= 0.0:
		flecks(b_add, tgt, a, 0.7, 40, 29, 420.0, PALE, RED, Vector2(e.d).angle(), 1.5, 200.0, 1.3)
		petals(b_front, tgt, a, 1.4, 26, 37, 150.0, 1.0, 0.4)
		set_post({"flash": 0.05 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.08)), "chroma": 0.004 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.25))})
		view["shake"] += hit_shake(a, 9.0, 85.0, 0.35)
		ally_light(RBMHeroFx.env(a, 0.0, 0.03, 0.15, 0.45) * 0.8, RED, 0.0)
	ally_hits(t, evs, 1.0)
	# 銃口から上る硝煙
	var smoke := RBMHeroFx.env(t, shot + 0.05, shot + 0.2, back0 - 0.3, back0)
	if smoke > 0.0:
		for k in range(6):
			var q := fmod((t - shot) * 0.7 + RBMHeroFx.r(k, 51), 1.0)
			var p: Vector2 = Vector2(e.mouth) + Vector2(sin(t * 2.0 + k) * 2.5 - 4.0 * q, -26.0 * q)
			RBMHeroRooftop.glow(b_front, p, 2.0 + 5.0 * q, Color(0.62, 0.6, 0.68, 0.32 * smoke * sin(q * PI)))
	b_back.commit(); b_back_add.commit(); b_mid.commit(); b_add.commit(); b_front.commit()
