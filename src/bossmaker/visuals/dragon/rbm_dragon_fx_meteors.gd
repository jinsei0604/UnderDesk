extends RBMDragonFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）
## 覚醒後の竜・全体「黒天の隕石」（2026-11-25 試作 → 2026-11-26 ユーザー承認。前の案のまま質を上げた）:
## 身をかがめ → 天へ咆哮 → 空が暗くなり、上空に黒雲の渦と紅い裂け目が開く（中で黒い稲妻）
## → 燃える岩が炎と煙の尾を引いて次々と四人へ降り注ぐ（当たるたびに爆炎・火花・岩・焦げ跡）
## → 竜がもう一度咆哮し、渦の奥から巨大な隕石がゆっくり現れ、重く迫って落ちてくる（足元に影が広がる）
## → 着弾（白い閃光・二色の衝撃コマ・巨大な爆炎・衝撃の輪・地割れ・四人が吹き飛ぶ）→ 煙の柱と火の粉が残る。
## 落ちる時刻は今の音（dragon_awakened_meteors）に合わせて、今と同じ（小さな隕石32個 1.65〜2.78秒、巨大隕石 4.15秒）。

const FINAL := 4.15
const END := 6.65
const FLIGHT := 0.48
const RIFT := Vector2(250, 72)

## 隕石の予定（host が何回も当たる表示に使う）: {arrival, slot, big}
var meteors: Array = []

var b_back: RBMHeroFxBatch
var b_norm: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var b_dark: RBMHeroFxBatch
var b_tail: RBMHeroFxBatch
var light: ColorRect
var vortex: ColorRect
var pf_back: RBMFxSprites
var pf_front: RBMFxSprites
var rk: RBMFxSprites
var rk_back: RBMFxSprites
var rk_fly: RBMFxSprites
var tail_flames: Array = []
var giant: ColorRect
var kit: Dictionary
var plume: ColorRect
var air: ColorRect
var gust: ColorRect
var gust2: ColorRect

func duration() -> float:
	return END

func impact() -> float:
	return FINAL

func multi_plan() -> Dictionary:
	var plan := {}
	for m in meteors:
		if bool(m.big):
			continue
		var slot := int(m.slot)
		if not plan.has(slot):
			plan[slot] = []
		plan[slot].append(float(m.arrival))
	return plan

func hits() -> Array:
	var out := []
	for m in meteors:
		if bool(m.big):
			for i in range(count):
				out.append([FINAL + i * 0.03, i])
		else:
			out.append([float(m.arrival), int(m.slot)])
	return out

func body_at(t: float) -> Dictionary:
	var s := {"pose": 0, "off": Vector2.ZERO, "scale": Vector2.ONE}
	if t < 0.0:
		return s
	if t < 0.26:
		s.pose = 10
	elif t < 0.54:
		s.pose = 4
	elif t < 1.64:
		s.pose = 9
		s.scale = Vector2(1, 1 + 0.04 * sin((t - 0.54) * 6.0))
	elif t < 2.55:
		s.pose = 4
	elif t < 2.95:
		s.pose = 3
	elif t < FINAL:
		s.pose = 9
		s.scale = Vector2(1, 1 + 0.05 * sin((t - 2.95) * 5.0))
	elif t < FINAL + 0.6:
		s.pose = 4
	return s

func _build() -> void:
	meteors.clear()
	for i in range(32):
		meteors.append({"arrival": 1.65 + floor(i / 4.0) * 0.15 + float(i % 4) * 0.025, "slot": i % maxi(count, 1), "big": false, "i": i})
	meteors.append({"arrival": FINAL, "slot": 0, "big": true, "i": 32})
	light = light_quad(back, 133.0, {"wall": 0.6})
	vortex = vortex_quad(back, RBMFxBook.DRAGONRED, RBMFxBook.BLACKSMOKE, {"seed": 3.0})
	b_back = batch(back)
	gust = wave_quad(back, wave5(), {"seed": 2.6, "gaps": .45})
	gust2 = wave_quad(back, wave5(), {"seed": 5.2, "gaps": .55})
	kit = boom_kit("burst_b", fire9(), smoke7(), {"seed": 6.0, "slab": "slab_slam", "rock": RBMFxBook.CASTLESTONE, "dust": false, "halo_col": glow3(), "lit": glow3() * 0.45, "halo": 1.0})
	plume = book_quad(back, "column_back", fire9(), smoke7(), {"seed": 2.0, "halo": .8, "halo_col": glow3()})
	air = book_quad(back, "air_a", fire9(), smoke7(), {"seed": 7.0, "halo": .9, "halo_col": glow3()})
	rk_back = rock_layer(back, RBMFxBook.CASTLESTONE, fire9())
	b_norm = batch(back, false)
	pf_back = puff_layer(back, fire9(), smoke7())
	b_tail = batch(front)
	pf_front = puff_layer(front, fire9(), smoke7())
	for i in range(3):
		tail_flames.append(book_quad(front, "flame", fire9(), smoke7(), {"seed": 3.0 + i * 2.0, "halo": .5, "halo_col": glow3()}))
	rk_fly = rock_layer(front, RBMFxBook.BASALT, fire9())
	giant = giant_quad(front, fire9(), RBMFxBook.BASALT)
	rk = rock_layer(front, RBMFxBook.CASTLESTONE, fire9())
	b_dark = batch(front, false)
	b_front = batch(front)

func _final_target() -> Vector2:
	var a := Vector2.ZERO
	for i in range(count):
		a += Vector2(targets[i])
	return a / float(maxi(count, 1)) + Vector2(2, -2)

func _small_target(m: Dictionary) -> Vector2:
	var i: int = m.i
	return target_chest(int(m.slot)) + Vector2(sin(i * 7.3) * 12.0, cos(i * 4.1) * 5.0 + 10.0)

func _small_start(m: Dictionary) -> Vector2:
	var i: int = m.i
	return RIFT + Vector2((RBMHeroFx.r(i, 3) - 0.3) * 260.0, 10.0 + RBMHeroFx.r(i, 4) * 20.0)

func _step(t: float) -> void:
	for b in [b_back, b_norm, b_front, b_dark, b_tail]:
		(b as RBMHeroFxBatch).reset()
	for s in [pf_back, pf_front, rk, rk_back, rk_fly]:
		(s as RBMFxSprites).reset()
	var glows := [0.0, 0.0, 0.0, 0.0]
	var c5 := col(5)
	var c6 := col(6)
	var c7 := col(7)
	var red := Color("#ed274c")
	# 空が暗くなる
	var dark := RBMHeroFx.ramp(t, 0.5, 1.3) * (1.0 - RBMHeroFx.ramp(t, 5.3, END))
	view["dim"] = 0.5 * dark
	view["dim_col"] = Color(0.07, 0.02, 0.04)
	set_post({"vig": 0.55 * dark, "vig_col": Vector3(0.1, 0.0, 0.02), "desat": 0.15 * dark})
	_rift(t, dark)
	# 小さな隕石
	for m in meteors:
		if bool(m.big):
			continue
		var at: float = m.arrival
		var p0 := _small_start(m)
		var p1 := _small_target(m)
		var q := (t - (at - FLIGHT)) / FLIGHT
		if q >= 0.0 and q < 1.0:
			_rock(p0, p1, q, int(m.i), 1.0)
		var a := t - at
		if a >= 0.0 and a < 0.42:
			glows[int(m.slot) % 4] = float(glows[int(m.slot) % 4]) + 0.9 * exp(-8.0 * a)
			if a < 0.23:
				view["shake"] = Vector2(view["shake"]) + hit_shake(a, 7.0, 98.0, 0.23)
			flecks(b_front, p1, a, 0.42, 9, 950 + int(m.i), 300.0, c7, c5, -PI * 0.5, PI * 1.6, 220.0, 1.3)
		# 当たった所で弾ける火の玉（白熱 → 炎 → 煙）
		if a >= 0.0 and a < 0.62:
			for k in range(7):
				var th := RBMHeroFx.r(int(m.i) * 6 + k, 41) * TAU
				var rr := (4.0 + 22.0 * RBMHeroFx.burst(a, 9.0)) * (0.35 + 0.65 * RBMHeroFx.r(int(m.i) * 6 + k, 42))
				book_puff(pf_back if k % 3 else pf_front, p1 + Vector2(cos(th), sin(th) * 0.7 - 0.25) * rr + Vector2(0, -16.0 * a), (24.0 + 18.0 * RBMHeroFx.r(int(m.i) * 6 + k, 43)) * (0.55 + 0.6 * RBMHeroFx.burst(a, 10.0)), a / 0.62 * 0.98, int(m.i) + k, 1.6 - 1.5 * RBMHeroFx.ramp(a, 0.08, 0.46), 1.0)
		# 焦げ跡と燃え残り
		if a >= 0.0 and t < 5.6:
			var fade := 1.0 - RBMHeroFx.ramp(t, 4.9, 5.6)
			var foot := p1 + Vector2(0, 20)
			disc(b_norm, foot, 9.0, 2.4, Color(0.03, 0.02, 0.03, 0.5 * fade))
			if (int(m.i) + int(t * 9.0)) % 3 == 0:
				b_front.dot_px(foot + Vector2((RBMHeroFx.r(int(m.i), 8) - 0.5) * 12.0, -1), 1.0, Color(c6, 0.8 * fade))
	_giant(t)
	_final_blast(t, glows)
	for b in [b_back, b_norm, b_front, b_dark, b_tail]:
		(b as RBMHeroFxBatch).commit()
	for s in [pf_back, pf_front, rk, rk_back, rk_fly]:
		(s as RBMFxSprites).commit()
	ally_hits(t, hits(), 1.1)
	var fin := t - FINAL
	if fin >= 0.0:
		ally_launch(t, FINAL, 0.75, 34.0, 0.0)

## 巨大隕石（着弾 FINAL は音に合わせたまま）: GIANT_START に渦の奥に現れ、着弾まで 1.9 秒、
## ゆっくり動き出して、だんだん速くなる一本のなめらかな動き（2026-11-26 ユーザー「渦から出始める所をもっとゆっくり」→
## 区間に分けて出始めを 7% にしたら「途中で止まって見える」→ 最初から少しずつ進み・大きくなり続ける三次の曲線にした）。
## 進み: 0.5 秒後に約1割、1.1 秒後に約3割、1.6 秒後に約7割、残りを最後の 0.3 秒。
const GIANT_START := 2.25
## 渦が燃え上がる光・手前を流れる雲が消えていく目安
const GIANT_OUT := 3.10

func _giant_f(t: float) -> float:
	var u := RBMHeroFx.ramp(t, GIANT_START, FINAL)
	return 0.18 * u + 0.32 * u * u + 0.5 * u * u * u

## 巨大隕石の半径（ワールド）。5 から 70 へ、近づくほど速く大きくなる
func _giant_r(t: float) -> float:
	var u := RBMHeroFx.ramp(t, GIANT_START, FINAL)
	return 5.0 + 65.0 * (0.25 * u + 0.35 * u * u + 0.4 * u * u * u)

## 巨大隕石の中心（ワールド）。渦から相手の真ん中の上へ
func _giant_pos(t: float) -> Vector2:
	return (RIFT + Vector2(30, -10)).lerp(_final_target() + Vector2(0, -40), _giant_f(t))

## 岩の色（暗い玄武岩。0=いちばん暗い）
const STONE := ["#0a0508", "#170a10", "#28131a", "#3e1e20", "#582b25", "#76402e", "#97593a"]

## 巨大隕石が引く炎と煙: 先頭から後ろへ流れる炎を3枚重ね、その後ろへ火の粒が煙になりながら残る
func _giant_tail(p: Vector2, r: float, dir: Vector2, t: float) -> void:
	var nv := Vector2(-dir.y, dir.x)
	for k in range(3):
		var u: float = [0.0, -0.55, 0.55][k]
		show_flame(tail_flames[k], p + nv * u * r * 0.8 - dir * r * (0.10 if k == 0 else -0.05), dir, r / 70.0 * (2.15 if k == 0 else 1.45), t * 0.9 + k * 0.31, {"heat": 1.0, "light": 0.9, "fade": RBMHeroFx.ramp(t, GIANT_START + 0.15, GIANT_START + 0.5)})
	for i in range(34):
		var born := floorf(t / 0.034) * 0.034 - i * 0.034
		if born < GIANT_START:
			break
		var a := t - born
		var life := 0.95
		if a >= life:
			break
		var id := int(born / 0.034)
		var r0 := _giant_r(born)
		var bp := _giant_pos(born) + nv * (RBMHeroFx.r(id, 51) - 0.5) * r0 * 1.5 - dir * r0 * (0.55 + 0.5 * RBMHeroFx.r(id, 52))
		var u2 := a / life
		book_puff(pf_front, bp - dir * 26.0 * a + Vector2(0, -20.0 * a), r0 * (0.55 + 0.5 * RBMHeroFx.r(id, 53)) * (0.7 + 0.9 * u2), u2 * 0.98, id, 1.1 - 1.1 * RBMHeroFx.ramp(a, 0.06, 0.42), 0.9)

## 落ちる途中で剥がれて後ろへ飛ぶ岩の破片（赤く光り、冷えて暗くなる）
func _giant_chunks(t: float, dir: Vector2) -> void:
	var nv := Vector2(-dir.y, dir.x)
	for i in range(8):
		var t0 := 3.15 + 0.1 * i + 0.05 * RBMHeroFx.r(i, 731)
		var ca := t - t0
		if ca < 0.0 or ca > 0.5:
			continue
		var r0 := _giant_r(t0) * 0.6
		var side := (RBMHeroFx.r(i, 732) - 0.5) * 2.0
		var start := _giant_pos(t0) + nv * side * r0 - dir * r0 * 0.3
		var v := (-dir * 0.7 + nv * side * 0.9).normalized() * (70.0 + 60.0 * RBMHeroFx.r(i, 733))
		var c := start.lerp(_giant_pos(t), 0.45) + v * ca
		var sz := 2.5 + 3.0 * RBMHeroFx.r(i, 734)
		var cool := RBMHeroFx.ramp(ca, 0.0, 0.35)
		book_rock(rk_fly, c, sz * 2.4, i, t * (1.2 + 0.8 * RBMHeroFx.r(i, 735)), 1.0, 0.7 * (1.0 - cool), 1.0, 1.0 - RBMHeroFx.ramp(ca, 0.35, 0.5))

## 上空の渦: 黒雲の輪がゆっくり回り、奥に紅い裂け目と黒い稲妻
func _rift(t: float, dark: float) -> void:
	var open := RBMHeroFx.ramp(t, 0.54, 1.2) * (1.0 - RBMHeroFx.ramp(t, 4.6, 5.6))
	show_vortex(vortex, RIFT + Vector2(0, 8), Vector2(420, 128), t, open, {"heat": 0.75 + 0.35 * RBMHeroFx.env(t, GIANT_START - 0.3, GIANT_START + 0.3, FINAL, FINAL + 0.5)})
	if open <= 0.0:
		return
	# 黒い稲妻（雲の中を走る）
	var phase := int(floor(t * 4.0))
	if RBMHeroFx.r(phase, 66) > 0.45:
		var a := RIFT + Vector2((RBMHeroFx.r(phase, 67) - 0.5) * 260.0, 4.0)
		var c := a + Vector2((RBMHeroFx.r(phase, 68) - 0.5) * 140.0, 26.0 + 20.0 * RBMHeroFx.r(phase, 69))
		black_bolt(b_back, b_dark, a, c, phase * 5, 1.6, open * (1.0 - fmod(t * 4.0, 1.0)), Color("#ed274c"), 8, 0.3, true)

## 燃える岩: 炎の尾（3層）・煙の尾・暗い岩に光るひび
func _rock(p0: Vector2, p1: Vector2, q: float, i: int, size_k: float) -> void:
	var qq := pow(q, 1.5)
	var p := p0.lerp(p1, qq)
	var dir := (p1 - p0).normalized()
	var trail := (14.0 + 46.0 * q) * size_k
	# 炎と煙の尾（火の粒が後ろへ行くほど冷えて煙になる）と、回りながら落ちる岩
	for k in range(10):
		var u := float(k) / 10.0
		var tp := p - dir * trail * u * 1.25 + Vector2(RBMHeroFx.r(i * 7 + k, 21) - 0.5, RBMHeroFx.r(i * 7 + k, 22) - 0.5) * (2.0 + 9.0 * u)
		book_puff(pf_front, tp, (15.0 + 15.0 * u) * size_k, 0.06 + 0.70 * u, i * 7 + k, 1.55 - 1.45 * u, 0.9)
	b_front.streak(p - dir * trail * 0.9, p, 5.0 * size_k, Color(1.0, 0.86, 0.76, 0.9), Color(0.9, 0.2, 0.25, 0.0))
	book_rock(rk_fly, p, 14.0 * size_k, i, q * 1.6 + i * 0.3, 1.0, 0.45, 1.0, 1.0)

## 巨大隕石: 渦の奥から現れ（渦が燃え上がる）、重くゆっくり迫り（地鳴り・影・暗さ・炎の照り返しが強まる）、最後に落ちる → 着弾
func _giant(t: float) -> void:
	var target := _final_target()
	var c5 := col(5)
	var c6 := col(6)
	var c7 := col(7)
	var q := RBMHeroFx.ramp(t, GIANT_START, FINAL)
	var on := t >= GIANT_START and t < FINAL
	giant.visible = on
	if not on:
		for q2 in tail_flames:
			(q2 as ColorRect).visible = false
	# 渦の奥が燃え上がる（巨大隕石が押し出されてくる）
	var emerge := RBMHeroFx.env(t, GIANT_START - 0.15, GIANT_START + 0.2, GIANT_OUT, GIANT_OUT + 0.45)
	if emerge > 0.0:
		pass
	if on:
		var p := _giant_pos(t)
		var r := _giant_r(t)
		var dir := (target - (RIFT + Vector2(30, -10))).normalized()
		# 迫ってくるほど: 地鳴り（低く重い揺れ）が強く、空が暗く、味方が上から炎の色に照らされる
		var near := q * q
		view["dim"] = float(view["dim"]) + 0.16 * near
		set_post({"vig": 0.55 + 0.3 * near, "vig_col": Vector3(0.1, 0.0, 0.02)})
		ally_light(0.75 * pow(q, 2.5), c5, 0.0)
		# 炎の外套（玉のシェーダー）
		_giant_tail(p, r, dir, t)
		show_giant(giant, p, r, (t - GIANT_START) / (FINAL - GIANT_START), {"heat": 0.8 + 0.25 * q, "light": 1.0, "fade": RBMHeroFx.ramp(t, GIANT_START, GIANT_START + 0.3)})
		_giant_chunks(t, dir)
		# 渦から出始める間: 渦の雲が隕石の手前を流れて覆う（雲を押し分けて出てくる）。出るほど薄れる
		var veil := 1.0 - RBMHeroFx.ramp(t, GIANT_START + 0.25, GIANT_OUT + 0.15)
		if veil > 0.0:
			for k in range(12):
				var th := float(k) / 12.0 * TAU + t * 0.45
				if sin(th) < -0.35:
					continue
				var rad := 24.0 + 24.0 * RBMHeroFx.r(k, 781)
				var cp := RIFT + Vector2(cos(th) * rad * 1.6, sin(th) * rad * 0.34 + 10.0)
				pf_front.add(cp, 36.0 + 18.0 * RBMHeroFx.r(k, 782), 9 + k % 7, Color(0.10, 1.0 - veil, 0.34, 1.0), k % 2 == 1, float(k % 4) * PI * 0.5)
		# 足元に広がる影と、熱の揺らぎ
		var sh := RBMHeroFx.ramp(t, 2.85, FINAL)
		var sw := 30.0 + 130.0 * pow(sh, 1.5)
		disc(b_norm, target + Vector2(0, 2), sw, sw * 0.2, Color(0.03, 0.01, 0.03, 0.15 + 0.55 * sh))
		if q > 0.5:
			pass
		view["shake"] = Vector2(sin(t * 38.0), cos(t * 33.0)) * (0.8 + 3.2 * near)
	# 着弾
	var a := t - FINAL
	if a < 0.0:
		return
	set_post({"flash": 0.16 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.16)), "flash_col": Color(1, 0.97, 0.92)})
	if a < 0.1:
		set_post({"impact": 1.0, "impact_hi": Vector3(c7.r, c7.g, c7.b), "impact_lo": Vector3(0.1, 0.0, 0.03), "impact_cut": 0.38})
	if a < 0.5:
		set_post({"chroma": 0.005 * maxf(0.0, 1.0 - a / 0.25), "radial": 0.08 * maxf(0.0, 1.0 - a / 0.18), "focus_world": target})
	view["shake"] = hit_shake(a, 60.0, 80.0, 1.0)
	flecks(b_front, target + Vector2(0, -30), a, 1.1, 110, 1450, 1000.0, c7, c5, -PI * 0.5, PI * 1.7, 240.0, 1.8)
	# 火の粉
	embers(b_front, Rect2(target + Vector2(-140, -30), Vector2(280, 30)), t, 40, 1600, 120.0, c6, 1.0 - RBMHeroFx.ramp(a, 1.5, 2.4), 1.6, 14.0)

## 着弾: 石畳が大きく割れ、爆炎が画面の上まで噴き上がり、冷えて黒い煙の柱になって消える
func _final_blast(t: float, glows: Array) -> void:
	var a := t - FINAL
	var ground := _final_target() + Vector2(0, 8)
	var out2 := 1.0 - RBMHeroFx.ramp(a, 1.5, 2.1)
	show_book(plume, ground + Vector2(0, -2), 1.95, a, {"speed": 1.25, "start": 0.10, "kick": 0.46, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(a, 0.4, 1.0), "erode": RBMHeroFx.ramp(a, 0.62, 1.7), "light": 1.0, "stretch": Vector2(1.4, 1.0)})
	show_book(air, ground + Vector2(6, -72), 2.35, a, {"speed": 1.2, "start": 0.09, "kick": 0.14, "heat": 1.0 - 0.55 * RBMHeroFx.ramp(a, 0.24, 0.8), "erode": RBMHeroFx.ramp(a, 0.42, 1.35), "light": 0.95})
	show_kit(kit, ground, 3.05, a, {"life": 1.75, "out": out2, "dust": 2.3, "speed": 1.0, "light": 0.95, "heat": 1.0, "cool": 0.65})
	show_wave(gust, ground, a, {"reach": 760.0, "speed": 3.0, "life": 1.05, "trail": 140.0, "lead": 4.6})
	show_wave(gust2, ground, a - 0.12, {"reach": 460.0, "speed": 3.6, "life": 0.85, "trail": 76.0, "lead": 2.8})
	if a >= 0.0:
		debris(rk, null, ground, a, 26, 1400, {"speed": 270.0, "up": 500.0, "size": 12.0, "life": 1.7, "area": Vector2(66, 18), "hot": 0.4})
		debris(rk_back, null, ground + Vector2(0, -8), a, 18, 1420, {"speed": 290.0, "up": 560.0, "size": 10.0, "life": 1.7, "area": Vector2(66, 18), "hot": 0.4})
	var g := glow3()
	var lc := Color(g.x, g.y, g.z)
	var lights := []
	if a >= 0.0:
		lights.append([ground, 48.0, 300.0, lc, 2.2 * exp(-2.0 * a) + 0.4 * exp(-0.7 * a) * out2])
	else:
		for i in range(mini(count, 4)):
			if float(glows[i]) > 0.02:
				lights.append([Vector2(targets[i]) + Vector2(0, 5), 18.0, 74.0, lc, minf(1.4, float(glows[i]))])
		var q := RBMHeroFx.ramp(t, GIANT_START, FINAL)
		if q > 0.0:
			lights.append([ground, 40.0, 60.0 + 200.0 * q, lc, 1.5 * q * q * q])
	show_lights(light, lights, [[ground, 40.0 + 800.0 * (1.0 - exp(-2.6 * a)), 1.0 * exp(-2.8 * a)]] if a >= 0.0 else [], {"wave_col": g})
