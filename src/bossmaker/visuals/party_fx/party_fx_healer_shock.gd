extends RBMPartyFxBase
## 少女・雷属性の決め技「天雷」（2026-12-02 採用。試作 2026-11-30）: 杖を向ける動き・命中・音（0.25 の雷の音）・揺れは今のまま。最後の決め技（0.85秒）だけ。
## ボスの頭上に雷雲が渦を巻いて集まり、中で稲妻がちらつく・足元に雷の陣 → 0.25 に太い落雷が天から突き刺さる
## （白い閃光・光の柱・枝分かれする稲妻・地面の衝撃の輪・火花）→ 地面を細い稲妻が這い回り、雲がほどけて消える。
## 時刻はステージの決め技（rbm_battle_stage.gd の _healer_finish_progress: 長さ 0.85・音 0.25・揺れ 0.25〜0.40）。

const STRIKE := 0.25
const END := 0.85

var b_back: RBMHeroFxBatch
var b_cloud: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var pillar: ColorRect
var ring: ColorRect

func duration() -> float:
	return END

func impact() -> float:
	return STRIKE

func _sky() -> Vector2:
	return Vector2(boss_chest.x, boss_chest.y - 120.0)

func _build() -> void:
	b_back = batch(back)
	ring = ring_quad(back, [str(ramp8()[3]), str(ramp8()[5]), str(ramp8()[6]), "#ffffff"], {"glow_col": col(5), "glow": 0.9})
	b_cloud = batch(mid, false)
	pillar = breath_strip(mid, ramp8(), {"seed": 3.1, "w0": 0.7, "w1": 0.7, "rough": 0.3, "core": 1.0, "cool": 0.15, "glow": 1.0, "glow_col": RBMHeroFx.v3(col(5)), "speed": 9.0})
	b_front = batch(front)

func _step(t: float) -> void:
	for b in [b_back, b_cloud, b_front]:
		(b as RBMHeroFxBatch).reset()
	var c4 := col(4)
	var c5 := col(5)
	var c6 := col(6)
	var c7 := col(7)
	var white := Color("#ffffff")
	var sky := _sky()
	var hit := boss_chest + Vector2(0, -6)
	# 雷雲: 渦を巻いて集まり、落雷の後にほどける
	var cloud := RBMHeroFx.ramp(t, 0.0, 0.18) * (1.0 - RBMHeroFx.ramp(t, 0.5, END))
	if cloud > 0.0:
		view["dim"] = 0.3 * cloud
		view["dim_col"] = Color(0.03, 0.03, 0.08)
		for i in range(16):
			var th := RBMHeroFx.r(i, 11) * TAU + t * (2.5 + RBMHeroFx.r(i, 12))
			var rr := (26.0 + 52.0 * RBMHeroFx.r(i, 13)) * (1.3 - 0.3 * RBMHeroFx.ramp(t, 0.0, STRIKE)) * (1.0 + 0.4 * RBMHeroFx.ramp(t, 0.45, END))
			var p := sky + Vector2(cos(th) * rr, sin(th) * rr * 0.28)
			var rad := 16.0 + 14.0 * RBMHeroFx.r(i, 14)
			var shade := 0.12 + 0.12 * RBMHeroFx.r(i, 15)
			disc(b_cloud, p, rad, rad * 0.6, Color(shade, shade, shade + 0.06, 0.55 * cloud), Color(shade, shade, shade + 0.06, 0.0), 14)
		# 雲の中で光る稲妻
		if t < STRIKE:
			var flick := int(t * 30.0)
			if flick % 2 == 0:
				var a0 := sky + Vector2((RBMHeroFx.r(flick, 21) - 0.5) * 100.0, (RBMHeroFx.r(flick, 22) - 0.5) * 16.0)
				var a1 := a0 + Vector2((RBMHeroFx.r(flick, 23) - 0.5) * 70.0, 10.0)
				arc(b_front, a0, a1, 31 + flick, 1.2, Color(c5, 0.5 * cloud), Color(c7, 0.9 * cloud), 5, 0.3, false)
				disc(b_front, a0.lerp(a1, 0.5), 30.0, 12.0, Color(c6, 0.2 * cloud), Color(c6, 0.0), 14)
	# 足元の雷の陣
	var glyph := RBMHeroFx.ramp(t, 0.02, 0.2) * (1.0 - RBMHeroFx.ramp(t, 0.45, 0.8))
	if glyph > 0.0:
		circle_line(b_back, boss_foot + Vector2(0, 2), 46.0, 1.6, Color(c5, 0.8 * glyph), 36, 0.3)
		circle_line(b_back, boss_foot + Vector2(0, 2), 38.0, 1.0, Color(c6, 0.6 * glyph), 32, 0.3)
		for k in range(8):
			var th := float(k) * TAU / 8.0 + t * 1.5
			var p0 := boss_foot + Vector2(cos(th) * 38.0, sin(th) * 38.0 * 0.3 + 2.0)
			var p1 := boss_foot + Vector2(cos(th + 0.4) * 46.0, sin(th + 0.4) * 46.0 * 0.3 + 2.0)
			b_back.line(p0, p1, 1.2, Color(c6, 0.8 * glyph), Color(c6, 0.8 * glyph))
		inward(b_front, hit, t, 14, 41, 6.0, 60.0, 1.1, Color(c7, 0.85), RBMHeroFx.env(t, 0.05, 0.12, STRIKE - 0.03, STRIKE), 2.6)
	# 落雷
	var a := t - STRIKE
	if a >= 0.0:
		set_post({"flash": 0.55 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.1)), "flash_col": Color(1.0, 0.98, 0.85)})
		view["shake"] = hit_shake(a, 10.0, 110.0, 0.2)
		# 光の柱（雷の通り道の光）
		var pon := a < 0.3
		pillar.visible = pon
		if pon:
			var top := Vector2(hit.x, sky.y - 60.0)
			place_strip(pillar, boss_foot + Vector2(0, 4), Vector2(0, -1), boss_foot.y + 4.0 - top.y, 34.0 * (1.0 - 0.6 * RBMHeroFx.ramp(a, 0.0, 0.3)))
			sp(pillar, {"head": 1.0, "tail": 0.0, "flow": t * 2.0, "fade": 1.0 - RBMHeroFx.ramp(a, 0.08, 0.3)})
		# 太い稲妻（数コマごとに形が変わる）と枝
		if a < 0.22:
			var shape := int(a * 40.0)
			var k := 1.0 - RBMHeroFx.ramp(a, 0.12, 0.22)
			var top2 := Vector2(hit.x + (RBMHeroFx.r(shape, 51) - 0.5) * 20.0, sky.y - 70.0)
			arc(b_front, top2, boss_foot + Vector2(0, -2), 61 + shape, 4.5 * k + 1.0, Color(c5, 0.7 * k), Color(white, k), 12, 0.14, true)
			for j in range(2):
				var side := -1.0 if j == 0 else 1.0
				var s0 := sky + Vector2(side * (30.0 + 20.0 * RBMHeroFx.r(shape + j, 52)), 0)
				arc(b_front, s0, hit + Vector2(side * 30.0, 20.0), 71 + shape * 3 + j, 1.8 * k, Color(c5, 0.5 * k), Color(c7, 0.9 * k), 8, 0.2, false)
		star(b_front, hit, RBMHeroFx.env(a, 0.0, 0.02, 0.05, 0.2), 12, 81, 64.0, 4.0, [white, c7, c6])
		disc(b_front, hit, 20.0 + 50.0 * RBMHeroFx.burst(a, 12.0), 16.0 + 40.0 * RBMHeroFx.burst(a, 12.0), Color(c7, 0.5 * (1.0 - RBMHeroFx.ramp(a, 0.0, 0.2))), Color(c5, 0.0), 24)
		sparks(b_front, boss_foot + Vector2(0, -4), a, 0.5, 30, 91, 230.0, white, c5, -PI * 0.5, PI * 1.2, 300.0, 1.5)
		if a < 0.6:
			show_ring(ring, boss_foot + Vector2(0, 2), a, 0.5, 150.0, 6.0, 8.0, 0.015)
		else:
			ring.visible = false
		refract_wave(hit, a, 0.3, 120.0, 9.0, 0.01)
		# 地面を這い回る細い稲妻
		var crawl := 1.0 - RBMHeroFx.ramp(a, 0.25, 0.58)
		if crawl > 0.0:
			var fr := int(a * 24.0)
			for j in range(4):
				var th := RBMHeroFx.r(fr * 4 + j, 101) * TAU
				var r0 := 8.0 + 20.0 * RBMHeroFx.r(fr * 4 + j, 102)
				var r1 := r0 + 26.0 + 40.0 * RBMHeroFx.r(fr * 4 + j, 103)
				var p0 := boss_foot + Vector2(cos(th) * r0, sin(th) * r0 * 0.3 + 2.0)
				var p1 := boss_foot + Vector2(cos(th) * r1, sin(th) * r1 * 0.3 + 2.0)
				arc(b_front, p0, p1, 111 + fr * 4 + j, 1.0, Color(c5, 0.6 * crawl), Color(c7, 0.95 * crawl), 5, 0.35, false)
		# 焦げ跡
		var burn := 1.0 - RBMHeroFx.ramp(a, 0.35, 0.6)
		disc(b_cloud, boss_foot + Vector2(0, 3), 40.0, 7.0, Color(0.05, 0.04, 0.02, 0.4 * burn), Color(0.05, 0.04, 0.02, 0.0), 16)
	else:
		pillar.visible = false
		ring.visible = false
	for b in [b_back, b_cloud, b_front]:
		(b as RBMHeroFxBatch).commit()
