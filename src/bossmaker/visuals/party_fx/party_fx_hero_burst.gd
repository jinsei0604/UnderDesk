extends RBMPartyFxBase
## 勇者・鳳炎爆（2026-12-02 採用: 試作の案C 第3版＋最後の炎は案4「炎の大輪」）。動きは rbm_hero_burst.gd。
## ユーザー案「狼の全体攻撃の何回も切り裂く演出を勇者の必殺技に。剣に炎を纏い、高速で姿は見えないが炎の斬撃が出る」
## → 第2版「攻撃の後のポーズはいらない、すぐ元の位置へ。剣を前にするポーズは溜めで。もっと派手に」
## → 第3版「炎の斬撃で切った後、最初は何もない斬撃の跡から炎がだんだん出てきて、最後は炎が全体に広がって爆発。
##    最後の炎が内からではなく外から出ているように見えて不自然」。
## 派手にするのは、この技の要素だけ。画面を切る・亀裂・爆炎の玉（blast）・炎の壁のようなボス級の演出は使わない。
## 0.12 剣を前に立てて構えると、手元から剣先へ火が走り、足元から炎が渦を巻いて立ち昇る（溜め）→ 0.62 身を沈めて消える
## → 0.64〜1.42 姿は見えず、炎の斬撃だけがボスを四方八方から12回切り裂く → 最後の一閃で元の位置へ戻って現れる
## → 斬った跡は細い切り口として残る（炎はまだ無い）→ 1.50 切り口から小さな炎が出はじめ、真ん中から両端へ広がり、だんだん大きく
## → 1.72 炎がボスの体全体へ広がって包む（震えが強まる）→ 2.05（爆発の音・命中）胸の真ん中の白い芯が内から外へ広がり、
##    真ん中から太い炎の花びらが開いて先が上へ反る（炎の大輪。体の炎は芯に内側から飲み込まれる）→ 花びらが昇って燃え尽き、火の粉。
## 最後の炎はユーザー「最後の炎がださい。炎が出現する所だけ複数案」で4案（火柱・斬撃が裂ける・収縮して爆ぜる・炎の大輪）から案4を採用。
## 斬撃のうち6回は、ボス側の何回も当たる攻撃と同じく小さな数字を出す（hits()。最後の爆発で合計）。
## 炎は party_fx_flame.gdshader（第5版の炎）、斬撃は帯（ribbon）。

const VANISH := 0.62
const LEG0 := 0.64
const DASH := 0.04
const STOP := 0.025
const LEGS := 12
const BURST := 2.05
## 切り口から炎が出はじめる時刻・体全体へ広がりはじめる時刻
const FLAME0 := 1.50
const ENGULF0 := 1.72
## 体を包む炎の根元（ボスの胸からの差, 広がる順 0..1）
const BODY := [[0, -6, 0.0], [-14, 6, 0.08], [14, 2, 0.14], [-6, -22, 0.22], [10, -20, 0.28], [-20, -8, 0.36], [20, -10, 0.42], [-10, 20, 0.5], [12, 22, 0.56], [0, -36, 0.64], [-24, 14, 0.7], [24, 16, 0.76], [-16, -32, 0.84], [16, -34, 0.9]]
## 駆け抜ける点（ボスの胸のまわりの角度、度。画面は下向きが正）。続けて結ぶと毎回ボスを突っ切り、最後は元の位置へ戻る
const RING := [-20.0, 165.0, -70.0, 105.0, -145.0, 30.0, -160.0, 15.0, -100.0, 80.0, -35.0]
const RING_R := Vector2(122, 76)
const SLASH_PAL := ["#7a0c16", "#c4161c", "#f0401c", "#ff8424", "#ffd04e", "#fff6d6"]

var slashes: Array = []
var q_back: ColorRect
var q_mid: ColorRect
var q_wake_a: ColorRect
var q_wake_b: ColorRect
var q_blade: ColorRect
var b_mark: RBMHeroFxBatch
var b_glow: RBMHeroFxBatch
var b_under_glow: RBMHeroFxBatch
var _prev_t := -1.0
var _prev_mouth := Vector2.ZERO
var _vel := Vector2.ZERO

func duration() -> float:
	return 3.08

func impact() -> float:
	return BURST

## 何回も当たる攻撃: 12回の斬撃のうち1回おきの6回で小さな数字（数字が積み重なって読めなくならない数）、最後の爆発で合計
func hits() -> Array:
	var out: Array = []
	for i in range(1, LEGS, 2):
		out.append(_leg_start(i) + DASH * 0.5)
	return out

func _build() -> void:
	b_under_glow = batch(under)
	q_back = flame_quad(under, {"seed": 1.0})
	q_mid = flame_quad(mid, {"seed": 2.0})
	q_wake_a = flame_quad(mid, {"seed": 5.0})
	q_wake_b = flame_quad(mid, {"seed": 6.0})
	b_mark = batch(mid, false)
	b_glow = batch(mid)
	for i in range(LEGS):
		var last := i == LEGS - 1
		slashes.append(ribbon(front, SLASH_PAL, {"body": .6 if last else .55, "taper": .8, "skew": .6, "rough": .25, "rough_freq": 14.0, "streak": .45, "gain": 1.35 if last else 1.25, "glow": 1.0 if last else .8, "glow_col": Vector3(1.0, .45, .12), "seed": 20.0 + i}))
	q_blade = flame_quad(front, {"seed": 3.0})

## 駆け抜ける道: [始まり, 終わり]（ワールド）。最初は元の位置から、最後は元の位置へ
func _legs() -> Array:
	var c := boss_chest
	var home_chest := actor_home + Vector2(0, -22)
	var pts: Array = [home_chest]
	for a in RING:
		var th := deg_to_rad(float(a))
		pts.append(c + Vector2(cos(th) * RING_R.x, sin(th) * RING_R.y))
	pts.append(home_chest)
	var out: Array = []
	for i in range(pts.size() - 1):
		out.append([Vector2(pts[i]), Vector2(pts[i + 1])])
	return out

func _leg_start(i: int) -> float:
	return LEG0 + float(i) * (DASH + STOP)

## 斬撃の跡（ボスの体の上に残る切り口）: 道のうちボスの胸に一番近い所を中心に、体の中へ収める
func _mark_of(leg: Array) -> Array:
	var a: Vector2 = leg[0]
	var b: Vector2 = leg[1]
	var d := (b - a).normalized()
	var c := boss_chest + Vector2(0, 4)
	var u := clampf((c - a).dot(d), 0.0, a.distance_to(b))
	var off := a + d * u - c + Vector2(-d.y, d.x) * (RBMHeroFx.r(int(a.x * 7.0 + a.y), 17) - 0.5) * 26.0
	var e := Vector2(off.x / 28.0, off.y / 38.0)
	if e.length() > 1.0:
		off /= e.length()
	return [c + off, d]

## 切り口 i の炎が、真ん中から両端へ広がった割合（0..1）。切り口ごとに出はじめる時刻をずらす
func _kindle(i: int, t: float) -> float:
	var s0 := FLAME0 + 0.2 * float((i * 5) % LEGS) / float(LEGS)
	return RBMHeroFx.ramp(t, s0, s0 + 0.22)

## 爆発の芯が内から外へ広がって、位置 p の炎を飲み込んだ割合（0..1）
func _swallow(t: float, p: Vector2) -> float:
	var e := t - BURST
	if e < 0.0:
		return 0.0
	var at := p.distance_to(boss_chest) / 380.0
	return RBMHeroFx.ramp(e, at, at + 0.05)

## ---- 最後の炎: 炎の大輪 ----
static func ease_out(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - c, 3.0)

## 爆発の一瞬の光・揺れ・空気のゆがみ・真ん中の白い芯・火花・火の粉・味方を照らす
func _burst_common(t: float, e: float, spark_dir: float, spark_spread: float) -> void:
	var c5 := col(5)
	var c6 := col(6)
	var c7 := col(7)
	if e < 0.1:
		set_post({"flash": 0.36 * (1.0 - e / 0.1), "flash_col": Color(1, 0.88, 0.7)})
	view["shake"] = hit_shake(e, 18.0, 85.0, 0.5)
	refract_wave(boss_chest, e, 0.6, 220.0, 5.0, 0.035)
	if e < 0.22:
		var cr := 6.0 + 44.0 * (1.0 - pow(1.0 - clampf(e / 0.1, 0.0, 1.0), 2.0))
		var ca := 1.0 - RBMHeroFx.ramp(e, 0.06, 0.22)
		disc(b_glow, boss_chest, cr, cr, Color(1, 0.97, 0.85, 0.85 * ca), Color(1, 0.6, 0.2, 0.0), 22)
		disc(b_under_glow, boss_chest, cr * 1.6, cr * 1.6, Color(1, 0.7, 0.3, 0.5 * ca), Color(1, 0.4, 0.1, 0.0), 22)
	sparks(b_glow, boss_chest, e, 0.7, 56, 81, 420.0, c7, c5, spark_dir, spark_spread, 200.0, 1.9)
	embers(b_glow, Rect2(boss_foot + Vector2(-130, -280), Vector2(260, 280)), t, 60, 91, 170.0, c6, RBMHeroFx.env(e, 0.25, 0.45, 0.85, 1.0), 2.0, 16.0)
	ally_light(RBMHeroFx.env(e, 0.0, 0.05, 0.3, 0.8), Color("#ffb070"), 0.0)

## 千切れて昇る炎（位置 o のまわりから、born0 から少しずつ）
func _rise_bits(into: Array, e: float, o: Vector2, spread: float, born0: float, n: int, speed: float, seed_: int) -> void:
	for k in range(n):
		var pa := e - (born0 + float(k) * 0.032)
		if pa < 0.0 or pa > 0.42:
			continue
		var u2 := pa / 0.42
		var x0 := (RBMHeroFx.r(k, seed_) - 0.5) * spread
		flame(into, o + Vector2(x0 * (0.6 + 0.6 * u2), -pa * speed), x0 * 0.3, 26.0 * (1.0 - u2) + 4.0, 6.5 * (1.0 - 0.5 * u2), 0.9 * (1.0 - u2), float(seed_) + float(k))

## 炎の大輪の花びら: [角度, 長さ, 太さの半分, 1 ＝後ろ / 0 ＝手前]
const PETAL4 := [[-118, 76, 18, 1], [-84, 96, 21, 1], [-50, 112, 23, 1], [-16, 124, 24, 1], [18, 122, 24, 1], [52, 110, 23, 1], [86, 94, 21, 1], [120, 74, 18, 1], [-70, 52, 15, 0], [-24, 60, 16, 0], [24, 58, 16, 0], [70, 50, 15, 0]]
func _bloom(t: float, e: float, back: Array, front_: Array, extra: Array) -> void:
	if e < 0.0:
		return
	_burst_common(t, e, -PI * 0.5, PI * 1.4)
	var fade := RBMHeroFx.ramp(e, 0.45, 0.95)
	if fade < 1.0:
		for k in range(PETAL4.size()):
			var pt: Array = PETAL4[k]
			var ang := float(pt[0])
			var ek := e - absf(ang) / 120.0 * 0.04
			if ek < 0.0:
				continue
			var open_ := ease_out(ek / 0.18)
			var ln := float(pt[1]) * open_ * (1.0 - 0.45 * fade)
			var behind := int(pt[3]) == 1
			flame(back if behind else extra, boss_chest + Vector2(0, 6.0 - 40.0 * fade * fade), ang * (0.4 + 0.6 * open_), ln, float(pt[2]) * (1.0 - 0.35 * fade), 1.05 * (1.0 - 0.75 * fade), 220.0 + float(k), -signf(ang) * 0.45)
	_rise_bits(back, e, boss_chest + Vector2(0, -50), 80.0, 0.12, 18, 250.0, 250)

## 両端がとがった切り口（外の色・芯）と、にじむ光
func _cut(c: Vector2, d: Vector2, hl: float, w: float, edge: Color, core: Color, glow_a: float) -> void:
	var n := Vector2(-d.y, d.x)
	b_mark.quad(c - d * hl, c + n * w, c + d * hl, c - n * w, edge, edge, edge, edge)
	b_mark.quad(c - d * hl * 0.8, c + n * w * 0.38, c + d * hl * 0.8, c - n * w * 0.38, core, core, core, core)
	if glow_a > 0.0:
		var g := Color(1.0, 0.36, 0.1, glow_a)
		b_glow.quad(c - d * (hl + 6.0), c + n * w * 3.5, c + d * (hl + 6.0), c - n * w * 3.5, Color(g, 0.0), g, Color(g, 0.0), g)

func _step(t: float) -> void:
	for b in [b_mark, b_glow, b_under_glow]:
		(b as RBMHeroFxBatch).reset()
	var c5 := col(5)
	var c6 := col(6)
	var c7 := col(7)
	if _prev_t >= 0.0 and t > _prev_t and mouth != Vector2.ZERO and _prev_mouth != Vector2.ZERO and t < VANISH:
		_vel = _vel.lerp((mouth - _prev_mouth) / (t - _prev_t), 0.35)
	_vel *= 0.92
	var back: Array = []
	var front_: Array = []
	var wake_a: Array = []
	var wake_b: Array = []
	var blade: Array = []
	var legs := _legs()
	var appear := _leg_start(LEGS) - STOP
	# ---- 溜め: 剣を前に立てて構えると手元から剣先へ火が走り、足元から炎が渦を巻いて立ち昇る ----
	if t < VANISH + 0.02:
		var fire := RBMHeroFx.ramp(t, 0.16, 0.3)
		var size_ := 1.0 + 0.8 * RBMHeroFx.ramp(t, 0.28, 0.5)
		var lean := Vector2(260.0, 0.0) * RBMHeroFx.ramp(t, 0.54, 0.6)
		blade_flames(blade, t, fire, size_, _vel + lean, 1.0 - RBMHeroFx.ramp(t, VANISH, VANISH + 0.02))
		var aura := RBMHeroFx.env(t, 0.18, 0.34, 0.56, VANISH)
		if aura > 0.0:
			var feet := hero + Vector2(0, 2)
			for k in range(10):
				# 足元の楕円のまわりを回る炎（後ろ半分は体の後ろ、前の半分は低く手前）
				var th := TAU * float(k) / 10.0 + t * 7.0
				var p := feet + Vector2(cos(th) * 20.0, sin(th) * 5.0)
				var behind := sin(th) < 0.0
				var wave := 0.6 + 0.4 * sin(th * 2.0 - t * 16.0)
				var length := (30.0 if behind else 14.0) * aura * wave * (0.8 + 0.4 * RBMHeroFx.r(k, 3))
				flame(front_ if behind else blade, p, -cos(th) * 18.0, length, 6.0 if behind else 4.5, 1.0 * aura, 40.0 + float(k), 0.1 * sin(th))
			disc(b_under_glow, feet + Vector2(0, -6), 34.0, 12.0, Color(1.0, 0.5, 0.15, 0.3 * aura), Color(1.0, 0.3, 0.05, 0.0), 18)
			inward(b_glow, hero + Vector2(0, -26), t, 14, 5, 6.0, 46.0, 1.3, Color(c6, 0.9), aura, 2.2)
		embers(b_glow, Rect2(hero + Vector2(-30, -60), Vector2(60, 60)), t, 18, 7, 80.0, c6, RBMHeroFx.env(t, 0.2, 0.35, 0.55, 0.66), 1.6, 8.0)
	# ---- 消える: 炎が弾け、火の粉が散る ----
	var va := t - VANISH
	if va >= 0.0 and va < 0.4:
		var pc := actor_home + Vector2(0, -20)
		var f := 1.0 - RBMHeroFx.ramp(va, 0.08, 0.32)
		for k in range(7):
			var ang := -78.0 + 26.0 * float(k)
			flame(front_, pc + Vector2(0, 10), ang * (1.0 - 0.5 * RBMHeroFx.ramp(va, 0.0, 0.25)), (30.0 + 10.0 * RBMHeroFx.r(k, 3)) * RBMHeroFx.burst(va, 22.0) * f, 7.5, f, 60.0 + k, 0.0)
		sparks(b_glow, pc, va, 0.35, 24, 33, 230.0, c7, c5, 0.0, TAU, 80.0, 1.4)
		if va < 0.06:
			disc(b_glow, pc, 16.0, 16.0, Color(1, 0.9, 0.7, 0.6 * (1.0 - va / 0.06)), Color(1, 0.5, 0.15, 0.0), 14)
	# ---- 炎の斬撃: 姿は見えず、斬撃だけがボスを何度も切り裂く ----
	for i in range(LEGS):
		var last := i == LEGS - 1
		var r: RBMHeroFxRibbon = slashes[i]
		var la := t - _leg_start(i)
		r.visible = la >= 0.0 and la < 0.42
		var a: Vector2 = legs[i][0]
		var b: Vector2 = legs[i][1]
		var d := (b - a).normalized()
		var bulge := (18.0 if i % 2 == 0 else -18.0) * (1.4 if last else 1.0)
		if r.visible:
			r.set_path(RBMHeroFx.bow(a - d * 10.0, b + d * 10.0, bulge, 28), 13.0 if last else 8.5)
			sp(r, {"head": RBMHeroFx.ramp(la, 0.0, DASH), "tail": RBMHeroFx.ramp(la, 0.04, 0.36), "flow": t * 3.0, "fade": 1.0 - RBMHeroFx.ramp(la, 0.24, 0.42)})
		# 通った道が燃える（斬撃の進む向きと逆へなびき、上へ昇る）
		var nrm := Vector2(-d.y, d.x)
		var wake: Array = wake_a if i % 2 == 0 else wake_b
		for k in range(12):
			var u := 0.06 + 0.08 * float(k)
			var fa := la - DASH * u
			if fa < 0.0 or fa > 0.3:
				continue
			var life := 1.0 - fa / 0.3
			var p := a.lerp(b, u) + nrm * bulge * sin(u * PI) + Vector2(0, -fa * 60.0)
			var trail_lean := -signf(d.x) * 28.0 * (1.0 - RBMHeroFx.ramp(fa, 0.0, 0.2))
			flame(wake, p, trail_lean + (RBMHeroFx.r(i * 12 + k, 5) - 0.5) * 20.0, (22.0 + 14.0 * RBMHeroFx.r(i * 12 + k, 6)) * (1.35 if last else 1.0) * RBMHeroFx.burst(fa, 26.0) * (0.45 + 0.55 * life), (8.0 if last else 6.5) * (0.6 + 0.4 * life), 1.0 * life, float(i * 12 + k) * 0.7)
		# ボスを通った瞬間: 火の粉と光（最後の一閃は大きく）
		var hit_at := DASH * 0.5
		var ha := la - hit_at
		var mk := _mark_of(legs[i])
		if ha >= 0.0 and ha < 0.3:
			sparks(b_glow, mk[0], ha, 0.3, 30 if last else 18, 101 + i * 7, 260.0, c7, c5, Vector2(mk[1]).angle(), 1.0, 160.0, 1.5)
			if ha < 0.06:
				var k2 := 1.0 - ha / 0.06
				var big := 1.6 if last else 1.0
				disc(b_glow, mk[0], (8.0 * k2 + 3.0) * big, (8.0 * k2 + 3.0) * big, Color(1, 0.85, 0.6, 0.5 * k2), Color(1, 0.5, 0.15, 0.0), 14)
		# 斬った跡: 斬った瞬間だけ金色に光り、細い切り口として残る（炎はまだ無い）。爆発の芯に内側から飲み込まれて消える
		var ma := t - _leg_start(i) - hit_at
		var mc: Vector2 = mk[0]
		var md: Vector2 = mk[1]
		var swallow := _swallow(t, mc)
		if ma >= 0.0 and swallow < 1.0:
			var hl := (26.0 + 9.0 * RBMHeroFx.r(i, 9)) * RBMHeroFx.ramp(ma, 0.0, 0.04) * (1.25 if last else 1.0)
			var fresh := 1.0 - RBMHeroFx.ramp(ma, 0.0, 0.16)
			var inten := RBMHeroFx.ramp(t, FLAME0, BURST)
			var lit := _kindle(i, t)
			var w := (1.2 + 0.7 * fresh + 0.8 * lit) * (1.0 - swallow)
			var edge := Color("#ffe48a").lerp(Color("#a8121a"), 1.0 - fresh).lerp(Color("#ff6a1e"), lit * 0.8)
			var core := Color("#ffffff").lerp(Color("#ff8a3a"), 1.0 - fresh).lerp(Color("#ffe48a"), lit)
			_cut(mc, md, hl, w, edge, core, (0.1 * fresh + 0.22 * lit) * (1.0 - swallow))
			# 切り口から炎がだんだん出てくる（真ん中から両端へ広がり、時間とともに大きく）
			if lit > 0.0:
				var into: Array = front_ if i % 2 == 0 else wake_b
				for k in range(5):
					var u := -0.8 + 0.4 * float(k)
					var on := clampf((lit * 1.1 - absf(u)) / 0.25, 0.0, 1.0)
					if on <= 0.0:
						continue
					var p2 := mc + md * hl * u
					var fl := 0.8 + 0.2 * sin(t * 26.0 + float(i * 5 + k) * 1.7)
					flame(into, p2, (RBMHeroFx.r(i * 5 + k, 13) - 0.5) * 26.0, (5.0 + 22.0 * inten) * on * fl, 2.5 + 4.0 * inten, (0.6 + 0.5 * inten) * on * (1.0 - swallow), 70.0 + float(i * 5 + k))
	# ---- 炎が体全体へ広がって包む ----
	var engulf := RBMHeroFx.ramp(t, ENGULF0, BURST - 0.02)
	if engulf > 0.0:
		for k in range(BODY.size()):
			var bp: Array = BODY[k]
			var p5 := boss_chest + Vector2(float(bp[0]), float(bp[1]))
			var on := clampf((engulf * 1.3 - float(bp[2])) / 0.3, 0.0, 1.0)
			var sw := _swallow(t, p5)
			if on <= 0.0 or sw >= 1.0:
				continue
			var behind := k % 2 == 0
			flame(back if behind else front_, p5, float(bp[0]) * 0.6, (18.0 + 30.0 * engulf) * on * (0.85 + 0.3 * RBMHeroFx.r(k, 17)), 7.0 + 4.0 * engulf, (0.7 + 0.5 * engulf) * on * (1.0 - sw), 130.0 + float(k))
	# 炎が出ている間: ボスが赤く照らされ、震えがだんだん強まる
	var heat := RBMHeroFx.ramp(t, FLAME0, BURST) * (1.0 - RBMHeroFx.ramp(t, BURST, BURST + 0.1))
	if heat > 0.0:
		disc(b_glow, boss_chest, 40.0 + 16.0 * heat, 52.0 + 16.0 * heat, Color(1.0, 0.3, 0.08, 0.14 * heat * (0.8 + 0.2 * sin(t * 40.0))), Color(1.0, 0.15, 0.04, 0.0), 22)
		disc(b_under_glow, boss_chest, 70.0, 84.0, Color(1.0, 0.32, 0.08, 0.24 * heat), Color(1.0, 0.2, 0.05, 0.0), 22)
	view["dim"] = 0.16 * RBMHeroFx.env(t, FLAME0, FLAME0 + 0.25, BURST, BURST + 0.25)
	view["dim_col"] = Color(0.06, 0.02, 0.02)
	if t >= FLAME0 and t < BURST:
		view["shake"] = Vector2(sin(t * 97.0), cos(t * 83.0)) * 2.2 * RBMHeroFx.ramp(t, ENGULF0, BURST)
	# ---- 最後の炎: 炎の大輪 ----
	_bloom(t, t - BURST, back, front_, wake_a)
	show_flames(q_back, back, t)
	show_flames(q_mid, front_, t)
	show_flames(q_wake_a, wake_a, t)
	show_flames(q_wake_b, wake_b, t)
	show_flames(q_blade, blade, t)
	for b in [b_mark, b_glow, b_under_glow]:
		(b as RBMHeroFxBatch).commit()
	_prev_t = t
	_prev_mouth = mouth
