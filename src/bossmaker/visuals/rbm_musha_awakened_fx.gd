extends "res://src/bossmaker/visuals/rbm_musha_fx.gd"
## 朽ちた機械武者（覚醒後）の単体「境」・全体「界」のエフェクト（2026-12-26）。覚醒の演出は rbm_musha_awakening_fx.gd。
## 動き・時刻・音・当たり・空間のずれ・白い画面の中の見えない斬撃・足元の墨溜まりは本番と同じ。平らな黒い三日月・黒い輪・
## 黒い棒・青白い輪だけを、白く光る刃と、そこからあふれる立体の墨・土煙・石・しずくに替える。
## 使う色は墨の黒と刃の白だけ（属性の色は技名の字だけ）。床には何も残さない。
const Dir := preload("res://src/bossmaker/visuals/rbm_musha_ink_director.gd")
const Rig := preload("res://src/bossmaker/visuals/rbm_musha_frames.gd")
const COOL := Color(0.80, 0.88, 1.0)
const STEEL_TAIL := Color(0.34, 0.41, 0.54)

## 墨の層（rbm_musha_ink_director.gd）。飛ぶ斬撃の形・斬線・味方の並びはここから読む（本番と同じ位置・時刻）。
var director

var fly: ColorRect
var glint: ColorRect
var cut_b: ColorRect
var bursts: Array[ColorRect] = []
var mist: RBMFxSprites

func _build() -> void:
	drop_size = 3.3
	super._build()
	# 飛ぶ斬撃: 進む側の縁だけが白く、内側は墨
	fly = slash_quad(front, ["#030406", "#06080d", "#0c1018", "#1b2331", "#7f92aa", "#ffffff"], {"glow_col": Vector3(0.62, 0.74, 1.0) * 0.8, "glow": 0.7, "curve": 0.50, "halo_in": 0.0})
	for i in range(8):
		pool.append(cut_quad(front, _ramp6(tone), {"glow_col": Vector3(0.80, 0.88, 1.0) * 0.7, "glow": 0.5}))
	glint = cut_quad(front, _ramp6(tone), {"glow_col": Vector3(0.80, 0.88, 1.0), "glow": 0.9})
	mist = puff_layer(front, RBMFxBook.INKFIRE, RBMFxBook.INKSMOKE)
	if kind != "single":
		cut_b = cut_quad(back, _ramp6(tone), {"glow_col": Vector3(tone.r, tone.g, tone.b) * 0.85, "glow": 0.75})
	if kind == "all":
		for i in range(4):
			bursts.append(book_quad(back, "splash_a_back", RBMFxBook.INKFIRE, RBMFxBook.INKBODY, {"seed": 5.0 + i * 3.0, "halo": 0.0, "grain": 0.03}))

func _step(t: float) -> void:
	mist.reset()
	for q in [fly, glint, cut_b]:
		if q != null:
			q.visible = false
	for q in bursts:
		q.visible = false
	super._step(t)
	mist.commit()

## 3点を通る円 [中心, 半径, 始まりの角, 終わりの角]（ほぼまっすぐなら空）
func _circle3(p0: Vector2, p1: Vector2, p2: Vector2) -> Array:
	var d := 2.0 * (p0.x * (p1.y - p2.y) + p1.x * (p2.y - p0.y) + p2.x * (p0.y - p1.y))
	if absf(d) < 2.0:
		return []
	var c := Vector2(
		(p0.length_squared() * (p1.y - p2.y) + p1.length_squared() * (p2.y - p0.y) + p2.length_squared() * (p0.y - p1.y)) / d,
		(p0.length_squared() * (p2.x - p1.x) + p1.length_squared() * (p0.x - p2.x) + p2.length_squared() * (p1.x - p0.x)) / d)
	var a0 := (p0 - c).angle()
	var am := a0 + angle_difference(a0, (p1 - c).angle())
	return [c, c.distance_to(p0), a0, am + angle_difference(am, (p2 - c).angle())]

func _r(i: int, s: int) -> float:
	return RBMHeroFx.r(i, s)

# ---------------------------------------------------------------- ④ 境
func _single(t: float) -> void:
	var cl: Dictionary = director._cut_line()
	var c: Vector2 = Vector2(cl.c) * 0.5
	var u: Vector2 = cl.u
	var n: Vector2 = cl.n
	var d: Vector2 = cl.d
	var half := float(cl.half) * 0.5
	var pa := c - u * half
	var pb := c + u * half
	# 溜め: 墨溜まりの墨が筋になって刀へ昇り、小石が浮き、まわりが沈む。振り下ろしで一気にほどける
	var hush := smoothstep(1.2, 3.1, t) * (1.0 - smoothstep(Dir.S_SWING, Dir.S_SWING + 0.14, t))
	shade.color = Color(0.012, 0.016, 0.035, 0.34 * hush)
	_rise(t)
	_hover(home, t - 1.7, t - Dir.S_SWING if t >= Dir.S_SWING else -1.0, 14, 0.85)
	if t < Dir.S_SWING:
		var bl: Array = Rig.blade(Rig.state("s0", home * 2.0))
		inward(b, Vector2(bl[0]).lerp(bl[1], 0.6) * 0.5, t, 40, 640, 14.0, 150.0, 1.0, COOL, 0.32 * smoothstep(1.6, 3.0, t), 1.2)
	_foot_dust(home + Vector2(-14, 1), t - Dir.S_SWING - 0.05, 1.35, -0.4)
	_fly_blade(t, d, u)
	var a1 := t - Dir.S_ARRIVE
	var af := t - Dir.S_CUT
	if a1 >= 0.0 and af < 0.0:
		_tense(a1, pa, pb, u, n, c)
	if af >= 0.0:
		var shut := smoothstep(0.50, 0.90, af)
		_finale(feet, af, 1.16, false, [pa - u * 16.0, pb + u * 16.0, 12.5, {"life": 0.95, "thin": 0.14, "draw": 0.04, "hold": 0.08,
			"open": 1.0 - 0.9 * shut, "decay": 0.10 * smoothstep(0.1, 0.5, af) + 0.85 * shut, "t0": 0.46, "t1": 0.46, "flow": 3.2, "seed": 3.0}])
		_hover(feet, Dir.S_CUT - Dir.S_ARRIVE - 0.12, af, 12, 0.6)
		# 空間が閉じる: 閉じた線の上を、短い白い光が下から上へ走り抜ける
		var gl := (af - 0.88) / 0.17
		if gl >= 0.0 and gl < 1.0:
			var g1 := lerpf(1.02, -0.24, gl)
			show_cut(glint, pa.lerp(pb, g1), pa.lerp(pb, g1 + 0.24), 2.6, 0.1, {"life": 1.0, "thin": 1.0, "draw": 0.01, "hold": 90.0, "open": 0.0, "decay": 0.0, "t0": 0.55, "t1": 0.35})

## 飛ぶ斬撃: 進む側の縁が白く光る墨の三日月。後ろへ墨の霧としずくを引き、真下の床を光と土ぼこりが走る。
func _fly_blade(t: float, d: Vector2, u: Vector2) -> void:
	var dur := Dir.S_ARRIVE - Dir.S_RELEASE
	var a := t - Dir.S_RELEASE
	if a < 0.0 or a > dur + 1.0:
		return
	var s := clampf(a / dur, 0.0, 1.0)
	if a < dur:
		var shp: Dictionary = director._flying_shape(s, 0.0)
		var cs: Array = shp.center
		var q := _circle3(Vector2(cs[0]) * 0.5, Vector2(cs[20]) * 0.5, Vector2(cs[40]) * 0.5)
		if not q.is_empty():
			show_slash(fly, [[q[0], q[1], float(shp.thick) * 0.60, q[2], q[3]]], 0.05, {"life": 1.0, "hold": 0.6, "draw": 0.01, "from": 0.0})
		# 後ろへ引く細い筋（刃の縁から、進む向きと逆へ）
		for i in range(22):
			var f := 0.08 + 0.84 * _r(i, 711)
			var w := sin(f * PI)
			var p := Vector2(cs[int(f * 40.0)]) * 0.5 - d * (3.0 + 8.0 * w)
			var ln := (10.0 + 34.0 * _r(i, 712)) * w * smoothstep(0.0, 0.25, s)
			var j := u * (_r(i, 713) - 0.5) * 5.0
			if i % 4 == 0:
				b.line((p + j - d * ln).round(), (p + j).round(), 1.0, Color(COOL, 0.0), Color(COOL, 0.42))
			else:
				b_ink.streak(p + j, p + j - d * ln, 1.6, Color(0.02, 0.025, 0.045, 0.9), Color(0.02, 0.025, 0.045, 0.0))
		var fl := home.lerp(feet, 0.16 + 0.84 * pow(s, 0.85))
		show_lights(light, [[fl, 26.0, 120.0, COOL, 0.42 * smoothstep(0.0, 0.2, s)]])
	# 通った所に残る墨の霧としずく
	for i in range(26):
		var rs := (i + _r(i, 721)) / 26.0
		var aa := a - rs * dur
		if aa < 0.0:
			continue
		var sh0: Dictionary = director._flying_shape(rs, 0.0)
		var cc: Array = sh0.center
		var f := 0.14 + 0.72 * _r(i, 722)
		var o := Vector2(cc[int(f * 40.0)]) * 0.5 - d * float(sh0.thick) * 0.30
		if i % 2 == 0:
			var life := 0.26 + 0.20 * _r(i, 723)
			book_puff(mist, o - d * 26.0 * (1.0 - exp(-aa * 5.0)), (9.0 + 13.0 * _r(i, 724)) * (0.7 + 0.6 * aa / life), 0.18 + 0.82 * aa / life, i, 0.0, 0.9)
		var v := -d * (30.0 + 80.0 * _r(i, 725)) + u * (_r(i, 726) - 0.5) * 80.0 + Vector2(0, -24.0)
		var gy := lerpf(home.y, feet.y, rs) + 8.0 * (_r(i, 727) - 0.3)
		var p2 := o + v * aa + Vector2(0, 330.0 * aa * aa)
		if aa < 0.7 and p2.y < gy:
			lq.add(p2, (1.4 + 2.6 * pow(_r(i, 728), 2.0)) * (1.0 - 0.5 * aa / 0.7), 0.8, 0.0, (v + Vector2(0, 660.0 * aa)) * 0.018)
	for i in range(6):
		var fi := (i + 0.6) / 6.0
		_foot_dust(home.lerp(feet, 0.16 + 0.84 * fi), a - dur * fi, 0.55 + 0.5 * fi, -0.5)

## 墨の筋を1本、つやのある液体で描く。pts: 点の並び（尾 → 頭）、fr: その点が体の手前か
func _rope(pts: Array, fr: Array, r0: float, r1: float, amount: float) -> void:
	var n := pts.size()
	if n < 2:
		return
	for j in range(n):
		var p: Vector2 = pts[j]
		var v: Vector2 = (Vector2(pts[j + 1]) - p) if j < n - 1 else (p - Vector2(pts[j - 1]))
		var r := lerpf(r0, r1, float(j) / (n - 1)) * amount
		(lq if fr[j] else lq_floor).add(p, r, 0.85, 0.0, v * 0.9)

## ④の溜め: 足元の墨溜まりから墨の筋がゆっくり昇り、手元に集まる（道筋・時刻は本番の _draw_rise と同じ）
func _rise(t: float) -> void:
	if t < Dir.S_RISE or t > Dir.S_FULL + 0.25:
		return
	var bl: Array = director._blade_now()
	if bl.is_empty():
		return
	var hm := home * 2.0
	var hand: Vector2 = bl[0]
	var tip: Vector2 = bl[1]
	for i in range(7):
		var st := Dir.S_RISE + 0.08 * i
		var g := pow(smoothstep(st, st + 0.85, t), 1.3)
		var gt := smoothstep(st + 0.6, st + 1.4, t)
		if g <= 0.0 or gt >= 1.0:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var p0: Vector2 = hm + Vector2(side * (16.0 + 58.0 * director._h(float(i), 1.0)), 1.0)
		var p1: Vector2 = p0 + Vector2(side * (30.0 + 26.0 * director._h(float(i), 2.0)), -70.0 - 50.0 * director._h(float(i), 3.0))
		var pts := []
		var fr := []
		for j in range(18):
			var f := lerpf(gt, g, j / 17.0)
			pts.append((p0.lerp(p1, f).lerp(p1.lerp(hand, f), f)) * 0.5 + Vector2(sin(f * 9.0 - t * 5.0 + i) * 1.1, 0.0))
			fr.append(i % 3 == 0)
		_rope(pts, fr, 1.1, 2.7, 1.0)
	for i in range(16):
		var t0 := Dir.S_RISE + 0.1 * i
		var s := smoothstep(t0, t0 + 0.9, t)
		if s <= 0.0 or s >= 1.0:
			continue
		var ang: float = director._h(float(i), 5.0) * TAU
		var from: Vector2 = (hm + Vector2(cos(ang) * (80.0 + 80.0 * director._h(float(i), 6.0)), -30.0 - 120.0 * director._h(float(i), 7.0) + sin(ang) * 20.0)) * 0.5
		var to: Vector2 = hand.lerp(tip, 0.1 + 0.85 * director._h(float(i), 8.0) * smoothstep(Dir.S_COAT, Dir.S_FULL, t)) * 0.5
		var e := pow(s, 2.0)
		lq.add(from.lerp(to, e), 2.0 * (1.0 - 0.5 * e), 0.8, 0.0, (to - from) * 0.09 * s)

## 着弾〜空間が斬れるまで: 相手の体を抜けた白い線が、張りつめたまま残る。まわりの墨と小石が線へ引かれていく。
func _tense(a: float, pa: Vector2, pb: Vector2, u: Vector2, n: Vector2, c: Vector2) -> void:
	var dur := Dir.S_CUT - Dir.S_ARRIVE
	var ten := smoothstep(0.28, dur, a)
	shade.color = Color(0.012, 0.016, 0.035, 0.44 * ten)
	view["dim"] = 0.35 * ten
	var jit := n * (0.6 * sin(a * 70.0) * ten)
	var w := lerpf(7.5, 2.5, smoothstep(0.02, 0.20, a)) + 0.9 * ten
	show_cut(glint, pa + jit, pb + jit, w, a, {"life": 9.0, "thin": 1.0, "draw": 0.035, "hold": 90.0, "open": 0.0, "decay": 0.10 * (1.0 - ten), "t0": 0.5, "t1": 0.5, "flow": 1.6, "seed": 5.0})
	show_lights(light, [[feet, 30.0, 140.0, COOL, 0.75 * _flash(a, 0.05, 0.30) + 0.30 * ten]])
	flecks(b, c, a, 0.36, 30, 731, 360.0, Color.WHITE, STEEL_TAIL, (-n).angle() if n.x > 0.0 else n.angle(), PI * 0.9, 220.0, 1.1)
	_foot_dust(feet, a, 1.1)
	drops(lq, c, a, 22, 733, {"speed": 270.0, "size": 4.0, "life": 0.85, "spread": PI * 1.2, "area": Vector2(12, 24), "grav": 640.0, "floor": feet.y + 12.0})
	# 線の縁から墨が玉になって落ちる
	for i in range(9):
		var f := 0.12 + 0.085 * i + 0.03 * _r(i, 741)
		var base := pa.lerp(pb, f) + Vector2(0, 2)
		var t0 := 0.10 + 0.30 * _r(i, 742)
		var hang := 0.22 + 0.18 * _r(i, 743)
		var q := a - t0
		if q <= 0.0:
			continue
		if q < hang:
			lq.add(base + Vector2(0, 2.4 * q / hang), 2.3 * q / hang, 0.8)
		else:
			var y := base.y + 2.4 + 340.0 * (q - hang) * (q - hang)
			if y < maxf(feet.y + 6.0, base.y + 4.0):
				lq.add(Vector2(base.x, y), 1.9, 0.7, 0.0, Vector2(0, 680.0 * (q - hang) * 0.018))
	# 引き寄せられる墨の粒と、細い光
	for i in range(34):
		var t0 := 0.20 + 0.42 * _r(i, 751)
		var s := (a - t0) / 0.42
		if s <= 0.0 or s >= 1.0:
			continue
		var tgt := pa.lerp(pb, 0.10 + 0.80 * _r(i, 752))
		var side := 1.0 if i % 2 == 0 else -1.0
		var src := tgt + n * side * (46.0 + 60.0 * _r(i, 753)) + u * (_r(i, 754) - 0.5) * 60.0
		var e := pow(s, 2.4)
		var p := src.lerp(tgt, e)
		if i % 3 == 0:
			b.line((p - (tgt - src).normalized() * (5.0 + 20.0 * s)).round(), p.round(), 1.0, Color(COOL, 0.0), Color(COOL, 0.55 * s))
		else:
			lq.add(p, 2.5 * (1.0 - 0.5 * e) * smoothstep(0.0, 0.2, s), 0.8, 0.0, (tgt - src) * 0.10 * pow(s, 1.4))
	_hover(feet, a - 0.12, -1.0, 12, 0.6)

## 小石がふるえながら浮く（a: 浮き始めてから）。af >= 0 なら、浮いていた所から外へはじけ飛ぶ。
func _hover(o: Vector2, a: float, af: float, n: int, k: float, lit: float = 1.0) -> void:
	if a <= 0.0 or af > 0.9:
		return
	for i in range(n):
		var th := (i + 0.5 * _r(i, 761)) * TAU / n
		var rr := (26.0 + 60.0 * _r(i, 762)) * lerpf(1.0, 1.25, k)
		var base := o + Vector2(cos(th) * rr, sin(th) * rr * 0.30)
		var up := maxf(0.0, a - 0.5 * _r(i, 763))
		var h := (6.0 + 40.0 * _r(i, 764)) * k * smoothstep(0.0, 1.9, up) + 1.2 * sin(a * (5.0 + 3.0 * _r(i, 765)) + i) * smoothstep(0.0, 0.3, up)
		var p := base - Vector2(0, h)
		var fade := smoothstep(0.0, 0.12, up)
		if af > 0.0:
			var dv := Vector2(cos(th), sin(th) * 0.4 - 0.5) * (170.0 + 230.0 * _r(i, 766))
			p += dv * (1.0 - exp(-3.0 * af)) / 3.0 + Vector2(0, 330.0 * af * af)
			if p.y > base.y + 6.0:
				continue
		book_rock(rkf if sin(th) > 0.0 else rk, p, 4.0 + 5.5 * _r(i, 767), i, a * (0.25 + 0.5 * _r(i, 768)) + maxf(af, 0.0) * 2.0, 0.0, 0.0, 0.62 * lit, fade)

# ---------------------------------------------------------------- ⑤ 界
func _all(t: float) -> void:
	# 味方の足元の位置には画面の揺れが入っている。この層も揺らすので、二重に揺れないように引いておく
	var sh: Vector2 = director.shake
	var fm: Vector2 = (director._feet_mean() - sh) * 0.5
	var tgs: Array = director._targets()
	for tg in tgs:
		tg.c = Vector2(tg.c) - sh
		tg.foot = Vector2(tg.foot) - sh
	_shake_off(t - Dir.A_CHIBURI)
	_gather(t)
	_click(t - Dir.A_CLICK, 0.7)
	_click(t - Dir.A_CLICK2, 1.15)
	_still_leaves(fm, t)
	# 遅れて入る見えない斬撃: 白い刃の線が一人ひとりの体を抜け、裂けた線が墨になって残る
	var af := t - Dir.A_IMPACT
	var a1 := t - Dir.A_SWEEP
	if a1 >= 0.0 and af < 0.7:
		var lights := []
		for tg in tgs:
			var i: int = tg.i
			var foot_: Vector2 = Vector2(tg.foot) * 0.5
			var hot := 0.0
			for j in range(Dir.FLASH_CUTS.size()):
				var cd: Array = Dir.FLASH_CUTS[j]
				var a := a1 - float(cd[0]) - Dir.FLURRY_STAGGER * float(tg.rank)
				if a < 0.0:
					continue
				var ang: float = float(cd[1]) + (director._h(float(j * 7 + i), 740.0) - 0.5) * 26.0
				var cc: Vector2 = (Vector2(tg.c) + Vector2((director._h(float(j * 3 + i), 741.0) - 0.5) * 10.0, (director._h(float(j + i * 5), 742.0) - 0.5) * 34.0)) * 0.5
				var dv: Vector2 = director._cut_dir(ang)
				if a < 0.28:
					show_cut(pool[(j * 4 + i) % 16], cc - dv * 46.0, cc + dv * 50.0, 2.8, a, {"life": 0.28, "draw": 0.035, "hold": 0.06, "open": 0.85, "flow": 5.0, "seed": 1.7 * j + i})
					flecks(b, cc, a, 0.22, 5, 800 + j * 9 + i, 300.0, Color.WHITE, STEEL_TAIL, dv.angle(), PI * 0.5, 120.0, 1.0)
					hot = maxf(hot, _flash(a, 0.03, 0.14))
				if a < 0.6:
					drops(lq, cc, a, 4, 840 + j * 9 + i, {"speed": 230.0, "size": 3.4, "life": 0.6, "spread": PI * 1.5, "area": Vector2(8, 14), "grav": 640.0, "floor": foot_.y + 6.0})
				var gone := smoothstep(0.0, 0.14, af)
				if a > 0.10 and gone < 1.0:
					var e := dv * 40.0 * (1.0 + 0.5 * gone)
					var nn := Vector2(-dv.y, dv.x)
					var wd := 1.0 + 0.5 * sin(j * 2.1 + i)
					var c2 := Color(0.02, 0.025, 0.045, minf(1.0, (a - 0.10) / 0.08) * (1.0 - gone) * lerpf(1.0, 0.6, smoothstep(0.3, 0.9, a)))
					b_ink.tri(cc - e, cc + nn * wd, cc + e, c2, c2, c2)
					b_ink.tri(cc - e, cc - nn * wd, cc + e, c2, c2, c2)
			lights.append([foot_, 22.0, 84.0, COOL, 0.42 * hot])
			if af >= 0.0:
				drops(lq, Vector2(tg.c) * 0.5, af - 0.015 * float(tg.rank), 16, 900 + i * 7, {"speed": 330.0, "size": 4.2, "life": 0.95, "spread": PI * 1.3, "area": Vector2(16, 26), "grav": 660.0, "floor": foot_.y + 10.0})
		show_lights(light, lights)
	if af < 0.0:
		return
	# 界: 横一文字。画面の端から端まで、白い線が味方全員を抜けて走り、上下へ裂けて墨があふれる（武者の後ろを通る）
	# 線は画面の同じ高さに置いたまま、まわりだけが揺れる（白と黒の線が揺れて激しくちらつかないように）
	var y := roundf(fm.y - 22.0 - sh.y * 0.5)
	var op := {"life": 0.54, "thin": 0.10, "draw": 0.055, "hold": 0.085, "open": 1.0, "t0": 0.06, "t1": 0.06, "flow": 4.0, "seed": 2.0, "persp": 0.55}
	var pr := Vector2(770, y - 7.0)
	var pl := Vector2(-90, y + 2.0)
	show_cut(cut_b, pr, pl, 18.0, af, op)
	_finale(fm, af, 1.40, false, [pr, pl, 18.0, op])
	# 同じ一本の線を、武者より右は武者の後ろだけに出す
	if cut.visible:
		cut.size.x = maxf(1.0, home.x - 16.0 - cut.position.x)
		sp(cut, {"size": cut.size})
	# 一人ひとりの足元から噴く墨
	for tg in tgs:
		var i2: int = int(tg.i) % 4
		var a2 := af - 0.02 - 0.03 * float(tg.rank)
		show_book(bursts[i2], Vector2(tg.foot) * 0.5 + Vector2(0, 5), 0.66 + 0.08 * float(i2 % 2), a2, {"speed": 1.05, "start": 0.05, "kick": 0.12, "heat": 0.0, "erode": smoothstep(0.22, 0.66, a2), "flip": i2 % 2 == 1, "lit": Vector3(0.8, 0.85, 0.95), "lit_k": 0.14 * (1.0 - smoothstep(0.05, 0.5, a2))})

## 血振り: 納める前に、刀身の墨が前へ振り飛ばされる
func _shake_off(a: float) -> void:
	if a < -0.04 or a > 1.0:
		return
	var bl: Array = Rig.blade(Rig.state("a3", home * 2.0))
	for i in range(34):
		var f := 0.25 + 0.85 * _r(i, 651)
		var o: Vector2 = Vector2(bl[0]).lerp(bl[1], f) * 0.5
		var aa := a + 0.04 - 0.03 * (1.0 - f) - 0.05 * _r(i, 652)
		if aa <= 0.0:
			continue
		var th := PI * 1.12 + (_r(i, 653) - 0.5) * 0.8
		var v := Vector2.from_angle(th) * (120.0 + 250.0 * _r(i, 654)) * (0.5 + 0.7 * f) + Vector2(0, -22.0)
		var k := (1.0 - exp(-2.4 * aa)) / 2.4
		var p := o + v * k + Vector2(0, 330.0 * aa * aa)
		if p.y > home.y + 3.0 + 7.0 * _r(i, 655):
			continue
		lq.add(p, (1.3 + 3.4 * pow(_r(i, 656), 2.5)) * smoothstep(0.0, 0.05, aa), 0.8, 0.0, (v * exp(-2.4 * aa) + Vector2(0, 660.0 * aa)) * 0.024)

## ⑤の溜め: 足元の墨が床を這い、体のまわりを渦になって昇り、腰の刀（鯉口）へ吸い込まれる。吸い込んだ後は小石だけが浮いて、静かに張りつめる
func _gather(t: float) -> void:
	var a := t - Dir.A_STANCE
	var dur := Dir.A_GATHER_END - Dir.A_STANCE
	if a < 0.0 or t > Dir.A_FLASH:
		return
	_foot_dust(home, a - 0.10, 0.95)
	_hover(home, a - 0.7, -1.0, 16, 0.85)
	var kp: Vector2 = director._koiguchi() * 0.5
	var g := smoothstep(0.0, dur, a)
	inward(b, kp, t, 46, 660, 16.0, 165.0, 1.0, COOL, 0.30 * smoothstep(0.2, dur, a), 1.1 + 0.5 * g)
	if a > dur + 0.1:
		return
	var flow := smoothstep(0.0, 0.18, a) * (1.0 - smoothstep(dur - 0.25, dur + 0.05, a))
	for i in range(7):
		var ph := fposmod(a * 0.80 + a * a * 0.22 + i / 7.0, 1.0) * 1.35
		var th0 := i * TAU / 7.0 + 0.5 * _r(i, 661)
		var r0 := (64.0 - 24.0 * g) * (0.85 + 0.3 * _r(i, 662))
		var pts := []
		var fr := []
		for j in range(17):
			var f := ph - 0.35 + 0.35 * j / 16.0
			if f <= 0.0 or f >= 1.0:
				continue
			var th := th0 + f * f * 4.4
			var rr := r0 * pow(1.0 - f, 0.8)
			pts.append(Vector2(lerpf(home.x, kp.x, f) + cos(th) * rr, lerpf(home.y + 1.0, kp.y, pow(f, 1.7)) + sin(th) * rr * 0.28))
			fr.append(sin(th) > -0.1)
		_rope(pts, fr, 0.9, 2.7, flow)
	for i in range(22):
		var ph := fposmod(a / 0.9 + _r(i, 671), 1.0)
		var th := _r(i, 672) * TAU
		var from := kp + Vector2(cos(th) * (75.0 + 75.0 * _r(i, 673)), sin(th) * (50.0 + 45.0 * _r(i, 674)))
		var e := pow(ph, 2.2)
		lq.add(from.lerp(kp, e), 2.0 * (1.0 - 0.6 * e) * flow, 0.8, 0.0, (kp - from) * 0.11 * ph)

## 鍔鳴り: 鯉口で光る小さな一点と、床をうすく走る空気の輪
func _click(a: float, k: float) -> void:
	if a < 0.0 or a > 0.7:
		return
	var p: Vector2 = (director._koiguchi() * 0.5).round()
	if a < 0.20:
		var q := 1.0 - a / 0.20
		var ln := (13.0 * q + 2.0) * k
		var c := Color(1, 1, 1, q)
		for dv in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			b.line(p, (p + dv * ln * (1.0 if dv.y == 0.0 else 0.6)).round(), 1.0, c, Color(COOL, 0.0))
		b.dot_px(p, 2.0, c)
	flecks(b, p, a, 0.30, int(12 * k), 951, 190.0 * k, Color.WHITE, STEEL_TAIL, -PI * 0.5, PI * 1.1, 260.0, 1.0)
	show_wave(wave, home + Vector2(0, 2), a, {"reach": 190.0 * k, "speed": 3.6, "life": 0.62, "lead": 1.0, "trail": 20.0, "squash": .30, "power": 0.42 * k})
	_foot_dust(home, a, 0.62 * k)

## 納めた後の静かな間に落ちてくる笹の葉。見えない斬撃が届いた瞬間、空中で二つに切れる。
func _still_leaves(fm: Vector2, t: float) -> void:
	var a := t - Dir.A_CLICK2 - 0.05
	if a < 0.0 or a > 3.4:
		return
	for i in range(9):
		var a0 := a - 0.07 * i
		if a0 <= 0.0:
			continue
		var cut_at := Dir.A_SWEEP + 0.04 + 0.08 * _r(i, 961) - Dir.A_CLICK2 - 0.05 - 0.07 * i
		var af := a0 - cut_at
		var tt := minf(a0, cut_at)
		var p := Vector2(fm.x - 110.0 + 250.0 * (i + 0.6 * _r(i, 962)) / 9.0, fm.y - 166.0 + 44.0 * _r(i, 963))
		p += Vector2(sin(tt * 2.3 + i * 1.9) * 9.0, 86.0 * tt * (0.8 + 0.3 * _r(i, 964)))
		var th := i * 1.3 + sin(tt * 2.6 + i) * 0.9
		var ln := 6.4 + 2.4 * _r(i, 965)
		var dv := Vector2.from_angle(th) * ln
		var nn := Vector2(-dv.y, dv.x).normalized() * 2.0
		var c := Color("#5d7a35").lerp(Color("#a3bd58"), _r(i, 966))
		c.a = smoothstep(0.0, 0.25, a0)
		if af < 0.0:
			b_leaf_f.tri(p - dv, p + nn, p + dv, c, c, c)
			b_leaf_f.tri(p - dv, p - nn, p + dv, c.darkened(0.3), c.darkened(0.3), c.darkened(0.3))
			continue
		c.a = 1.0 - smoothstep(0.5, 0.9, af)
		if af < 0.09:
			b.line((p - Vector2(9, -5)).round(), (p + Vector2(9, -5)).round(), 1.0, Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9 * (1.0 - af / 0.09)))
		for sv in [-1.0, 1.0]:
			var sd: float = sv
			var turn: float = sd * af * (3.0 + 2.0 * _r(i, 967))
			var o := p + Vector2(sd * 15.0 * (1.0 - exp(-4.0 * af)), 20.0 * af + 70.0 * af * af)
			var dh := (dv * sd * 0.5).rotated(turn)
			var nh := nn.rotated(turn)
			b_leaf_f.tri(o - dh + nh * 0.9, o - dh - nh * 0.9, o + dh, c, c.darkened(0.25), c)
