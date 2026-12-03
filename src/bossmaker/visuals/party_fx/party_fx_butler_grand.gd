extends RBMPartyFxBase
## 老執事・氷属性大魔法の決め技「氷獄晶」（2026-12-02 採用。試作 2026-11-30）: 詠唱と放つ所までは今の技のまま。最後の決め技（2.4秒）だけ。
## ボスの足元から霜が地面を這って広がり、冷気が立ち上る（魔法陣が光る）→ 0.72秒（今の ice_burst の音）に
## 巨大な氷の結晶の塊が一気に生えてボスを閉じ込める（白い閃光・揺れ）→ 結晶の中で光が脈打ち、表面を光がなでる
## → ひびが走って砕け散る（破片・冷気の爆発・きらめき）→ 破片が落ち、霧と雪が残る。
## 時刻はステージの決め技（rbm_battle_stage.gd の _butler_finish_progress: 長さ 2.4・音 0.72・揺れ 0.72〜0.98）。
## 第3版（2026-11-30 夜 ユーザー「音が合ってない・氷の見た目がかっこよくないまま」）: 0.72（ice_burst）でボスを閉じ込める巨大な
## ギザギザの氷の柱（半透明、中でボスが透ける）と、周りに放射状の大きな氷の破片が一気に噴き上がる＋段の色の冷気の爆発
## → 1.5 でひび（ice_impact_light を足す）→ 1.78 で砕け散る（ice_end＋ice_impact_heavy を足す）。

const FREEZE := 0.72
const CRACK := 1.5
const SHATTER := 1.78

var b_back: RBMHeroFxBatch
var b_under_ice: RBMHeroFxBatch
var b_ice: RBMHeroFxBatch
var b_glow: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var mist: ColorRect
var ring: ColorRect

const MIST := ["#1c2a40", "#263854", "#314766", "#3d5679", "#4b678c", "#5c7aa0", "#708fb4", "#86a5c8"]
## 閉じ込める巨大な氷の柱の長さ・太さの半分
const CORE_L := 230.0
const CORE_W := 34.0
## 周りの氷の破片: [角度（上=0・右が正、度）, 長さ, 太さの半分, 1 ＝ボスの後ろ / 0 ＝手前]
const SPIRES := [
	[-66, 130, 17, 1], [-46, 172, 20, 1], [-26, 200, 22, 1], [24, 196, 22, 1], [44, 170, 20, 1], [66, 128, 17, 1], [-84, 86, 14, 1], [84, 90, 14, 1],
	[-72, 66, 13, 0], [-50, 54, 12, 0], [52, 56, 12, 0], [74, 68, 13, 0], [-30, 40, 11, 0], [32, 42, 11, 0]]

## 何回も当たる攻撃: 閉じ込める（0.72）・ひび（1.5）で小さな数字、砕け散る（1.78）で合計。
## 砕ける時刻の命中は rbm_battle_stage.gd の _butler_finish_progress が出す（SHATTER と同じ値）。
func hits() -> Array:
	return [FREEZE, CRACK]

func strike_time() -> float:
	return SHATTER

func duration() -> float:
	return 2.4

func impact() -> float:
	return FREEZE

func _build() -> void:
	b_under_ice = batch(under, false)
	b_back = batch(under)
	ring = ring_quad(under, ["#2f78d8", "#8cc8ff", "#cdeaff", "#ffffff"], {"glow_col": Color("#8cc8ff"), "glow": 0.8})
	mist = blast_quad(under, ICE_BLAST, ICE_BLAST, {"amp": 28.0, "k": 0.06, "seed": 3.9, "glow": 0.5, "glow_col": Vector3(0.45, 0.8, 1.0), "glow_r": 30.0})
	b_ice = batch(front, false)
	b_glow = batch(front)
	b_front = batch(front)

func _step(t: float) -> void:
	for b in [b_back, b_under_ice, b_ice, b_glow, b_front]:
		(b as RBMHeroFxBatch).reset()
	var c5 := col(5)
	var c6 := col(6)
	var c7 := col(7)
	var ice_light := Color("#e6f6ff")
	var ice_dark := Color("#2f6fc0")
	var foot := boss_foot + Vector2(0, 4)
	var cold := RBMHeroFx.ramp(t, 0.0, FREEZE) * (1.0 - RBMHeroFx.ramp(t, SHATTER + 0.2, 2.4))
	view["dim"] = 0.34 * cold
	view["dim_col"] = Color(0.02, 0.05, 0.13)
	set_post({"vig": 0.35 * cold, "vig_col": Vector3(0.02, 0.06, 0.16), "desat": 0.12 * cold})
	# ---- 霜が這う: 足元から地面に氷の筋が放射状に伸び、魔法陣、立ち上る冷気 ----
	var creep := RBMHeroFx.ramp(t, 0.0, FREEZE)
	var gone := RBMHeroFx.ramp(t, SHATTER, 2.3)
	if gone < 1.0:
		var a_frost := 0.9 * (1.0 - gone)
		for k in range(14):
			var th := float(k) / 14.0 * TAU + RBMHeroFx.r(k, 7) * 0.3
			var reach := (60.0 + 70.0 * RBMHeroFx.r(k, 8)) * creep
			var prev := foot
			for j in range(4):
				var p := foot + Vector2(cos(th + (RBMHeroFx.r(k * 4 + j, 9) - 0.5) * 0.3) * reach * float(j + 1) / 4.0, sin(th) * reach * 0.22 * float(j + 1) / 4.0)
				b_back.line(prev, p, 1.6 - j * 0.3, Color(c6, a_frost), Color(c5, a_frost * 0.6))
				prev = p
		circle_line(b_back, foot, 20.0 + 90.0 * creep, 1.6, Color(c6, 0.7 * (1.0 - gone)), 40, 0.28)
		circle_line(b_back, foot, 12.0 + 70.0 * creep, 1.0, Color(c7, 0.5 * (1.0 - gone)), 36, 0.28)
	if t < FREEZE:
		for i in range(16):
			var q := fmod(t * 1.2 + RBMHeroFx.r(i, 11), 1.0)
			var p := foot + Vector2((RBMHeroFx.r(i, 12) - 0.5) * 120.0, -q * 90.0)
			b_glow.streak(p + Vector2(0, 10), p, 1.4, Color(c6, 0.5 * sin(q * PI) * creep), Color(c5, 0.0))
		# 小さな結晶が先に芽を出す
		for k in range(5):
			var u := (float(k) - 2.0) / 2.0
			var g := RBMHeroFx.ramp(t, 0.25 + absf(u) * 0.1, FREEZE)
			ice_shard(b_ice, b_glow, foot + Vector2(u * 60.0, 4.0), Vector2(u * 0.5, -1).normalized(), 22.0 * g, 5.0, {"seed": 900 + k * 7})
		view["shake"] = Vector2(sin(t * 50.0), cos(t * 41.0)) * 1.2 * creep * creep
	# ---- 凍結: 巨大な結晶の塊 ----
	var a := t - FREEZE
	if a >= 0.0:
		if a < 0.08:
			set_post({"flash": 0.55 * (1.0 - a / 0.08), "flash_col": Color(0.85, 0.95, 1.0)})
		view["shake"] = hit_shake(a, 18.0, 95.0, 0.3)
		_prison(t, a, foot)
		# 段の色の冷気の爆発（凍る時と、砕ける時）
		var burst_age := a if t < SHATTER else t - SHATTER
		var big := 1.0 if t < SHATTER else 1.25
		if burst_age < 0.5:
			var fc := foot + Vector2(0, -16)
			var data := blobs(fc, burst_age, 26, 601 if t < SHATTER else 641, 150.0 * big, 56.0 * big, 30.0, 50.0, 0.4, 0.0, 9.0)
			show_blast(mist, data, burst_age, {"flow": burst_age * 0.2, "cool": RBMHeroFx.ramp(burst_age, 0.1, 0.4) * 0.3, "erode": RBMHeroFx.ramp(burst_age, 0.1, 0.42), "fade": (1.0 - RBMHeroFx.ramp(burst_age, 0.2, 0.5)) * 0.85, "erode_noise": 0.4, "tone_cap": 0.9,
				"polar": 1.0, "detail": 0.6, "lump_scale": 0.7, "radial_heat": 0.3, "heat_center": w(fc), "heat_radius": 160.0 * big * RBMHeroFx.burst(burst_age, 8.0)})
		else:
			mist.visible = false
		refract_wave(boss_chest, a, 0.45, 160.0, 6.0, 0.01)
	else:
		mist.visible = false
		ring.visible = false
	var snow := RBMHeroFx.ramp(t, FREEZE, FREEZE + 0.3) * (1.0 - RBMHeroFx.ramp(t, 2.1, 2.4))
	if snow > 0.0:
		for i in range(30):
			var q := fmod(t * 0.5 + RBMHeroFx.r(i, 701), 1.0)
			var p := boss_chest + Vector2((RBMHeroFx.r(i, 702) - 0.5) * 260.0 + sin(t * 1.6 + i) * 10.0, -130.0 + q * 170.0)
			b_glow.dot_px(p, 1.0 + float(i % 2), Color(c7, 0.8 * snow * sin(q * PI)))
	for b in [b_back, b_under_ice, b_ice, b_glow, b_front]:
		(b as RBMHeroFxBatch).commit()

## 凍結〜砕ける（a = 凍結からの秒）。第3版: ギザギザの氷・音に合わせる（0.72 ice_burst で凍る・1.5 ice_impact_light でひび・1.78 ice_end＋ice_impact_heavy で砕ける）
func _prison(t: float, a: float, foot: Vector2) -> void:
	var c6 := col(6)
	var c7 := col(7)
	var c5 := col(5)
	cue_at(t, CRACK, "ice_impact_light", -4.0)
	cue_at(t, SHATTER, "ice_end", 0.0)
	cue_at(t, SHATTER, "ice_impact_heavy", -5.0)
	var cracked := RBMHeroFx.ramp(t, CRACK, SHATTER)
	var sa := t - SHATTER
	var floor_a := RBMHeroFx.ramp(a, 0.0, 0.04) * (1.0 - RBMHeroFx.ramp(sa, 0.0, 0.4))
	ice_floor(b_under_ice, b_back, foot + Vector2(0, 2), 130.0 * RBMHeroFx.burst(a, 14.0), 0.26, floor_a, 77)
	# 周りの氷の破片（後ろ → 手前）
	for k in range(SPIRES.size()):
		var c: Array = SPIRES[k]
		var behind := int(c[3]) == 1
		var fill: RBMHeroFxBatch = b_under_ice if behind else b_ice
		var glow: RBMHeroFxBatch = b_back if behind else b_glow
		var ang := float(c[0])
		var base := foot + Vector2(ang * 0.45, -4.0 if behind else 8.0)
		var d := Vector2.from_angle(deg_to_rad(ang - 90.0))
		var delay := 0.02 + absf(ang) / 90.0 * 0.05
		var g := RBMHeroFx.burst(a - delay, 20.0)
		var over := 1.0 + 0.1 * sin(clampf((a - delay) / 0.12, 0.0, 1.0) * PI)
		var w := float(c[2]) * (0.6 + 0.4 * g)
		if sa < 0.0:
			if g > 0.0:
				var tremble := Vector2(sin(t * 90.0 + k), 0) * 1.2 * cracked
				ice_shard(fill, glow, base + tremble, d, float(c[1]) * g * over, w, {"seed": 300 + k * 11, "glow": 1.5 if behind else 1.0})
			continue
		var fade := 1.0 - RBMHeroFx.ramp(sa, 0.1, 0.45)
		ice_shard(fill, glow, base, d, float(c[1]) * 0.4 * (1.0 - 0.7 * RBMHeroFx.ramp(sa, 0.0, 0.35)), w, {"seed": 300 + k * 11, "broken": true, "alpha": fade, "glow": 0.0})
		var side := signf(ang) if absf(ang) > 1.0 else 1.0
		var vel := (d + Vector2(side * 0.9, -0.4)).normalized() * (190.0 + 90.0 * RBMHeroFx.r(k, 71))
		var pb := base + d * float(c[1]) * 0.55 + vel * sa + Vector2(0, 460.0 * sa * sa)
		ice_shard(b_ice, b_glow, pb, d.rotated(side * (3.0 + 2.0 * RBMHeroFx.r(k, 72)) * sa), float(c[1]) * 0.42, w * 0.85, {"seed": 340 + k * 11, "alpha": fade, "glow": 0.6})
		var vel2 := vel.rotated(-side * 0.7) * 0.75
		var pb2 := base + d * float(c[1]) * 0.3 + vel2 * sa + Vector2(0, 480.0 * sa * sa)
		ice_shard(b_ice, b_glow, pb2, d.rotated(-side * (4.0 + 2.0 * RBMHeroFx.r(k, 73)) * sa), float(c[1]) * 0.22, w * 0.7, {"seed": 360 + k * 11, "broken": true, "alpha": fade, "glow": 0.0})
		shards(b_ice, base + d * float(c[1]) * 0.4, sa, 0.6, 6, 400 + k * 13, 200.0, 3.5, Color("#f2fbff"), Color("#1d4590"), 360.0, -PI * 0.5, TAU)
	# 閉じ込める巨大な氷の柱（半透明・ボスが中に見える）
	var gc := RBMHeroFx.burst(a, 22.0)
	if sa < 0.0:
		var core_tremble := Vector2(sin(t * 110.0), 0) * 1.5 * cracked
		ice_shard(b_ice, b_glow, foot + Vector2(0, 6) + core_tremble, Vector2.UP, CORE_L * gc, CORE_W * (0.6 + 0.4 * gc), {"seed": 777, "alpha": 0.55, "glow": 2.0})
		# 表面をなでる光（斜めの白い帯）
		var gl := fmod((t - FREEZE - 0.15) * 0.9, 1.4)
		if gl <= 1.0:
			var gy := foot.y + 6.0 - CORE_L * gc * gl
			b_glow.line(Vector2(foot.x - CORE_W, gy + 10.0), Vector2(foot.x + CORE_W, gy - 10.0), 3.0, Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.7))
		# ひび（白い折れ線が柱を走る）
		if cracked > 0.0:
			var prev := foot + Vector2(-4, -10)
			for j in range(9):
				if float(j) / 9.0 > cracked:
					break
				var nxt := prev + Vector2((RBMHeroFx.r(j, 801) - 0.5) * CORE_W * 1.1, -CORE_L * 0.1)
				b_glow.line(prev, nxt, 1.6, Color(1, 1, 1, 0.95), Color(0.85, 0.95, 1.0, 0.9))
				if j % 2 == 1:
					b_glow.line(nxt, nxt + Vector2((RBMHeroFx.r(j, 802) - 0.5) * CORE_W * 1.6, -CORE_L * 0.05), 1.1, Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.0))
				prev = nxt
		# 中で光る冷気
		disc(b_glow, boss_chest, 30.0, 34.0, Color(0.55, 0.8, 1.0, 0.2 * gc * (0.7 + 0.3 * sin(t * 7.0))), Color(0.4, 0.7, 1.0, 0.0), 20)
		star(b_glow, boss_chest + Vector2(0, -20), RBMHeroFx.env(a, 0.0, 0.03, 0.08, 0.3), 14, 41, 120.0, 6.0, [c7, c6, c5])
		for i in range(10):
			var ph := fmod(t * 1.7 + RBMHeroFx.r(i, 45), 1.0)
			if ph < 0.25:
				var p := foot + Vector2((RBMHeroFx.r(i, 46) - 0.5) * 220.0, -20.0 - 170.0 * RBMHeroFx.r(i, 47))
				star(b_glow, p, sin(ph / 0.25 * PI) * 0.5, 4, 50 + i, 12.0, 1.3, [c7, c6])
		if t >= CRACK:
			view["shake"] = Vector2(view["shake"]) + Vector2(sin(t * 90.0), 0) * 2.5 * cracked
		ring.visible = false
		return
	# 砕ける: 巨大な柱は大きな欠片になって飛ぶ
	if sa < 0.12:
		set_post({"flash": 0.55 * (1.0 - sa / 0.12), "flash_col": Color(0.9, 0.97, 1.0)})
	view["shake"] = Vector2(view["shake"]) + hit_shake(sa, 16.0, 95.0, 0.32)
	var fade_c := 1.0 - RBMHeroFx.ramp(sa, 0.15, 0.55)
	ice_shard(b_ice, b_glow, foot + Vector2(0, 6), Vector2.UP, CORE_L * 0.28 * (1.0 - 0.6 * RBMHeroFx.ramp(sa, 0.0, 0.45)), CORE_W, {"seed": 781, "broken": true, "alpha": 0.6 * fade_c, "glow": 0.0})
	for j in range(5):
		var ang2 := -PI * 0.5 + (float(j) - 2.0) * 0.5
		var v := Vector2.from_angle(ang2) * (210.0 + 60.0 * RBMHeroFx.r(j, 81))
		var pb := foot + Vector2((float(j) - 2.0) * CORE_W * 0.4, -CORE_L * (0.35 + 0.12 * absf(float(j) - 2.0))) + v * sa + Vector2(0, 480.0 * sa * sa)
		var dir := Vector2.UP.rotated((float(j) - 2.0) * 0.5 + (float(j) - 2.0 + 0.5) * 2.5 * sa)
		ice_shard(b_ice, b_glow, pb, dir, CORE_L * (0.3 if j != 2 else 0.4), CORE_W * (0.45 if j != 2 else 0.6), {"seed": 790 + j * 9, "alpha": 0.8 * fade_c, "broken": j != 2, "glow": 1.0})
	shards(b_ice, boss_chest, sa, 0.7, 26, 501, 290.0, 4.5, Color("#f2fbff"), Color("#1d4590"), 380.0, -PI * 0.5, TAU)
	sparks(b_glow, boss_chest, sa, 0.55, 46, 511, 300.0, c7, c5, -PI * 0.5, TAU, 200.0, 1.8)
	star(b_glow, boss_chest, RBMHeroFx.env(sa, 0.0, 0.02, 0.05, 0.25), 16, 521, 160.0, 7.0, [c7, c6, c5])
	if sa < 0.62:
		show_ring(ring, foot, sa, 0.62, 230.0, 7.0, 7.0, 0.015)
	else:
		ring.visible = false
