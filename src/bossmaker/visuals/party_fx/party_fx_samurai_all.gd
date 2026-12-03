extends RBMPartyFxBase
## 侍・風属性全体攻撃「旋風乱れ斬り」（2026-12-02 採用。試作 2026-11-30）: 体の動き（踏み込み→大きく薙ぐ→戻る）と命中・音は今の技のまま。
## 踏み込む間に足元から風の筋と木の葉が流れる → 薙いだ刀から大きな三日月の風の刃がボスを横に裂く
## → 命中と同時に、角度を変えた風の刃が4本、続けざまにボスを切り裂く（白い芯・薄緑の外側・切れ目の閃光）
## → 切り口から旋風が巻き起こってボスを包み、上へ昇りながらほどける。木の葉が舞い、足元に土ぼこりの輪。
## 色は侍の風（白・淡い青緑・淡い緑。今の侍の風と同じ系統）。時刻は rbm_samurai_all.gd（解放 0.52・命中 0.57・戻り 0.95・長さ 1.36）。

const REL := 0.52
const HIT := 0.57

## 侍の風の色（rbm_samurai_wind_finish.gd の色を段階にしたもの）
const R_WIND := ["#6f9a78", "#8fd0bd", "#bfe6d6", "#dcf0ea", "#f6fbf6", "#ffffff"]
const R_WIND_CORE := ["#bfe6d6", "#dcf0ea", "#f6fbf6", "#ffffff", "#ffffff", "#ffffff"]
## 続けて切り裂く風の刃: [遅れ, 角度（度、右上がりが負）, 長さ, ふくらみ]
const CUTS := [
	[0.0, -32.0, 120.0, 18.0],
	[0.05, 38.0, 112.0, -16.0],
	[0.10, -70.0, 100.0, 12.0],
	[0.155, 12.0, 126.0, -12.0],
]
const SWIRLS := 4

var main_out: RBMHeroFxRibbon
var main_core: RBMHeroFxRibbon
var cut_out: Array = []
var cut_core: Array = []
var swirl: Array = []
var b_back: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var b_leaf: RBMHeroFxBatch
var dust: ColorRect
var ring: ColorRect

const DUST := ["#2a241e", "#3a3229", "#4c4236", "#5d5244", "#6f6352", "#817461", "#938670", "#a5987f"]

## 何回も当たる攻撃: 大きな三日月（HIT）と続けざまの風の刃のうち初めの2本で小さな数字、最後の刃（HIT+0.155）で合計。
## 最後の刃の時刻は rbm_samurai_all.gd の命中（impact_time）と同じ値。
func hits() -> Array:
	return [HIT, HIT + float(CUTS[1][0]), HIT + float(CUTS[2][0])]

func strike_time() -> float:
	return HIT + float(CUTS[3][0])

func duration() -> float:
	return 1.36

func impact() -> float:
	return HIT

func _center() -> Vector2:
	return boss_chest + Vector2(0, 4)

func _build() -> void:
	b_back = batch(back)
	ring = ring_quad(back, ["#6f9a78", "#bfe6d6", "#f6fbf6", "#ffffff"], {"glow_col": Color("#8fd0bd"), "glow": 0.7})
	dust = blast_quad(back, DUST, DUST, {"amp": 14.0, "k": 0.08, "seed": 4.4, "glow": 0.0, "glow_r": 12.0})
	for i in range(SWIRLS):
		swirl.append(ribbon(mid, R_WIND, {"body": .5, "taper": .7, "skew": .3, "rough": .4, "rough_freq": 12.0, "streak": .7, "glow": .6, "glow_col": Vector3(.55, .85, .75), "seed": 3.0 + i * 1.7}))
	b_leaf = batch(front, false)
	main_out = ribbon(front, R_WIND, {"body": .62, "taper": .66, "skew": .45, "rough": .3, "rough_freq": 18.0, "streak": .55, "glow": 1.0, "glow_col": Vector3(.55, .9, .78), "seed": 1.0})
	main_core = ribbon(front, R_WIND_CORE, {"body": .38, "taper": .7, "skew": .45, "rough": .1, "streak": .3, "gain": 1.4, "glow": .5, "glow_col": Vector3(.85, 1., .95), "seed": 2.5})
	# 大きな三日月: 刀の高さの左下から、ボスの胸の前をふくらんで右へ
	var path := RBMHeroFx.bow(_center() + Vector2(-120, 26), _center() + Vector2(110, -20), -34.0, 40)
	main_out.set_path(path, 12.0)
	main_core.set_path(path, 4.0)
	for i in range(CUTS.size()):
		var c: Array = CUTS[i]
		var d := Vector2.from_angle(deg_to_rad(float(c[1])))
		var half := d * float(c[2]) * 0.5
		var p := RBMHeroFx.bow(_center() - half, _center() + half, float(c[3]), 28)
		var o := ribbon(front, R_WIND, {"body": .55, "taper": .7, "skew": .5, "rough": .25, "rough_freq": 20.0, "streak": .5, "glow": .9, "glow_col": Vector3(.55, .9, .78), "seed": 5.0 + i})
		var k := ribbon(front, R_WIND_CORE, {"body": .35, "taper": .75, "skew": .5, "rough": .08, "streak": .2, "gain": 1.5, "glow": .4, "glow_col": Vector3(.9, 1., .95), "seed": 7.0 + i})
		o.set_path(p, 6.5)
		k.set_path(p, 2.2)
		cut_out.append(o)
		cut_core.append(k)
	b_front = batch(front)

## 旋風の帯 i の形（ボスを包む楕円の一部。上へ昇りながら回る）
func _swirl_path(i: int, a: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var c := boss_foot + Vector2(0, -8.0 - float(i) * 22.0 - a * 50.0)
	var rx := 54.0 + float(i) * 8.0 + a * 30.0
	var ry := 12.0 + float(i) * 2.0
	var start := a * (7.0 + float(i)) + float(i) * 1.9
	var sweep := 3.6
	for k in range(25):
		var th := start + sweep * float(k) / 24.0
		pts.append(c + Vector2(cos(th) * rx, sin(th) * ry - float(k) * 0.9))
	return pts

func _leaf(b: RBMHeroFxBatch, p: Vector2, ang: float, size_: float, c: Color) -> void:
	var d := Vector2.from_angle(ang) * size_
	var n := d.orthogonal() * 0.45
	b.quad(p - d, p - n * 0.6, p + d, p + n, c, c.darkened(0.25), c, c.lightened(0.15))

func _step(t: float) -> void:
	for b in [b_back, b_front, b_leaf]:
		(b as RBMHeroFxBatch).reset()
	var white := Color("#ffffff")
	var frost := Color("#dcf0ea")
	var teal := Color("#8fd0bd")
	var main := Color("#aac68e")
	var deep := Color("#48624a")
	var land := _center() + Vector2(-60, 10)
	# 踏み込み: 侍の通り道に風の筋
	var dash := RBMHeroFx.ramp(t, 0.065, REL - 0.07)
	if t < REL + 0.06:
		var me := actor_home.lerp(Vector2(land.x, boss_foot.y), dash)
		for i in range(12):
			var q := fmod(t * 3.4 + RBMHeroFx.r(i, 11), 1.0)
			var p := actor_home.lerp(me, 1.0 - q * 0.7) + Vector2(0, -4.0 - 34.0 * RBMHeroFx.r(i, 12))
			b_front.streak(p - Vector2(18.0 + 10.0 * RBMHeroFx.r(i, 13), 0), p, 1.2, Color(frost, 0.75 * (1.0 - q) * dash), Color(teal, 0.0))
		inward(b_front, land + Vector2(10, -24), t, 14, 21, 4.0, 40.0, 1.2, Color(frost, 0.8), RBMHeroFx.env(t, 0.25, 0.35, REL - 0.02, REL + 0.02), 2.4)
	# 大きな三日月の刃
	var e := t - REL
	var on := e >= 0.0 and e < 0.42
	show_ribbon(main_out, on)
	show_ribbon(main_core, on)
	if on:
		var head := RBMHeroFx.ramp(e, 0.0, 0.06)
		var tail := RBMHeroFx.ramp(e, 0.07, 0.3)
		var fade := 1.0 - RBMHeroFx.ramp(e, 0.18, 0.42)
		sp(main_out, {"head": head, "tail": tail * 0.92, "flow": e * 4.0, "fade": fade})
		sp(main_core, {"head": head, "tail": tail, "flow": e * 5.0, "fade": fade * (1.0 - RBMHeroFx.ramp(e, 0.1, 0.26))})
		if e < 0.08:
			set_post({"flash": 0.14 * (1.0 - e / 0.08), "flash_col": frost})
	# 続けて切り裂く4本の刃（切れ目に白い閃光）
	var a := t - HIT
	for i in range(CUTS.size()):
		var c: Array = CUTS[i]
		var ce := a - float(c[0])
		var con := ce >= 0.0 and ce < 0.22
		show_ribbon(cut_out[i], con)
		show_ribbon(cut_core[i], con)
		if con:
			var head := RBMHeroFx.ramp(ce, 0.0, 0.035)
			var tail := RBMHeroFx.ramp(ce, 0.04, 0.16)
			var fade := 1.0 - RBMHeroFx.ramp(ce, 0.1, 0.22)
			sp(cut_out[i], {"head": head, "tail": tail, "flow": ce * 5.0, "fade": fade})
			sp(cut_core[i], {"head": head, "tail": tail, "flow": ce * 6.0, "fade": fade})
		if ce >= 0.0 and ce < 0.2:
			var d := Vector2.from_angle(deg_to_rad(float(c[1])))
			star(b_front, _center() + d * (RBMHeroFx.r(i, 31) - 0.5) * 20.0, RBMHeroFx.env(ce, 0.0, 0.015, 0.04, 0.16), 6, 41 + i, 30.0, 2.6, [white, frost, teal])
			sparks(b_front, _center(), ce, 0.3, 8, 51 + i * 9, 170.0, white, teal, deg_to_rad(float(c[1])), 0.5, 60.0, 1.3)
			sparks(b_front, _center(), ce, 0.3, 8, 61 + i * 9, 170.0, white, teal, deg_to_rad(float(c[1])) + PI, 0.5, 60.0, 1.3)
			if ce < 0.1:
				view["shake"] = Vector2(view["shake"]) + hit_shake(ce, 7.0, 110.0, 0.1)
	if a >= 0.0:
		set_post({"flash": 0.32 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.1)), "flash_col": Color(0.92, 1.0, 0.96)})
		view["shake"] = Vector2(view["shake"]) + hit_shake(a, 12.0, 95.0, 0.3)
		view["dim"] = 0.2 * (1.0 - RBMHeroFx.ramp(a, 0.25, 0.7))
		view["dim_col"] = Color(0.02, 0.06, 0.05)
		if a < 0.8:
			show_ring(ring, boss_foot + Vector2(0, 2), a, 0.6, 140.0, 4.0, 7.0, 0.012)
		else:
			ring.visible = false
		# 足元の土ぼこり
		if a < 0.7:
			var data := blobs(boss_foot + Vector2(0, -6), a * 0.8, 12, 71, 70.0, 8.0, 12.0, 6.0, 0.0, 0.0, 6.0)
			show_blast(dust, data, a, {"flow": a * 0.3, "cool": 0.0, "erode": RBMHeroFx.ramp(a, 0.1, 0.6), "fade": (1.0 - RBMHeroFx.ramp(a, 0.3, 0.7)) * 0.35, "erode_noise": 0.6, "tone_cap": 0.7})
		else:
			dust.visible = false
		refract_wave(_center(), a, 0.35, 110.0, 8.0, 0.008)
	else:
		ring.visible = false
		dust.visible = false
	# 旋風: 切り口から巻き起こってボスを包み、上へ昇りながらほどける
	for i in range(SWIRLS):
		var se := a - 0.08 - float(i) * 0.04
		var son := se >= 0.0 and se < 0.62
		show_ribbon(swirl[i], son)
		if son:
			var u := se / 0.62
			(swirl[i] as RBMHeroFxRibbon).set_path(_swirl_path(i, u), 5.0 - float(i) * 0.6)
			sp(swirl[i], {"head": RBMHeroFx.ramp(se, 0.0, 0.12), "tail": RBMHeroFx.ramp(se, 0.18, 0.6), "flow": se * 3.0, "fade": 0.9 * (1.0 - RBMHeroFx.ramp(se, 0.3, 0.62))})
	# 木の葉: 踏み込みで流れ、旋風で舞い上がって散る
	var leaves := RBMHeroFx.env(t, 0.1, 0.3, 1.05, 1.32)
	if leaves > 0.0:
		for i in range(16):
			var q := fmod(t * 0.9 + RBMHeroFx.r(i, 81), 1.0)
			var p: Vector2
			if a < 0.0:
				p = actor_home.lerp(land, RBMHeroFx.r(i, 82)) + Vector2(q * 60.0, -10.0 - 40.0 * RBMHeroFx.r(i, 83) + sin(t * 6.0 + i) * 6.0)
			else:
				var th := a * (5.0 + 2.0 * RBMHeroFx.r(i, 84)) + RBMHeroFx.r(i, 85) * TAU
				var rr := 30.0 + 50.0 * RBMHeroFx.r(i, 86) + a * 50.0
				p = boss_foot + Vector2(cos(th) * rr, -20.0 - a * 90.0 * RBMHeroFx.r(i, 87) + sin(th) * rr * 0.25 - 30.0 * RBMHeroFx.r(i, 88))
			var lc := main if i % 3 else Color("#c8d88e")
			_leaf(b_leaf, p, t * 8.0 + i, 3.0, Color(lc, leaves * 0.95))
	# 風の名残の細い筋
	if a > 0.15 and a < 0.75:
		for i in range(8):
			var q := RBMHeroFx.ramp(a, 0.15 + float(i) * 0.03, 0.55 + float(i) * 0.03)
			if q <= 0.0 or q >= 1.0:
				continue
			var th := RBMHeroFx.r(i, 91) * TAU
			var p := _center() + Vector2(cos(th), sin(th) * 0.5) * (20.0 + q * 110.0)
			var dd := Vector2(-sin(th), cos(th) * 0.5).normalized()
			b_front.streak(p, p - dd * 26.0, 1.2, Color(frost, 0.7 * sin(q * PI)), Color(teal, 0.0))
	for b in [b_back, b_front, b_leaf]:
		(b as RBMHeroFxBatch).commit()
