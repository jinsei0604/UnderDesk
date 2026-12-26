extends RBMGentlemanFxLayer
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）
## 異形紳士・覚醒後の単体「裂け目の二発」のエフェクト（2026-11-23 強化。動き・時刻は rbm_gentleman_vfx.gd のまま）。
## 世界が深紅の黒に沈み、相手のまわりの闇に赤い目が開く → 二丁の銃身の先に空間の裂け目が開き、撃ち込んだ弾が相手のそばの
## 裂け目から飛び出す（1発目は斜め上から、2発目は真横から）→ 2発目が当たると深紅の墨の大きな弾け・足元の割れ目・二重の衝撃の輪・
## 屈折・火花・花びら。

const EYES := [Vector2(-46, -52), Vector2(-24, -70), Vector2(30, -66), Vector2(52, -40), Vector2(-56, -16), Vector2(58, -8)]

var b_back: RBMHeroFxBatch
var b_back_add: RBMHeroFxBatch
var b_mid: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var blast: ColorRect
var small: ColorRect
var light: ColorRect
var kit: Dictionary
var gust: ColorRect
var rk: RBMFxSprites

func _build() -> void:
	light = light_quad(back, 112.0, {"wall": 0.5})
	gust = wave_quad(back, ["#30060f", "#701222", "#d23446", "#ffa79c", "#fff0ea"], {"seed": 1.4, "gaps": .5})
	kit = boom_kit("burst_a", RBMFxBook.GUNFIRE, RBMFxBook.INKSMOKE, {"seed": 5.0, "slab": "slab_slam", "rock": RBMFxBook.COBBLE, "halo_col": Vector3(1.0, 0.22, 0.28), "lit": Vector3(1.0, 0.45, 0.42)})
	b_back = batch(back, false)
	b_back_add = batch(back)
	b_mid = batch(mid, false)
	small = pop_quad(back, 1, RBMFxBook.GUNFIRE, RBMFxBook.INKSMOKE, {"halo": .9, "halo_col": Vector3(1.0, 0.22, 0.28)})
	blast = book_quad(back, "air_b", RBMFxBook.GUNFIRE, RBMFxBook.INKSMOKE, {"seed": 6.0, "halo": .8, "halo_col": Vector3(1.0, 0.22, 0.28)})
	rk = rock_layer(front, RBMFxBook.COBBLE, RBMFxBook.GUNFIRE)
	b_add = batch(front)
	b_front = batch(front, false)

func _step(t: float) -> void:
	b_back.reset(); b_back_add.reset(); b_mid.reset(); b_add.reset(); b_front.reset(); rk.reset()
	var lights := []
	var evs: Array = shots()
	var imp := impact()
	var a := t - imp
	var tgt := chest_of(0)
	var tf := foot_of(0)
	var first: float = evs[0].time if not evs.is_empty() else 1.3
	var first_hit: float = evs[0].hit if not evs.is_empty() else imp
	view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [first - 0.4, 0.3], [first_hit - 0.3, 0.45], [imp + 0.06, 0.3], [imp + 1.2, 0.15], [imp + 1.8, 0.0]])
	view["dim_col"] = Color(0.05, 0.0, 0.02)
	set_post({"vig": 0.2 + 0.4 * RBMHeroFx.env(t, first - 0.5, first, imp + 0.3, imp + 1.6), "vig_col": Vector3(.18, .0, .03), "vig_r": .3})
	# 相手のまわりの闇に赤い目が開く → 終わると閉じる
	for i in range(EYES.size()):
		var open := RBMHeroFx.env(t, first + 0.1 + 0.07 * i, first + 0.25 + 0.07 * i, imp - 0.05, imp + 0.1)
		eyes(b_add, tf + EYES[i], open * (0.6 + 0.4 * absf(sin(t * 3.0 + i))), 0.9 + 0.2 * (i % 3))
	# 二発: 銃身の先の裂け目 → 相手のそばの裂け目から当たる
	var hit_evs: Array = []
	for e in evs:
		hit_evs.append_array(draw_shot(e, t, b_add, b_front, b_mid, 1.0 if int(e.index) == 0 else 1.15))
	ally_hits(t, hit_evs, 1.0)
	# 1発目が当たる: 小さな深紅の弾け
	if not evs.is_empty():
		var a1 := t - first_hit
		show_pop(small, tgt, 0.72, a1, {"life": 0.62, "speed": 1.7, "start": 0.08, "heat": 0.82 - 0.6 * RBMHeroFx.ramp(a1, 0.06, 0.3)})
		if a1 >= 0.0:
			lights.append([tf + Vector2(0, 3), 18.0, 70.0, Color(1.0, 0.30, 0.32), 1.3 * exp(-6.0 * a1)])
		view["shake"] += hit_shake(a1, 5.0, 90.0, 0.25)
	# 2発目（最後の一撃）: 深紅の墨の大きな弾け・足元の割れ目・二重の衝撃の輪・屈折・火花・花びら
	var ground := tf + Vector2(0, 3)
	var out2 := 1.0 - RBMHeroFx.ramp(a, 1.0, 1.6)
	show_book(blast, tgt + Vector2(-6, -4), 1.08, a, {"speed": 1.45, "start": 0.08, "kick": 0.12, "heat": 0.80 - 0.52 * RBMHeroFx.ramp(a, 0.08, 0.42), "erode": RBMHeroFx.ramp(a, 0.24, 0.9), "light": 0.95})
	show_kit(kit, ground, 1.36, a, {"life": 1.0, "out": out2, "dust": 1.05, "speed": 1.3, "heat": 0.80, "cool": 0.75, "slab_unit": 0.8})
	show_wave(gust, ground, a, {"reach": 270.0, "speed": 4.4, "life": 0.65, "trail": 56.0, "lead": 2.8})
	if a >= 0.0:
		debris(rk, null, ground, a, 14, 71, {"speed": 170.0, "up": 330.0, "size": 8.0, "life": 0.9, "area": Vector2(24, 8)})
		lights.append([ground, 26.0, 140.0, Color(1.0, 0.32, 0.34), 1.8 * exp(-3.6 * a) + 0.3 * exp(-1.0 * a) * out2])
	show_lights(light, lights, [[ground, 30.0 + 380.0 * (1.0 - exp(-3.4 * a)), 0.9 * exp(-4.0 * a)]] if a >= 0.0 else [], {"wave_col": Vector3(1.0, 0.3, 0.34)})
	if a >= 0.0:
		flecks(b_add, tgt, a, 0.9, 54, 47, 580.0, PALE, RED, 0.0, TAU, 160.0, 1.4)
		ally_light(RBMHeroFx.env(a, 0.0, 0.04, 0.2, 0.6), RED, 0.0)
		set_post({"flash": 0.05 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.1)), "chroma": 0.005 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.3))})
		view["shake"] += hit_shake(a, 12.0, 80.0, 0.45)
	petals(b_front, tgt, a, 1.8, 50, 53, 200.0, 1.0, 0.5)
	b_back.commit(); b_back_add.commit(); b_mid.commit(); b_add.commit(); b_front.commit(); rk.commit()
