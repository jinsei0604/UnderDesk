extends RBMPartyFxBase
## 老執事・氷属性全体魔法「氷嵐」（2026-12-02 採用。試作 2026-11-30）: 体の動き（手をかざす）と命中・音は今の技のまま。
## 手元に雪の結晶が集まり、ボスの頭上と足元に氷の魔法陣が開く → 解放で頭上の陣から氷の槍が斜めに降り注ぐ
## （当たるたびに冷気の火花と破片）→ 命中で足元から氷の棘の群れが突き上がる（白い閃光・冷気）→ 棘が砕けて破片と冷気の霧、雪。
## 時刻は rbm_butler_storm.gd（解放 0.56・命中 0.82・長さ 1.40）。
## 第3版（2026-11-30 夜 ユーザー「音が合ってない・氷の見た目もそれほど変わってない」）: 重い着弾の音（0.82）で、ボスの足元から
## ギザギザの氷の破片が扇形に一気に噴き上がる（大きい破片はボスの後ろ・小さい破片は手前、セル調の2段の色・白い縁・にじむ光）＋
## 段の色の冷気の爆発（ボスの後ろ）→ 着弾の音が消えるころ（1.02）に ice_end（砕ける音）を鳴らし、その音に合わせて砕け散る。

const REL := 0.56
const HIT := 0.82
const SPEARS := 18

var b_back: RBMHeroFxBatch
var b_back_ice: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var b_ice: RBMHeroFxBatch
var b_glow: RBMHeroFxBatch
var mist: ColorRect

## 噴き上がる氷の破片: [角度（上=0・右が正、度）, 長さ, 太さの半分, 1 ＝ボスの後ろ / 0 ＝手前]
const FAN := [
	[-64, 96, 13, 1], [-42, 124, 15, 1], [-20, 142, 16, 1], [2, 156, 17, 1], [22, 136, 15, 1], [44, 112, 14, 1], [66, 88, 12, 1],
	[-80, 52, 10, 0], [-56, 40, 9, 0], [58, 44, 9, 0], [80, 54, 10, 0], [-26, 30, 9, 0], [30, 28, 8, 0]]
## 着弾から砕けるまでの秒（重い着弾の音が小さくなるころ。ここで ice_end を鳴らす）
const SHATTER_AT := 0.2

const MIST := ["#20304a", "#2b3f5e", "#385071", "#456184", "#557396", "#6886a8", "#7d9aba", "#93aecb"]

func duration() -> float:
	return 1.4

func impact() -> float:
	return HIT

func _hand() -> Vector2:
	return actor_home + Vector2(12, -34)

func _build() -> void:
	# 冷気の霧はボスの後ろ（ボスを白く覆わない）。結晶はその上
	mist = blast_quad(under, ICE_BLAST, ICE_BLAST, {"amp": 26.0, "k": 0.06, "seed": 5.5, "glow": 0.5, "glow_col": Vector3(0.45, 0.8, 1.0), "glow_r": 30.0})
	b_back_ice = batch(under, false)
	b_back = batch(under)
	b_ice = batch(front, false)
	b_glow = batch(front)
	b_front = batch(front)

## 魔法陣: 二重の円・六芒星・小さな文字の刻み。回りながら開く
func _circle(b: RBMHeroFxBatch, c: Vector2, r: float, squash: float, open: float, rot: float, a: float) -> void:
	if open <= 0.0:
		return
	var c5 := col(5)
	var c6 := col(6)
	var rr := r * open
	circle_line(b, c, rr, 1.6, Color(c6, 0.85 * a), 40, squash)
	circle_line(b, c, rr * 0.82, 1.0, Color(c5, 0.7 * a), 36, squash)
	for k in range(2):
		var prev := Vector2.ZERO
		for j in range(4):
			var th := rot + float(k) * PI / 3.0 + float(j) * TAU / 3.0
			var p := c + Vector2(cos(th) * rr * 0.8, sin(th) * rr * 0.8 * squash)
			if j > 0:
				b.line(prev, p, 1.2, Color(c6, 0.75 * a), Color(c6, 0.75 * a))
			prev = p
	for k in range(18):
		var th := rot * -1.4 + float(k) * TAU / 18.0
		var p := c + Vector2(cos(th) * rr * 0.91, sin(th) * rr * 0.91 * squash)
		b.dot_px(p, 1.0, Color(col(7), 0.8 * a))

## 何回も当たる攻撃: 降り注ぐ氷の槍のうち4本（0・4・8・12本目、どれも着弾より前）で小さな数字、着弾（命中 0.82）で合計
func hits() -> Array:
	return [_spear_time(0), _spear_time(4), _spear_time(8), _spear_time(12)]

## 氷の槍 i: 頭上の陣から相手へ斜めに落ちる（到着の時刻を返す）
func _spear_time(i: int) -> float:
	return REL + 0.02 + float(i) * 0.0185

func _spear_target(i: int) -> Vector2:
	return boss_chest + Vector2((RBMHeroFx.r(i, 21) - 0.5) * 60.0, (RBMHeroFx.r(i, 22) - 0.3) * 40.0)

func _step(t: float) -> void:
	for b in [b_back, b_back_ice, b_front, b_ice, b_glow]:
		(b as RBMHeroFxBatch).reset()
	var c3 := col(3)
	var c4 := col(4)
	var c5 := col(5)
	var c6 := col(6)
	var c7 := col(7)
	var ice_light := Color("#e6f6ff")
	var ice_mid := Color("#8cc8ff")
	var ice_dark := Color("#2f6fc0")
	var sky := boss_chest + Vector2(-26, -96)
	# 冷え込み: 少しずつ青く暗く
	var cold := RBMHeroFx.ramp(t, 0.1, REL) * (1.0 - RBMHeroFx.ramp(t, HIT + 0.2, 1.4))
	view["dim"] = 0.26 * cold
	view["dim_col"] = Color(0.02, 0.05, 0.12)
	# 手元に雪の結晶が集まる
	var gather := RBMHeroFx.env(t, 0.08, 0.2, REL - 0.04, REL)
	if gather > 0.0:
		inward(b_glow, _hand(), t, 16, 31, 4.0, 40.0, 1.2, Color(c6, 0.9), gather, 2.0)
		star(b_glow, _hand(), 0.35 * gather, 6, 33, 10.0, 1.6, [c7, c6])
	# 魔法陣（頭上と足元）
	var open := RBMHeroFx.ramp(t, 0.18, REL)
	var fade := 1.0 - RBMHeroFx.ramp(t, HIT + 0.05, HIT + 0.4)
	_circle(b_glow, sky, 70.0, 0.3, open, t * 1.6, fade)
	_circle(b_back, boss_foot + Vector2(0, 2), 64.0, 0.28, open, -t * 1.2, fade)
	# 氷の槍が降り注ぐ
	var dir := (boss_chest - sky).normalized()
	for i in range(SPEARS):
		var at := _spear_time(i)
		var to := _spear_target(i)
		var from := to + Vector2(-30.0 - 24.0 * RBMHeroFx.r(i, 23), -106.0 + (RBMHeroFx.r(i, 24) - 0.5) * 14.0)
		var fl := 0.16
		var q := (t - (at - fl)) / fl
		if q >= 0.0 and q < 1.0:
			var p := from.lerp(to, q * q)
			var d := (to - from).normalized()
			var size := 1.5 + 0.6 * RBMHeroFx.r(i, 25)
			b_glow.streak(p - d * (40.0 * size), p, 3.0 * size, Color(c6, 0.0), Color(c6, 0.0))
			b_glow.streak(p, p - d * (34.0 * size), 2.4 * size, Color(c6, 0.6), Color(c4, 0.0))
			crystal(b_ice, p - d * 18.0 * size, d, 24.0 * size, 4.2 * size, ice_light, ice_mid, ice_dark, Color(1, 1, 1, 0.9))
		var ha := t - at
		if ha >= 0.0 and ha < 0.3:
			var k := 1.0 - ha / 0.3
			disc(b_glow, to, 4.0 + 12.0 * RBMHeroFx.burst(ha, 10.0), (4.0 + 12.0 * RBMHeroFx.burst(ha, 10.0)) * 0.8, Color(c6, 0.6 * k), Color(c5, 0.0), 12)
			shards(b_ice, to, ha, 0.3, 4, 40 + i * 3, 90.0, 2.5, ice_light, ice_dark, 260.0, -PI * 0.5 - dir.angle() * 0.0, TAU)
			if ha < 0.12:
				view["shake"] = Vector2(view["shake"]) + hit_shake(ha, 3.0, 98.0, 0.12)
	# 命中: 足元から氷の棘の群れが突き上がる
	var a := t - HIT
	if a >= 0.0:
		set_post({"flash": 0.45 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.12)), "flash_col": Color(0.85, 0.95, 1.0)})
		view["shake"] = Vector2(view["shake"]) + hit_shake(a, 14.0, 95.0, 0.32)
		_fan(t, a)
		star(b_glow, boss_chest, RBMHeroFx.env(a, 0.0, 0.02, 0.05, 0.22), 12, 81, 60.0, 4.0, [c7, c6, c5])
		sparks(b_glow, boss_chest, a, 0.5, 26, 91, 180.0, c7, c5, -PI * 0.5, TAU, 120.0, 1.6)
		circle_line(b_back, boss_foot + Vector2(0, 3), 10.0 + 140.0 * RBMHeroFx.burst(a, 7.0), 2.0 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.5)), Color(c6, 0.8 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.5))), 40, 0.28)
		# 冷気の霧と雪
		if a < 0.58:
			# 段の色の冷気の爆発（ボスの後ろで外へ噴き出す）
			var fc := boss_foot + Vector2(0, -10)
			var data := blobs(fc, a, 22, 101, 110.0, 46.0, 26.0, 40.0, 0.4, 0.0, 9.0)
			show_blast(mist, data, a, {"flow": a * 0.2, "cool": RBMHeroFx.ramp(a, 0.1, 0.4) * 0.3, "erode": RBMHeroFx.ramp(a, 0.1, 0.4), "fade": (1.0 - RBMHeroFx.ramp(a, 0.18, 0.4)) * 0.85, "erode_noise": 0.4, "tone_cap": 0.9,
				"polar": 1.0, "detail": 0.6, "lump_scale": 0.7, "radial_heat": 0.3, "heat_center": w(fc), "heat_radius": 150.0 * RBMHeroFx.burst(a, 8.0)})
		else:
			mist.visible = false
		refract_wave(boss_foot + Vector2(0, -20), a, 0.4, 120.0, 7.0, 0.008)
	else:
		mist.visible = false
	var snow := RBMHeroFx.ramp(t, REL, HIT) * (1.0 - RBMHeroFx.ramp(t, 1.2, 1.4))
	if snow > 0.0:
		for i in range(26):
			var q := fmod(t * 0.6 + RBMHeroFx.r(i, 111), 1.0)
			var p := boss_chest + Vector2((RBMHeroFx.r(i, 112) - 0.5) * 220.0 + sin(t * 2.0 + i) * 8.0, -110.0 + q * 150.0)
			b_glow.dot_px(p, 1.0 + float(i % 2), Color(c7, 0.8 * snow * sin(q * PI)))
	for b in [b_back, b_back_ice, b_front, b_ice, b_glow]:
		(b as RBMHeroFxBatch).commit()

## 命中: 氷の破片の扇形の噴き上がり → 砕ける（a = 命中からの秒）
func _fan(t: float, a: float) -> void:
	var foot := boss_foot + Vector2(0, 2)
	cue_at(t, HIT + SHATTER_AT, "ice_end", -2.0)
	# 根元の氷の板
	var floor_a := RBMHeroFx.ramp(a, 0.0, 0.03) * (1.0 - RBMHeroFx.ramp(a, SHATTER_AT, SHATTER_AT + 0.25))
	ice_floor(b_back_ice, b_back, foot + Vector2(0, 2), 90.0 * RBMHeroFx.burst(a, 16.0), 0.26, floor_a, 31)
	var sa := a - SHATTER_AT
	for k in range(FAN.size()):
		var f: Array = FAN[k]
		var behind := int(f[3]) == 1
		var fill: RBMHeroFxBatch = b_back_ice if behind else b_ice
		var glow: RBMHeroFxBatch = b_back if behind else b_glow
		var ang := float(f[0])
		var base := foot + Vector2(ang * 0.3, -3.0 if behind else 7.0)
		var d := Vector2.from_angle(deg_to_rad(ang - 90.0))
		var delay := absf(ang) / 90.0 * 0.035
		var g := RBMHeroFx.burst(a - delay, 24.0)
		var over := 1.0 + 0.12 * sin(clampf((a - delay) / 0.1, 0.0, 1.0) * PI)
		var length := float(f[1]) * g * over
		var w := float(f[2]) * (0.6 + 0.4 * g)
		if sa < 0.0:
			if g > 0.0:
				ice_shard(fill, glow, base, d, length, w, {"seed": 200 + k * 17, "glow": 1.4 if behind else 1.0})
			continue
		# 砕ける（ice_end の割れる音に合わせて、外側の破片から順に）
		var order := (1.0 - absf(ang) / 90.0) * 0.1
		var ca := sa - order
		if ca < 0.0:
			ice_shard(fill, glow, base, d, float(f[1]), float(f[2]), {"seed": 200 + k * 17, "glow": 1.4 if behind else 1.0})
			continue
		var fade := 1.0 - RBMHeroFx.ramp(ca, 0.06, 0.22)
		ice_shard(fill, glow, base, d, float(f[1]) * 0.45 * (1.0 - 0.6 * RBMHeroFx.ramp(ca, 0.0, 0.2)), float(f[2]), {"seed": 200 + k * 17, "broken": true, "alpha": fade, "glow": 0.0})
		var side := signf(ang) if absf(ang) > 1.0 else 1.0
		var vel := (d + Vector2(side * 0.7, -0.3)).normalized() * (150.0 + 80.0 * RBMHeroFx.r(k, 61))
		var pb := base + d * float(f[1]) * 0.5 + vel * ca + Vector2(0, 420.0 * ca * ca)
		ice_shard(b_ice, b_glow, pb, d.rotated(side * (4.0 + 2.0 * RBMHeroFx.r(k, 62)) * ca), float(f[1]) * 0.5, float(f[2]) * 0.85, {"seed": 300 + k * 13, "alpha": fade, "glow": 0.6})
		shards(b_ice, base + d * float(f[1]) * 0.4, ca, 0.45, 5, 70 + k * 5, 190.0, 3.0, Color("#f2fbff"), Color("#1d4590"), 340.0, -PI * 0.5, PI * 1.6)
		if ca < 0.12:
			star(b_glow, base + d * float(f[1]) * 0.5, (1.0 - ca / 0.12) * 0.5, 4, 90 + k, 16.0, 1.6, [Color(1, 1, 1), Color("#bfe6ff")])
	if sa >= 0.0 and sa < 0.08:
		set_post({"flash": 0.2 * (1.0 - sa / 0.08), "flash_col": Color(0.9, 0.97, 1.0)})
		view["shake"] = Vector2(view["shake"]) + hit_shake(sa, 6.0, 100.0, 0.15)
