extends RBMClockFxBase
## 振り子の給仕長・登場（流れ・時刻は 2026-11-16〜17 ユーザーが採用したまま。2026-12-27 エフェクトを作り直し）:
## 意味: 「時が止まった時には、もうそこにいる」。
## 戦場が少し暗くなり、時計の刻む音 → 上から鎖に吊られた大きな懐中時計が降りてきて、振り子のように揺れながら秒針が 9 → 10 → 11 と刻む
## （刻むたびに床へ光の輪が走る）→ 12時に届いた瞬間、懐中時計にひびが走って砕ける（ガラスの板・歯車・針・真鍮の枠が飛び散る）
## → 飛び散る途中で時が止まる: かけらも、部屋に漂うちりも、宙でぴたりと止まり、順にきらめく。色が抜け、巨大な秒針の影が横切る
## → 止まった時の中、かけらの奥に給仕長が一礼して現れる → 時が動き出す（色が戻り、かけらが床に落ちて弾む）→ 身を起こして構え・題字。
## 本体は全体の1枚目（手を差し出す一礼の姿）を借り、最後に立ち姿へ。
const Kit = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_stage_fx.gd")

const T := {"dim": 0.20, "drop": 0.45, "ticks": [1.20, 1.55, 1.90], "twelve": 2.25, "burst": 2.33, "stop": 2.45, "bow": 2.80, "resume": 3.40, "rise": 3.90, "end": 4.95}
const BRASS := Color("#d8b468")
const BRASS_D := Color("#7a6030")
const TEAL := Color("#4ab8c0")
const TEAL_L := Color("#a8f0f0")
const BOW := 9
const GLASS := [Color("#3d6a78"), Color("#93ccd6"), Color("#f0feff")]
const FACE := [Color("#8a764c"), Color("#e6d9b2"), Color("#fffae6")]
const GEAR := [Color("#2a1c0c"), Color("#6b4a1c"), Color("#b98a3c"), Color("#ffe29a")]
const WATCH_R := 30.0

var k: RBMHeroFxBase
var light: ColorRect
var b_far: RBMHeroFxBatch
var b_add: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var b_chain: RBMHeroFxBatch
var watch: ColorRect
var b_behind: RBMHeroFxBatch

func duration() -> float:
	return T.end

func impact() -> float:
	return T.resume

func stops() -> Array:
	return [[T.stop, 0.08]]

func extra_poses() -> Dictionary:
	return {BOW: ["pre_all", 1]}

func pose_keys() -> Array:
	return [[0.0, BOW], [T.rise, 0]]

func _build() -> void:
	k = Kit.new()
	add_child(k)
	k.back = back
	k.front = front
	k.stage_bg()
	light = k.light_quad(back, 147.0, {"wall": 0.60})
	b_far = pixel_batch(back, false)
	b_chain = pixel_batch(front, false)
	watch = dial_quad(front, {"seed": 3.0, "thick": 4.0})
	b_behind = pixel_batch(back, false)
	b_front = pixel_batch(front, false)
	b_add = pixel_batch(front)

## 懐中時計の揺れ（降りてくる間は大きく、12時へ近づくほど小さく）
func _swing(t: float) -> float:
	var amp := 0.35 * (1.0 - RBMHeroFx.ramp(t, T.drop, T.stop))
	return amp * sin((t - T.drop) * 3.2)

## 止まった時の中で、色が抜けていく広がり（0〜1）
func _drain(t: float) -> float:
	return RBMHeroFx.ramp(t, T.stop, T.stop + 0.3)

## 部屋の時間（時が止まっている間は進まない）
func _room(t: float) -> float:
	if t < T.stop:
		return t
	return float(T.stop) + maxf(0.0, t - float(T.resume))

## 鎖（輪と、横から見た輪が交互に並ぶ）
func _draw_chain(a: Vector2, c: Vector2, fade: float = 1.0) -> void:
	var d := c - a
	var n := maxi(1, int(d.length() / 6.5))
	var dir := d.normalized()
	var side := dir.orthogonal()
	var dk := Color(0.10, 0.07, 0.03, fade)
	var md := Color(BRASS_D, fade)
	var lt := Color(BRASS.lightened(0.15), fade)
	for i in range(n):
		var m := a + dir * (6.5 * (float(i) + 0.5))
		if i % 2 == 0:
			for s in [-1.0, 1.0]:
				b_chain.line(m - dir * 3.4 + side * 1.0 * float(s), m + side * 2.6 * float(s), 2.0, dk, dk)
				b_chain.line(m + side * 2.6 * float(s), m + dir * 3.4 + side * 1.0 * float(s), 2.0, dk, dk)
			b_chain.line(m - dir * 3.0 - side * 1.0, m - side * 2.4, 1.0, lt, lt)
			b_chain.line(m - side * 2.4, m + dir * 3.0 - side * 1.0, 1.0, lt, md)
			b_chain.line(m - dir * 3.0 + side * 1.0, m + side * 2.4, 1.0, md, md)
			b_chain.line(m + side * 2.4, m + dir * 3.0 + side * 1.0, 1.0, md, md)
		else:
			b_chain.line(m - dir * 4.0, m + dir * 4.0, 2.6, dk, dk)
			b_chain.line(m - dir * 3.6, m + dir * 3.6, 1.0, lt, md)

## かけら i の、飛び始めてから a 秒の [位置, 床に落ちたか, 床に落ちてからの秒]
func _piece(o: Vector2, i: int, seed_: int, a: float, sp_: float) -> Array:
	var th := TAU * (float(i) + 0.7 * RBMHeroFx.r(i, seed_)) / 9.0 + 2.4 * RBMHeroFx.r(i, seed_ + 1)
	var v := sp_ * (0.30 + 0.70 * RBMHeroFx.r(i, seed_ + 2))
	var drag := 6.5
	var d := Vector2(cos(th), sin(th) * 0.92)
	var out := v * (1.0 - exp(-drag * a)) / drag
	var p := o + d * (6.0 + 16.0 * RBMHeroFx.r(i, seed_ + 3) + out)
	p.x = maxf(p.x, 236.0)
	var floor_y := HOME.y - 12.0 + 42.0 * RBMHeroFx.r(i, seed_ + 4)
	var g := 620.0
	var fall := maxf(0.0, a - 0.10)
	var h := maxf(0.0, floor_y - p.y)
	var tl := sqrt(2.0 * h / g)
	if fall < tl:
		return [p + Vector2(0, 0.5 * g * fall * fall), false, 0.0]
	# 一度小さく弾んで床に寝る
	var b := fall - tl
	var tb := 0.16 + 0.10 * RBMHeroFx.r(i, seed_ + 5)
	var hop := 0.0
	if b < tb:
		hop = 4.0 * (b / tb) * (1.0 - b / tb) * (4.0 + 5.0 * RBMHeroFx.r(i, seed_ + 6))
	return [Vector2(p.x + d.x * 9.0 * minf(b / tb, 1.0), floor_y - hop), b >= tb, b]

## 給仕長の体に重なる所のかけらは、体の後ろに描く
func _side(p: Vector2) -> RBMHeroFxBatch:
	return b_behind if absf(p.x - HOME.x) < 30.0 and p.y < HOME.y - 2.0 else b_front

func _shatter(t: float, o: Vector2, stopped: float) -> void:
	var a := _room(t) - float(T.burst)
	if a < 0.0:
		return
	var fade := 1.0 - RBMHeroFx.ramp(t, float(T.end) - 0.75, float(T.end) - 0.2)
	var shine := int(t * 11.0)
	# 真鍮の枠（弧に割れる）
	for i in range(5):
		var s := _piece(o, i, 140, a, 620.0)
		var c: Vector2 = s[0]
		var spin := (2.0 if i % 2 == 0 else -2.4) * minf(a, 1.1)
		var th := TAU * i / 5.0 + spin
		var sq := 0.92 if not bool(s[1]) else 0.34
		var b := _side(c)
		ring_line(b, c, WATCH_R * 0.62, 5.0, Color(GEAR[0], fade), sq, th, th + 0.95)
		ring_line(b, c, WATCH_R * 0.62, 3.0, Color(GEAR[2], fade), sq, th, th + 0.95, Color(GEAR[3], fade))
	for i in range(9):
		var s := _piece(o, i, 160, a, 760.0)
		var r := 4.5 + 6.5 * RBMHeroFx.r(i, 166)
		var lying := bool(s[1])
		k.cog(_side(s[0]), s[0], r, 8, (5.0 - 10.0 * RBMHeroFx.r(i, 167)) * minf(a, 1.2) + i, 0.34 if lying else 0.45 + 0.5 * absf(cos(a * 5.0 + i)), GEAR, fade)
	for i in range(34):
		var s := _piece(o, i, 180, a, 980.0)
		var lying := bool(s[1])
		var w_ := 3.0 + 5.0 * RBMHeroFx.r(i, 188)
		var face := 0.22 if lying else cos(a * (6.0 + 7.0 * RBMHeroFx.r(i, 189)) + i * 1.3)
		var q: Vector2 = s[0]
		k.pane(_side(q), q, w_, 190 + i, i * 1.1 + (0.0 if lying else a * 4.0), face, GLASS if i % 3 != 0 else FACE, fade)
		if stopped > 0.0 and i % 9 == shine % 9:
			k.twinkle(b_add, q, 5.0 + 5.0 * RBMHeroFx.r(i, 191), Color(TEAL_L, stopped))
		# 床に当たった時の小さな光
		var hit := float(s[2])
		if hit > 0.0 and hit < 0.10:
			k.twinkle(b_add, q, 6.0 * (1.0 - hit / 0.10), Color(0.92, 1.0, 1.0, 1.0))
	# 針（2本）
	for i in range(2):
		var s := _piece(o, i, 210, a, 560.0)
		var lying := bool(s[1])
		var ang := (1.4 + 1.1 * i) + (3.0 - 6.0 * i) * minf(a, 0.9)
		var d := Vector2(cos(ang), sin(ang) * (0.35 if lying else 1.0)) * (15.0 - 4.0 * i)
		var c: Vector2 = s[0]
		_side(c).line(c - d, c + d, 3.0, Color(GEAR[0], fade), Color(GEAR[0], fade))
		_side(c).line(c - d, c + d, 1.2, Color(BRASS, fade), Color(GEAR[3], fade))

func _step(t: float) -> void:
	for b in [b_far, b_add, b_front, b_chain, b_behind]:
		b.reset()
	k.lights = []
	k.waves = []
	k.view = view
	var stopped := RBMHeroFx.env(t, T.stop, T.stop + 0.03, T.resume - 0.001, T.resume)
	var a := t - T.resume
	var ground := HOME + Vector2(0, 2)
	view["dim"] = 0.3 * RBMHeroFx.ramp(t, 0.0, T.dim + 0.3) * (1.0 - RBMHeroFx.ramp(a, 0.2, 1.0)) + 0.14 * stopped
	view["dim_col"] = Color(0.0, 0.02, 0.05)
	# 本体: 懐中時計が砕けて時が止まってから、止まった時の中で一礼して現れる（割れる前は出さない）
	body["hidden"] = t < T.bow
	if t >= T.bow and t < T.bow + 0.12:
		body["alpha"] = RBMHeroFx.ramp(t, T.bow, T.bow + 0.12)
	# 部屋に漂うちり（時が止まると、ちりも宙で止まる）
	var room := _room(t)
	k.motes(b_add, Rect2(40, 56, 560, 200), room * 1.5, 70, 5, Color(1.0, 0.90, 0.68, 0.62 * (1.0 - RBMHeroFx.ramp(t, T.end - 0.7, T.end - 0.1))), 0.10)
	# 上から鎖に吊られた懐中時計が降りてくる（振り子のように揺れる）
	var pivot := HOME + Vector2(0, -260)
	var fall := RBMHeroFx.ramp(t, T.drop, T.drop + 0.55)
	var length := lerpf(60.0, 196.0, 1.0 - pow(1.0 - fall, 3.0))
	var ang := _swing(minf(t, T.twelve))
	var wc := pivot + Vector2(sin(ang), cos(ang)) * length
	var shat := RBMHeroFx.ramp(t, T.burst, T.burst + 0.06)
	var sec := -PI * 0.5
	var ticks: Array = T.ticks
	for tk in ticks:
		sec += PI / 6.0 * smoothstep(float(tk) - 0.03, float(tk), t)
	sec += PI / 6.0 * smoothstep(T.twelve - 0.03, T.twelve, t)
	var hot := RBMHeroFx.ramp(t, T.ticks[0], T.twelve)
	if fall > 0.0:
		# 鎖（砕けた後は切れ端が宙に残り、時が動き出すと上へ引き上げられる）
		var lift := 220.0 * RBMHeroFx.ramp(a, 0.0, 0.22)
		var end_ := wc + (pivot - wc).normalized() * WATCH_R
		if lift < 215.0:
			_draw_chain(pivot - Vector2(0, lift), end_ - Vector2(0, lift))
	if fall > 0.0 and shat < 1.0:
		show_dial(watch, wc, WATCH_R, {"squash": 0.95, "rot": -ang, "hour": 5.24, "minute": 0.0, "second": sec, "hot_mark": 0.0, "hot": hot,
			"glow": 0.2 + 0.4 * RBMHeroFx.ramp(t, T.twelve, T.burst), "crack": RBMHeroFx.ramp(t, T.twelve, T.burst), "crack_at": Vector2(0.0, 0.0), "shatter": shat})
		var sw := Vector2(wc.x, ground.y)
		b_far.quad(sw + Vector2(-26, -4), sw + Vector2(26, -4), sw + Vector2(20, 5), sw + Vector2(-20, 5), Color(0.02, 0.01, 0.01, 0.30 * fall), Color(0.02, 0.01, 0.01, 0.30 * fall), Color(0.02, 0.01, 0.01, 0.20 * fall), Color(0.02, 0.01, 0.01, 0.20 * fall))
		k.lamp(sw, 40.0, 110.0, Color(1.0, 0.80, 0.44), (0.10 + 0.10 * hot) * fall)
	else:
		watch.visible = false
	# 刻むたびに小さく揺れ、床へ光の輪が走る・12時でひびが走る
	for tk in ticks + [T.twelve]:
		var s := t - float(tk)
		if s < 0.0:
			continue
		var big := 2.0 if float(tk) == T.twelve else 1.0
		if s < 0.08:
			view["shake"] += Vector2(1.0 if int(t * 60.0) % 2 == 0 else -1.0, 0.0) * big
		if s < 0.5 and t < T.stop:
			k.ripple(Vector2(wc.x, ground.y), 16.0 + 190.0 * (1.0 - exp(-4.0 * s)), 0.20 * big * exp(-6.0 * s), Color(1.0, 0.86, 0.62))
			var tip := wc + Vector2(cos(sec - ang), sin(sec - ang)) * WATCH_R * 0.74
			k.twinkle(b_add, tip, 9.0 * big * exp(-13.0 * s), Color(1.0, 0.95, 0.78, 1.0))
			k.lamp(Vector2(wc.x, ground.y), 34.0, 130.0, Color(1.0, 0.82, 0.48), 0.16 * big * exp(-8.0 * s))
	# 砕けたかけら
	_shatter(t, wc, stopped)
	if t >= T.burst and t < T.stop:
		flecks(b_add, wc, t - T.burst, 0.3, 40, 17, 420.0, Color("#eafcff"), BRASS, 0.0, TAU, 60.0, 1.3)
		view["shake"] += hit_shake(t - T.burst, 4.0, 90.0, 0.12)
	# 時が止まる: 色が抜けていく・床を青白い波が走る・巨大な秒針の影
	var dr := _drain(t)
	time_stop_post(stopped * dr, {"vig": 0.45 * stopped * (1.0 - 0.5 * dr), "vig_col": Vector3(.0, .05, .07), "vig_r": .3 - 0.12 * (1.0 - dr)})
	sweep_hand(b_add, RBMHeroFx.ramp(t, T.stop - 0.02, T.stop + 0.26), Color(TEAL_L, 0.26))
	var st := t - T.stop
	if st >= 0.0 and st < 0.5:
		k.ripple(Vector2(wc.x, ground.y), 20.0 + 520.0 * RBMHeroFx.ramp(st, 0.0, 0.34), 0.55 * (1.0 - RBMHeroFx.ramp(st, 0.10, 0.42)), Color(0.78, 0.88, 1.0))
		refract_wave(wc, st, 0.5, 620.0, 5.0, 0.010)
	if stopped > 0.0:
		k.lamp(ground, 30.0, 150.0, Color(0.50, 0.92, 1.0), 0.26 * stopped * RBMHeroFx.ramp(t, T.bow - 0.1, T.bow + 0.25))
	# 時が動き出す: 色が一気に戻り、空気が押し出される
	if a >= 0.0:
		set_post({"flash": 0.07 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.14)), "flash_col": Vector3(.85, .98, 1.0)})
		view["shake"] += hit_shake(a, 6.0, 80.0, 0.3)
		view["hero"]["lit"] = 0.4 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.5))
		view["hero"]["lit_col"] = TEAL_L
		k.lamp(ground, 34.0, 230.0, Color(0.50, 0.92, 1.0), 0.50 * exp(-4.5 * a))
		k.ripple(ground, 20.0 + 420.0 * (1.0 - exp(-3.4 * a)), 0.50 * exp(-4.0 * a), Color(1.0, 0.86, 0.62))
		if a < 0.6:
			refract_wave(ground + Vector2(0, -40), a, 0.6, 460.0, 5.0, 0.011)
		# 床に散った細かいガラスの粉が、空気に押されて床を走る
		for i in range(46):
			var u := (a - 0.05 * RBMHeroFx.r(i, 41)) / (0.45 + 0.45 * RBMHeroFx.r(i, 42))
			if u <= 0.0 or u >= 1.0:
				continue
			var side := -1.0 if i % 2 == 0 else 1.0
			var p := ground + Vector2(side * (18.0 + (60.0 + 150.0 * RBMHeroFx.r(i, 43)) * (1.0 - pow(1.0 - u, 2.4))), -8.0 + 30.0 * RBMHeroFx.r(i, 44))
			b_add.line(p - Vector2(side * 7.0 * (1.0 - u), 0), p, 1.0, Color(TEAL_L, 0.0), Color(TEAL_L, 0.85 * (1.0 - u)))
	for i in range(4):
		var cur: Dictionary = view["allies"][i]
		cur["force"] = 0.34 * RBMHeroFx.env(a - 0.04 - 0.03 * i, 0.0, 0.06, 0.2, 0.5)
		cur["lit"] = 0.55 * exp(-4.0 * maxf(a, 0.0)) * float(a >= 0.0)
		cur["lit_col"] = Color("#b8f6ff")
	k.show_lights(light, k.lights, k.waves)
	for b in [b_far, b_add, b_front, b_chain, b_behind]:
		b.commit()
