extends RBMPartyFxBase
## 侍・カウンターの決め技「風神十文字」（2026-12-02 採用。試作 2026-12-02 第5版。ユーザー「すぐ跳ね返したように見せるのではなく、当たった攻撃を
## 風の力で吸収し、その蓄えた力を解放してダメージを与えるように見せたい」「竜巻をもっと大きく」）
## 0（受け止め）ボスの攻撃の力が侍に当たり、白く熱い力の粒になって風の輪に捕まる → 風の輪が侍の周りを回って力を巻き込む
## → 輪が縮みながら力を刀の柄へ押し込む（柄が脈打って光り、侍の体に風のオーラ）→ 0.25 蓄えた力を解き放って駆け抜け、十字に斬る
## → 十字に力が溜まり → 炸裂で蓄えた力が大きな竜巻になってボスを巻き上げる。
## 第6版（2026-12-02 ユーザー「突っ込んだ後に斜めになるのではなく、一直線に通り抜けてほしい」）: 居合の構えから一瞬で一直線に
## ボスの向こうへ通り抜け、背を向けたまま止まる → 遅れて通り抜けた線に斬り跡が浮かぶ → 納刀で十文字に解き放ち、竜巻。
## 動きも作り直した（rbm_battle_stage.gd の _samurai_dash_motion）: 居合の構えで溜める → 振る音で一気に駆け抜けながら
## 十字に二度斬り、ボスの向こうへ抜けて低く止まる（残像）→ 当たりの音で背を向けて納刀にかかる → 炸裂の音で刀が鞘に納まり、背後で十字が爆ぜる → 跳んで戻る。
## エフェクトは侍の動きに付く: 溜めの風・駆け抜けた道の風の筋・二度の斬撃でボスに刻まれる十字・納刀の間に光って溜まる十字
## → 炸裂（明るい段の色の風の爆発・八方の刃・竜巻、ボスの周りだけ）。侍は常にエフェクトより手前に見える。
## 時刻は rbm_samurai_wind_finish.gd と同じ（刃を放つ 0.25・到達 0.62・炸裂 0.953・残風 1.373〜2.773）。

const W0 := 0.48
const REL := 0.25
const ARRIVE := 0.62
const BURST := 0.62 + 20.0 / 60.0
const AFTER := BURST + 0.42
const AFTER_LEN := 1.40
const CUT1 := 0.30
const CUT2 := 0.35

const R_GALE := ["#1f5e52", "#2f8a72", "#5fc0a0", "#a8ead2", "#e6fff6", "#ffffff"]
const R_GALE_CORE := ["#a8ead2", "#d4f7ea", "#f0fff9", "#ffffff", "#ffffff", "#ffffff"]
const LEAF := Color("#7fb86a")
const FROST := Color("#eefcf6")
const MINT := Color("#8fd8bc")
const FLINGS := 8
const TWISTERS := 9
## 吸収した攻撃の力（白く熱い金色）
const FORCE := Color("#fff0c8")
const FORCE_HOT := Color("#ffd27a")

var charge_sw: Array = []
var dash_core: RBMHeroFxRibbon
var dash_trail: RBMHeroFxRibbon
var cuts: Array = []
var cut_cores: Array = []
var flings: Array = []
var twisters: Array = []
var gust: ColorRect
var ring: ColorRect
var b_under: RBMHeroFxBatch
var b_mid: RBMHeroFxBatch
var b_leaf: RBMHeroFxBatch
var _start := Vector2.ZERO

func duration() -> float:
	return W0 + AFTER + AFTER_LEN + 0.05

func impact() -> float:
	return W0 + BURST

func _wind(parent: Node, core: bool, seed_: float, skew: float = 1.0) -> RBMHeroFxRibbon:
	if core:
		return ribbon(parent, R_GALE_CORE, {"body": 0.45, "taper": 0.8, "skew": skew, "rough": 0.08, "streak": 0.25, "gain": 1.5, "glow": 0.6, "glow_col": Vector3(0.85, 1.0, 0.95), "seed": seed_})
	return ribbon(parent, R_GALE, {"body": 0.74, "taper": 0.75, "skew": skew, "rough": 0.3, "rough_freq": 16.0, "streak": 0.6, "glow": 0.9, "glow_col": Vector3(0.5, 0.95, 0.8), "seed": seed_})

func _build() -> void:
	ring = ring_quad(under, ["#2f8a72", "#a8ead2", "#eefcf6", "#ffffff"], {"glow_col": Color("#8fd8bc"), "glow": 0.9})
	gust = blast_quad(under, WIND_BLAST, WIND_BLAST, {"amp": 26.0, "k": 0.05, "seed": 3.7, "glow": 0.5, "glow_col": Vector3(0.6, 1.0, 0.85), "glow_r": 30.0})
	b_under = batch(under)
	for i in range(TWISTERS):
		twisters.append(ribbon(under if i % 2 == 0 else mid, R_GALE, {"body": 0.6, "taper": 0.7, "skew": 0.35, "rough": 0.4, "rough_freq": 11.0, "streak": 0.7, "glow": 0.8, "glow_col": Vector3(0.5, 0.95, 0.8), "seed": 21.0 + i * 1.3}))
	for i in range(3):
		charge_sw.append(ribbon(mid, R_GALE, {"body": 0.55, "taper": 0.7, "skew": 0.3, "rough": 0.35, "rough_freq": 12.0, "streak": 0.7, "glow": 0.7, "glow_col": Vector3(0.5, 0.95, 0.8), "seed": 11.0 + i}))
	dash_trail = _wind(mid, false, 41.0, 0.9)
	dash_core = ribbon(mid, ["#ffd27a", "#ffe6a8", "#fff2d0", "#ffffff", "#ffffff", "#ffffff"], {"body": 0.45, "taper": 0.85, "skew": 0.9, "rough": 0.08, "streak": 0.3, "gain": 1.5, "glow": 0.7, "glow_col": Vector3(1.0, 0.85, 0.55), "seed": 45.0})
	for i in range(2):
		cuts.append(_wind(mid, false, 51.0 + i))
		cut_cores.append(_wind(mid, true, 53.0 + i))
	for i in range(FLINGS):
		flings.append(_wind(mid, false, 61.0 + i))
	b_mid = batch(mid)
	b_leaf = batch(mid, false)

func _leaf(b: RBMHeroFxBatch, p: Vector2, ang: float, size_: float, c: Color) -> void:
	var d := Vector2.from_angle(ang) * size_
	var n := d.orthogonal() * 0.45
	b.quad(p - d, p - n * 0.6, p + d, p + n, c, c.darkened(0.25), c, c.lightened(0.15))

func _crescent(p: Vector2, d: Vector2, s: float) -> PackedVector2Array:
	var up := d.orthogonal()
	return RBMHeroFx.bow(p - d * s * 0.3 + up * s, p - d * s * 0.3 - up * s, s * 0.5, 22)

func _ellipse(c: Vector2, rx: float, ry: float, start: float, sweep: float, rise: float, n: int = 22) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in range(n):
		var th := start + sweep * float(k) / float(n - 1)
		pts.append(c + Vector2(cos(th) * rx, sin(th) * ry - rise * float(k) / float(n - 1)))
	return pts

func _step(t: float) -> void:
	for b in [b_under, b_mid, b_leaf]:
		(b as RBMHeroFxBatch).reset()
	var w := t - W0
	var me := actor_index()
	var foot := hero if hero != Vector2.ZERO else actor_home
	var chest := foot + Vector2(0, -22)
	if _start == Vector2.ZERO:
		_start = actor_home + Vector2(0, -22)
	var tgt := boss_chest + Vector2(-4, 2)
	# ---- 吸収: 当たった攻撃の力を風の輪が捕まえ、回して巻き込む → 輪が縮んで刀の柄へ押し込む ----
	var hilt := foot + Vector2(8, -14)
	var catch_on := t < W0 + REL + 0.02
	for i in range(charge_sw.size()):
		show_ribbon(charge_sw[i], catch_on)
	if catch_on:
		var open := RBMHeroFx.burst(t, 16.0)
		var squeeze := RBMHeroFx.ramp(t, 0.36, W0 + REL - 0.03)
		var fade := 1.0 - RBMHeroFx.ramp(t, W0 + REL - 0.04, W0 + REL + 0.02)
		for i in range(charge_sw.size()):
			var rx := lerpf(34.0 + 12.0 * float(i), 8.0, squeeze) * open
			var cy := chest + Vector2(0, -4.0 + 10.0 * float(i) - 8.0)
			cy = cy.lerp(hilt, squeeze)
			(charge_sw[i] as RBMHeroFxRibbon).set_path(_ellipse(cy, rx, rx * (0.42 - 0.1 * float(i)), t * (10.0 + 4.0 * squeeze) + float(i) * 2.1, 3.6, 0.0), 9.0 - 4.0 * squeeze)
			sp(charge_sw[i], {"head": 1.0, "tail": 0.0, "flow": t * 4.0, "fade": fade})
		# 当たった瞬間: 攻撃が来た向き（ボス側）に白い受けの閃光と、力の粒が飛び込む
		if t < 0.18:
			var hit_p := chest + (boss_chest - chest).normalized() * 16.0
			star(b_mid, hit_p, (1.0 - t / 0.18), 10, 3, 56.0, 4.0, [Color(1, 1, 1), FORCE, FORCE_HOT])
			disc(b_mid, hit_p, 18.0 * (1.0 - t / 0.18) + 4.0, 16.0 * (1.0 - t / 0.18) + 4.0, Color(1, 1, 1, 0.8 * (1.0 - t / 0.18)), Color(FORCE_HOT, 0.0), 16)
			set_post({"flash": 0.15 * (1.0 - t / 0.18), "flash_col": FORCE})
			view["shake"] = hit_shake(t, 7.0, 100.0, 0.16)
			# 攻撃の力が筋になって飛び込む
			for k in range(7):
				var dirv := (chest - boss_chest).normalized().rotated((RBMHeroFx.r(k, 9) - 0.5) * 0.9)
				var head := hit_p - dirv * (90.0 * (1.0 - t / 0.18))
				b_mid.streak(head - dirv * 40.0, head, 3.0, Color(FORCE, 0.9 * (1.0 - t / 0.18)), Color(FORCE_HOT, 0.0))
		# 力の粒: 攻撃の来た向きから飛び込み、輪に捕まって回り、最後は柄へ吸い込まれる
		for i in range(26):
			var born := RBMHeroFx.r(i, 11) * 0.12
			var pa := t - born
			if pa < 0.0:
				continue
			var p: Vector2
			var into := clampf(pa / 0.12, 0.0, 1.0)
			var from := chest + (boss_chest - chest).normalized() * (70.0 + 40.0 * RBMHeroFx.r(i, 12)) + Vector2(0, (RBMHeroFx.r(i, 13) - 0.5) * 60.0)
			var orbit_r := lerpf(30.0 + 14.0 * RBMHeroFx.r(i, 14), 3.0, squeeze)
			var th := RBMHeroFx.r(i, 15) * TAU + t * (9.0 + 6.0 * squeeze)
			var orbit := chest.lerp(hilt, squeeze) + Vector2(cos(th) * orbit_r, sin(th) * orbit_r * 0.45)
			p = from.lerp(orbit, 1.0 - pow(1.0 - into, 2.0))
			var c := FORCE if i % 3 else FORCE_HOT
			b_mid.streak(p - Vector2(cos(th + 1.6), sin(th + 1.6) * 0.45) * 12.0, p, 3.4, Color(c, fade), Color(c, 0.0))
			b_mid.dot_px(p - Vector2(1, 1), 2.0, Color(1, 1, 1, fade))
		# 蓄えた力: 柄が脈打って光り、侍の体に風のオーラ
		# 蓄えた力が体に満ちる（金色の光が体を包み、柄に集まる）
		var held := RBMHeroFx.ramp(t, 0.06, 0.3) * fade
		if held > 0.0:
			disc(b_under, chest + Vector2(0, 6), 30.0 * held, 34.0 * held, Color(FORCE_HOT, 0.35 * held), Color(FORCE_HOT, 0.0), 20)
		var store := RBMHeroFx.ramp(t, 0.3, W0 + REL - 0.04) * fade
		if store > 0.0:
			var pulse := 0.75 + 0.25 * sin(t * 40.0)
			disc(b_mid, hilt, 10.0 + 10.0 * store * pulse, 9.0 + 8.0 * store * pulse, Color(1, 1, 1, 0.95 * store), Color(FORCE_HOT, 0.0), 16)
			star(b_mid, hilt, 0.6 * store * pulse, 6, 7, 34.0, 2.4, [Color(1, 1, 1), FORCE, FORCE_HOT])
			inward(b_mid, hilt, t, 16, 8, 4.0, 46.0, 1.4, Color(FORCE, 0.95), store, 3.0)
		ally_glow(me, 0.7 * maxf(held, store), FORCE_HOT, 0.2 * store)
	# ---- 一閃: 居合の構えから一直線に通り抜ける（斜めの十字は描かない）----
	var dir := (boss_chest - _start).normalized()
	var far := boss_chest + dir * 52.0
	var streak_on := w >= REL and w < REL + 0.34
	show_ribbon(dash_trail, streak_on)
	show_ribbon(dash_core, streak_on)
	if streak_on:
		var sa := w - REL
		var reach := clampf(sa / 0.04, 0.0, 1.0)
		var pts := PackedVector2Array()
		for k in range(16):
			pts.append(_start.lerp(far, reach * float(k) / 15.0))
		var tf := 1.0 - RBMHeroFx.ramp(sa, 0.12, 0.34)
		dash_trail.set_path(pts, 22.0 * (1.0 - 0.5 * RBMHeroFx.ramp(sa, 0.04, 0.3)))
		dash_core.set_path(pts, 8.0 * (1.0 - 0.6 * RBMHeroFx.ramp(sa, 0.04, 0.24)))
		sp(dash_trail, {"head": 1.0, "tail": RBMHeroFx.ramp(sa, 0.08, 0.34), "flow": t * 6.0, "fade": tf})
		sp(dash_core, {"head": 1.0, "tail": RBMHeroFx.ramp(sa, 0.06, 0.28), "flow": t * 7.0, "fade": tf})
		if sa < 0.08:
			set_post({"flash": 0.32 * (1.0 - sa / 0.08), "flash_col": Color(1, 0.97, 0.88)})
			view["shake"] = hit_shake(sa, 6.0, 110.0, 0.1)
			# 通り抜けた瞬間のボスの上の細い白い筋
			b_mid.line(tgt - dir * 40.0, tgt + dir * 40.0, 2.4 * (1.0 - sa / 0.08), Color(1, 1, 1, 1.0), Color(1, 1, 1, 1.0))
		# 道に沿った速さの線と、出発点・到着点の土ぼこり
		var n := dir.orthogonal()
		for k in range(10):
			var off := (RBMHeroFx.r(k, 21) - 0.5) * 50.0
			var u := RBMHeroFx.r(k, 22)
			var p := _start.lerp(far, u) + n * off
			var l := 40.0 + 50.0 * RBMHeroFx.r(k, 23)
			b_mid.line(p, p - dir * l, 1.3, Color(1, 1, 1, 0.75 * tf), Color(MINT, 0.0))
		for e in [[_start + Vector2(0, 22), -1.0], [far + Vector2(0, 22), 1.0]]:
			for k in range(5):
				var dp: Vector2 = Vector2(e[0]) + Vector2(float(e[1]) * (6.0 + 22.0 * RBMHeroFx.r(k, 31)) * RBMHeroFx.burst(sa, 6.0), -3.0 - 6.0 * RBMHeroFx.r(k, 32))
				var rad := (5.0 + 5.0 * RBMHeroFx.r(k, 33)) * (0.6 + sa * 2.0)
				var k2 := 1.0 - RBMHeroFx.ramp(sa, 0.05, 0.34)
				disc(b_leaf, dp, rad, rad * 0.6, Color(0.62, 0.55, 0.46, 0.35 * k2), Color(0.62, 0.55, 0.46, 0.0), 12)
	# ---- 遅れて斬り跡が浮かぶ（通り抜けた線に沿って）→ 納刀で十文字に解き放つ ----
	var hk := RBMHeroFx.ramp(w, ARRIVE, BURST)
	var after := maxf(w - BURST, 0.0)
	var xfade := 1.0 - RBMHeroFx.ramp(after, 0.04, 0.16)
	for i in range(2):
		var at := ARRIVE if i == 0 else BURST
		var on := w >= at and xfade > 0.0
		show_ribbon(cuts[i], on)
		show_ribbon(cut_cores[i], on)
		if not on:
			continue
		var axis := dir if i == 0 else dir.orthogonal()
		var reach2 := (54.0 if i == 0 else 46.0) + 30.0 * after
		var cp := PackedVector2Array()
		for k in range(12):
			cp.append(tgt - axis * reach2 + axis * reach2 * 2.0 * float(k) / 11.0)
		var grow := RBMHeroFx.burst(w - at, 40.0)
		var heat := hk if i == 0 else 1.0
		(cuts[i] as RBMHeroFxRibbon).set_path(cp, 8.0 + 10.0 * heat)
		(cut_cores[i] as RBMHeroFxRibbon).set_path(cp, 3.0 + 5.0 * heat)
		sp(cuts[i], {"head": grow, "tail": 0.0, "flow": t * 3.0, "fade": xfade})
		sp(cut_cores[i], {"head": grow, "tail": 0.0, "flow": t * 3.5, "fade": xfade})
		if w - at < 0.08:
			set_post({"flash": 0.2 * (1.0 - (w - at) / 0.08), "flash_col": FROST})
	if w >= ARRIVE and w < BURST:
		view["dim"] = 0.32 * hk
		view["dim_col"] = Color(0.01, 0.05, 0.05)
		inward(b_mid, tgt, t, 22, 33, 8.0, 110.0, 1.3, Color(FORCE, 0.9), hk, 3.0)
		star(b_mid, tgt, 0.2 + 0.6 * hk, 8, 31, 30.0 + 36.0 * hk, 2.6, [Color(1, 1, 1), FORCE, MINT])
		view["shake"] = Vector2(sin(t * 130.0), cos(t * 170.0)) * (0.5 + 1.8 * hk)
	# ---- 炸裂: 刀が鞘に納まり、背後で十字が爆ぜる ----
	var x := w - BURST
	for i in range(FLINGS):
		show_ribbon(flings[i], x >= 0.0 and x < 0.45)
	var tw := RBMHeroFx.ramp(x, 0.05, 0.22) * (1.0 - RBMHeroFx.ramp(w, AFTER + 0.2, AFTER + AFTER_LEN))
	for i in range(TWISTERS):
		show_ribbon(twisters[i], x >= 0.0 and tw > 0.0)
	if x >= 0.0:
		set_post({"flash": 0.5 * (1.0 - RBMHeroFx.ramp(x, 0.0, 0.12)), "flash_col": Color(0.92, 1.0, 0.97), "radial": 0.03 * (1.0 - RBMHeroFx.ramp(x, 0.0, 0.25)), "focus_world": tgt})
		view["dim"] = 0.3 * (1.0 - RBMHeroFx.ramp(x, 0.1, 0.7))
		view["dim_col"] = Color(0.01, 0.05, 0.05)
		view["shake"] = hit_shake(x, 20.0, 95.0, 0.42)
		var gf := (1.0 - RBMHeroFx.ramp(x, 0.16, 0.38)) * 0.9
		if gf > 0.0:
			var data := blobs(tgt, x, 30, 701, 130.0, 80.0, 26.0, 50.0, 0.4, 0.0, 9.0)
			show_blast(gust, data, x, {"flow": x * 0.3, "cool": RBMHeroFx.ramp(x, 0.1, 0.4) * 0.2, "erode": RBMHeroFx.ramp(x, 0.12, 0.38), "fade": gf, "lump_scale": 0.62, "tone_cap": 0.9, "erode_noise": 0.4,
				"polar": 1.0, "detail": 0.6, "radial_heat": 0.36, "heat_center": w(tgt), "heat_radius": 150.0 * RBMHeroFx.burst(x, 7.0)})
		else:
			gust.visible = false
		if x < 0.45:
			var fl := 1.0 - RBMHeroFx.ramp(x, 0.18, 0.45)
			for k in range(FLINGS):
				var th := TAU * float(k) / float(FLINGS) + PI / 8.0
				var fdir := Vector2(cos(th), sin(th) * 0.75).normalized()
				var p := tgt + fdir * (16.0 + 180.0 * RBMHeroFx.burst(x, 7.0))
				(flings[k] as RBMHeroFxRibbon).set_path(_crescent(p, fdir, 26.0), 11.0)
				sp(flings[k], {"head": 1.0, "tail": 0.0, "flow": t * 5.0, "fade": fl})
		if x < 0.7:
			show_ring(ring, boss_foot + Vector2(0, 3), x, 0.7, 240.0, 6.0, 6.0, 0.016)
		else:
			ring.visible = false
		star(b_mid, tgt, RBMHeroFx.burst(x, 30.0) * (1.0 - RBMHeroFx.ramp(x, 0.05, 0.24)), 14, 41, 130.0, 14.0, [Color(MINT, 0.9), FROST, Color(1, 1, 1)])
		sparks(b_mid, tgt, x, 0.55, 46, 43, 560.0, Color(1, 1, 1), MINT, -PI * 0.5, TAU, 80.0, 1.8)
		if tw > 0.0:
			var base := boss_foot + Vector2(0, 2)
			for i in range(TWISTERS):
				var lvl := float(i) / float(TWISTERS - 1)
				var rx := (46.0 + 110.0 * pow(lvl, 1.3)) * (0.88 + 0.12 * sin(t * 3.0 + i)) * (0.6 + 0.4 * RBMHeroFx.ramp(x, 0.0, 0.3))
				var c := base + Vector2(sin(t * 2.0 + lvl * 3.0) * 8.0 * lvl, -10.0 - 236.0 * lvl * RBMHeroFx.ramp(x, 0.0, 0.4))
				var st := t * (7.0 + 2.0 * (1.0 - lvl)) + float(i) * 1.7 + (PI if i % 2 == 0 else 0.0)
				(twisters[i] as RBMHeroFxRibbon).set_path(_ellipse(c, rx, rx * 0.24, st, 2.8, 22.0), 14.0 + 10.0 * lvl)
				sp(twisters[i], {"head": 1.0, "tail": 0.0, "flow": t * 4.0, "fade": tw})
			for i in range(34):
				var q := fmod(t * (0.7 + 0.4 * RBMHeroFx.r(i, 61)) + RBMHeroFx.r(i, 62), 1.0)
				var th := q * TAU * 2.5 + RBMHeroFx.r(i, 63) * TAU
				var rad := (40.0 + 110.0 * q) * (0.7 + 0.3 * RBMHeroFx.r(i, 64))
				var p := base + Vector2(cos(th) * rad, sin(th) * rad * 0.24 - q * 240.0)
				_leaf(b_leaf, p, th * 2.0, 2.8, Color(LEAF.lightened(0.2 * RBMHeroFx.r(i, 65)), tw * sin(q * PI)))
		refract_wave(tgt, x, 0.45, 170.0, 7.0, 0.014)
	else:
		gust.visible = false
		ring.visible = false
	for b in [b_under, b_mid, b_leaf]:
		(b as RBMHeroFxBatch).commit()
