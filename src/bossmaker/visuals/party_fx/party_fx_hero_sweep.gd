extends RBMPartyFxBase
## 勇者・紅蓮薙ぎ（2026-12-02 採用: 試作の案C。ユーザー「全体攻撃はまだ改善必要だから作り直して」）。動きは rbm_hero_sweep.gd。
## 中ほどまで駆け込む → 剣を引くと手元から剣先へ火が走る → 振りかぶって大きく払う（剣先の弧に炎）
## → 払った剣先から、地を這う炎の大波が走る（波の先は前へ倒れ込み、通った地面は燃えて炎が立つ。アニメの「水のように流れる炎」）
## → 0.49（強い当たりの音）大波がボスにぶつかって炎が高く立ち昇る → 波はボスを越えて消え、燃えた地面も燃え尽きる。
## 炎は party_fx_flame.gdshader（第5版の炎）。

const REL := 0.33
const WAVE := 0.36
const HIT := 0.49
## 大波の先頭の炎: [前後の差, 奥行きの差（負＝ボスの後ろ）, 角度, 長さ, 太さの半分]
const CREST := [[0, -8, 52, 68, 12], [-6, 6, 47, 62, 12], [-13, -2, 42, 60, 11], [-21, 8, 36, 54, 11], [-30, -10, 30, 52, 10], [-40, 3, 24, 46, 10], [-52, -6, 18, 40, 9], [-64, 6, 12, 34, 8]]
## ぶつかった所で立ち昇る炎: [横の差, 奥行きの差, 角度, 長さ]
const SPLASH := [[-26, -6, -14, 104], [-11, -9, -4, 128], [4, -5, 6, 122], [17, -8, 14, 98], [30, -4, 24, 74], [-4, 5, 2, 52], [20, 7, 12, 46]]

var q_back: ColorRect
var q_mid: ColorRect
var q_blade: ColorRect
var b_glow: RBMHeroFxBatch
var b_under_glow: RBMHeroFxBatch
var _trail: Array = []
var _prev_t := -1.0
var _prev_mouth := Vector2.ZERO
var _prev_hand := Vector2.ZERO
var _vel := Vector2.ZERO
var _x0 := INF
var _y0 := 0.0

func duration() -> float:
	return 1.12

func impact() -> float:
	return HIT

func _build() -> void:
	b_under_glow = batch(under)
	q_back = flame_quad(under, {"seed": 1.0})
	q_mid = flame_quad(mid, {"seed": 2.0})
	b_glow = batch(mid)
	q_blade = flame_quad(front, {"seed": 3.0})

## 大波の先頭の横の位置（時刻 t）。ボスにぶつかった後は遅くなり、ボスを越えて消える
func _front_x(t: float) -> float:
	var bx := boss_foot.x - 8.0
	var v1 := (bx - _x0) / (HIT - WAVE)
	if t <= HIT:
		return _x0 + v1 * maxf(t - WAVE, 0.0)
	return minf(bx + v1 * 0.5 * (t - HIT), boss_foot.x + 96.0)

## 大波の先頭が横の位置 x を通った時刻
func _pass_time(x: float) -> float:
	var bx := boss_foot.x - 8.0
	var v1 := (bx - _x0) / (HIT - WAVE)
	if x <= bx:
		return WAVE + (x - _x0) / v1
	return HIT + (x - bx) / (v1 * 0.5)

func _ground_y(x: float) -> float:
	return lerpf(_y0, boss_foot.y, clampf((x - _x0) / maxf(boss_foot.x - _x0, 1.0), 0.0, 1.0)) + 2.0

func _step(t: float) -> void:
	for b in [b_glow, b_under_glow]:
		(b as RBMHeroFxBatch).reset()
	var c5 := col(5)
	var c6 := col(6)
	var c7 := col(7)
	if _prev_t >= 0.0 and t > _prev_t and mouth != Vector2.ZERO and _prev_mouth != Vector2.ZERO:
		_vel = _vel.lerp((mouth - _prev_mouth) / (t - _prev_t), 0.35)
	_vel *= 0.92
	var back: Array = []
	var front_: Array = []
	var blade: Array = []
	if t > 0.05 and t < 0.26:
		embers(b_glow, Rect2(hero + Vector2(-24, -6), Vector2(30, 8)), t, 8, 11, 40.0, c6, 1.0, 1.5, 6.0)
	# ---- 剣が燃える: 剣を引くと手元から剣先へ火が走り、振りかぶると大きく燃える ----
	var fire := RBMHeroFx.ramp(t, 0.2, 0.28)
	var size_ := 1.0 + 0.5 * RBMHeroFx.env(t, 0.27, 0.3, 0.36, 0.44)
	blade_flames(blade, t, fire, size_, _vel, 1.0 - RBMHeroFx.ramp(t, 0.52, 0.68))
	# ---- 地を這う炎の大波 ----
	if t >= WAVE and _x0 == INF:
		_x0 = (mouth.x if mouth != Vector2.ZERO else hero.x + 24.0)
		_y0 = hero.y
	if _x0 != INF:
		var xf := _front_x(t)
		var wp := 1.0 - RBMHeroFx.ramp(t, 0.6, 0.8)
		var rise_in := RBMHeroFx.ramp(t, WAVE, WAVE + 0.05)
		var a := t - HIT
		var splash := RBMHeroFx.env(a, 0.0, 0.03, 0.08, 0.2) if a >= 0.0 else 0.0
		# 先頭: 前へ倒れ込む炎（先は上へ戻る）
		if wp > 0.0:
			for k in range(CREST.size()):
				var c: Array = CREST[k]
				var x := xf + float(c[0])
				if x < _x0:
					continue
				var behind := float(c[1]) < 0.0
				var base := Vector2(x, _ground_y(x) + float(c[1]))
				flame(back if behind else front_, base, float(c[2]) - 18.0 * splash, float(c[3]) * rise_in * wp * (1.0 + 0.3 * splash), float(c[4]), 1.15 * wp, 10.0 + float(k), -0.32)
		# 通った地面が燃える（はじめは波の向きへなびき、だんだん真上へ）
		var n := int((boss_foot.x + 96.0 - _x0) / 9.0)
		for j in range(n):
			var x := _x0 + 9.0 * float(j)
			var pt := _pass_time(x)
			var age := t - pt
			if age < 0.0 or age > 0.44:
				continue
			var life := 1.0 - age / 0.44
			var behind := j % 2 == 0
			var base := Vector2(x + 4.0 * RBMHeroFx.r(j, 7), _ground_y(x) + (-7.0 if behind else 5.0))
			var ang := 30.0 * (1.0 - RBMHeroFx.ramp(age, 0.0, 0.2)) + (RBMHeroFx.r(j, 9) - 0.5) * 14.0
			var near_boss := 1.0 - clampf(absf(x - boss_foot.x) / 60.0, 0.0, 1.0)
			flame(back if behind else front_, base, ang, (24.0 + 16.0 * RBMHeroFx.r(j, 11)) * RBMHeroFx.burst(age, 14.0) * pow(life, 0.6) * (1.0 + 0.4 * near_boss), 7.5, 1.05 * life, 30.0 + float(j))
		# ---- 当たり: 大波がボスにぶつかって炎が高く立ち昇る ----
		if a >= 0.0:
			if a < 0.08:
				set_post({"flash": 0.22 * (1.0 - a / 0.08), "flash_col": Color(1, 0.9, 0.75)})
			view["shake"] = hit_shake(a, 12.0, 92.0, 0.32)
			var burnout := RBMHeroFx.ramp(a, 0.22, 0.55)
			for k in range(SPLASH.size()):
				var s: Array = SPLASH[k]
				if burnout >= 1.0:
					break
				var sa := a - 0.012 * float(k)
				if sa < 0.0:
					continue
				var behind := float(s[1]) < 0.0
				var base := Vector2(boss_foot.x + float(s[0]), boss_foot.y + float(s[1]) - 30.0 * burnout * burnout)
				var ang := float(s[2]) + 22.0 * (1.0 - RBMHeroFx.ramp(sa, 0.0, 0.16))
				flame(back if behind else front_, base, ang, float(s[3]) * RBMHeroFx.burst(sa, 14.0) * (1.0 - 0.45 * burnout), 14.0 * (1.0 - 0.3 * burnout), 1.2 * (1.0 - 0.75 * burnout), 50.0 + float(k), -signf(ang) * 0.2)
			for k in range(12):
				var born := 0.05 + float(k) * 0.025
				var pa := a - born
				if pa < 0.0 or pa > 0.34:
					continue
				var u2 := pa / 0.34
				var x1 := (RBMHeroFx.r(k, 61) - 0.3) * 90.0
				flame(back if k % 3 != 0 else front_, Vector2(boss_foot.x + x1, boss_foot.y - 60.0 - pa * 230.0), x1 * 0.2, 18.0 * (1.0 - u2) + 4.0, 5.5 * (1.0 - 0.6 * u2), 0.95 * (1.0 - u2), 70.0 + float(k))
			disc(b_under_glow, boss_foot + Vector2(0, -30), 60.0 * (1.0 - RBMHeroFx.ramp(a, 0.15, 0.55)), 40.0, Color(1.0, 0.55, 0.2, 0.3), Color(1.0, 0.3, 0.08, 0.0), 22)
			sparks(b_glow, boss_chest + Vector2(-6, 10), a, 0.45, 26, 81, 300.0, c7, c5, -0.35, 1.3, 220.0, 1.6)
			embers(b_glow, Rect2(boss_foot + Vector2(-100, -180), Vector2(200, 180)), t, 28, 91, 150.0, c6, RBMHeroFx.env(a, 0.1, 0.25, 0.5, 0.63), 1.8, 12.0)
		# 波の通り道の地面の光（暖かい照り返し）
		if wp > 0.0:
			disc(b_under_glow, Vector2(xf - 20.0, _ground_y(xf) - 6.0), 46.0, 14.0, Color(1.0, 0.5, 0.15, 0.22 * wp * rise_in), Color(1.0, 0.3, 0.05, 0.0), 18)
	show_flames(q_back, back, t)
	show_flames(q_mid, front_, t)
	show_flames(q_blade, blade, t)
	for b in [b_glow, b_under_glow]:
		(b as RBMHeroFxBatch).commit()
	_prev_t = t
	_prev_mouth = mouth
	_prev_hand = hand
