extends RBMPartyFxBase
## 少女・全体HP回復「聖女の祈り」（2026-12-02 採用。試作 2026-11-30）: 少女の構え（姿勢4→5）と回復の確定・音は今の技のまま。長さを 6.1 → 3.8 秒に詰めた。
## 金色の光の粒が集まり、パーティーの足元に聖なる魔法陣が開く → 祈る聖女（今の絵 saint.png）が、背中に光の筋と輪を背負って現れる
## → 祈りの手に光が集まり、全員へ光の柱が降り注ぐ（羽根が舞う）→ 回復の瞬間に一人ずつ光って癒える（輪・十字の光）
## → 聖女は光の粒になって昇って消え、魔法陣も薄れる。

const IMPACT := 2.4
const END := 3.8
const SAINT := preload("res://assets_bossmaker/battle/vfx/healer_saint/saint.png")

var b_back: RBMHeroFxBatch
var b_glow: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var b_aura: RBMHeroFxBatch
var b_halo: RBMHeroFxBatch

## 聖女の絵: 下へ向かって光に溶ける・色を少し光に寄せる（幻のように見せる）
## 聖女の絵の色と、加算で重ねる光（事前読み込みで読んで GPU の準備まで済ませるためファイルにした。中身は試作の文字列と同じ）
const SAINT_SHADER := preload("res://src/bossmaker/visuals/party_fx/party_fx_saint.gdshader")
const SAINT_GLOW_SHADER := preload("res://src/bossmaker/visuals/party_fx/party_fx_saint_glow.gdshader")
var saint: Sprite2D
var saint_glow: Sprite2D

func duration() -> float:
	return END

func impact() -> float:
	return IMPACT

func _center() -> Vector2:
	var c := Vector2.ZERO
	for p in ally_feet:
		c += Vector2(p)
	return c / maxf(1.0, float(ally_feet.size()))

func _saint_pos() -> Vector2:
	return _center() + Vector2(-2, -104)

func _build() -> void:
	b_back = batch(back)
	b_aura = batch(back)
	saint_glow = Sprite2D.new()
	saint_glow.texture = SAINT
	saint_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var gm := ShaderMaterial.new()
	gm.shader = SAINT_GLOW_SHADER
	saint_glow.material = gm
	saint_glow.visible = false
	back.add_child(saint_glow)
	saint = Sprite2D.new()
	saint.texture = SAINT
	saint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sm := ShaderMaterial.new()
	sm.shader = SAINT_SHADER
	saint.material = sm
	saint.visible = false
	back.add_child(saint)
	b_halo = batch(back)
	b_glow = batch(mid)
	b_front = batch(front)

func _step(t: float) -> void:
	for b in [b_back, b_aura, b_halo, b_glow, b_front]:
		(b as RBMHeroFxBatch).reset()
	var gold := Color("#ffd27a")
	var gold_hi := Color("#fff1c8")
	var gold_lo := Color("#e8a83a")
	var white := Color("#ffffff")
	var center := _center()
	var sp_ := _saint_pos()
	# 空気が柔らかく明るくなる（暗くしない。周辺だけ金色に）
	var holy := RBMHeroFx.ramp(t, 0.3, 1.2) * (1.0 - RBMHeroFx.ramp(t, 3.0, END))
	set_post({"vig": 0.25 * holy, "vig_col": Vector3(0.35, 0.25, 0.08)})
	# 集まる光の粒
	var gather := RBMHeroFx.env(t, 0.0, 0.2, 0.9, 1.3)
	if gather > 0.0:
		inward(b_glow, sp_ + Vector2(0, 30), t, 30, 11, 10.0, 110.0, 1.3, Color(gold_hi, 0.85), gather, 1.4)
	# 聖なる魔法陣（足元）
	var open := RBMHeroFx.ramp(t, 0.35, 1.2)
	var close := RBMHeroFx.ramp(t, 3.0, END)
	if open > 0.0 and close < 1.0:
		var a := (1.0 - close)
		var rr := 120.0 * open
		circle_line(b_back, center + Vector2(0, 4), rr, 2.0, Color(gold, 0.85 * a), 48, 0.3)
		circle_line(b_back, center + Vector2(0, 4), rr * 0.86, 1.2, Color(gold_hi, 0.7 * a), 44, 0.3)
		circle_line(b_back, center + Vector2(0, 4), rr * 0.55, 1.0, Color(gold, 0.6 * a), 36, 0.3)
		for k in range(12):
			var th := t * 0.6 + float(k) * TAU / 12.0
			var p := center + Vector2(4, 4) * 0.0 + Vector2(cos(th) * rr * 0.93, sin(th) * rr * 0.93 * 0.3) + Vector2(0, 4)
			b_back.dot_px(p, 2.0, Color(white, 0.85 * a))
		for k in range(6):
			var th := -t * 0.4 + float(k) * TAU / 6.0
			var p0 := center + Vector2(cos(th) * rr * 0.55, sin(th) * rr * 0.55 * 0.3) + Vector2(0, 4)
			var p1 := center + Vector2(cos(th + PI * 2.0 / 3.0) * rr * 0.55, sin(th + PI * 2.0 / 3.0) * rr * 0.55 * 0.3) + Vector2(0, 4)
			b_back.line(p0, p1, 1.0, Color(gold, 0.6 * a), Color(gold, 0.6 * a))
		# 魔法陣から立ち上る光
		for i in range(14):
			var q := fmod(t * 0.7 + RBMHeroFx.r(i, 21), 1.0)
			var p := center + Vector2((RBMHeroFx.r(i, 22) - 0.5) * rr * 1.6, 4.0 - q * 70.0)
			b_glow.streak(p + Vector2(0, 10), p, 1.4, Color(gold_hi, 0.6 * a * sin(q * PI)), Color(gold, 0.0))
	# 聖女が現れる: 背中の光（柔らかい円・回る光の筋・輪）と、光をまとった姿
	var appear := RBMHeroFx.ramp(t, 0.9, 1.6)
	var vanish := RBMHeroFx.ramp(t, 2.75, 3.5)
	var on := appear > 0.0 and vanish < 1.0
	saint.visible = on
	saint_glow.visible = on
	if on:
		var a := appear * (1.0 - vanish)
		var sc := 128.0 / float(SAINT.get_height())
		var rise := -10.0 * (1.0 - appear) - 26.0 * vanish
		saint.position = sp_ + Vector2(0, rise)
		saint.scale = Vector2(sc, sc)
		(saint.material as ShaderMaterial).set_shader_parameter("alpha", 0.82 * a)
		(saint.material as ShaderMaterial).set_shader_parameter("lift", 0.22 + 0.15 * RBMHeroFx.env(t, 2.1, 2.35, 2.45, 2.8))
		saint_glow.position = saint.position
		saint_glow.scale = saint.scale * 1.04
		(saint_glow.material as ShaderMaterial).set_shader_parameter("alpha", 0.3 * a * (0.8 + 0.2 * sin(t * 6.0)))
		(saint_glow.material as ShaderMaterial).set_shader_parameter("glow", 0.7)
		var halo := sp_ + Vector2(5, -40 + rise)
		for k in range(5):
			var r := 30.0 + k * 16.0
			disc(b_aura, sp_ + Vector2(0, -16 + rise), r * 1.1, r, Color(gold, 0.09 * a), Color(gold_lo, 0.0), 28)
		for k in range(14):
			var th := float(k) / 14.0 * TAU + t * 0.25
			var len_ := 90.0 + 30.0 * sin(t * 2.0 + k)
			var dir := Vector2.from_angle(th)
			var p0 := sp_ + Vector2(0, -20 + rise)
			b_aura.tri(p0 + dir.orthogonal() * 3.0, p0 - dir.orthogonal() * 3.0, p0 + dir * len_, Color(gold_hi, 0.35 * a), Color(gold_hi, 0.35 * a), Color(gold, 0.0))
		circle_line(b_halo, halo, 13.0, 1.6, Color(gold_hi, 0.9 * a), 28, 0.35)
		# 消える時: 光の粒になって昇る
		if vanish > 0.0:
			for i in range(30):
				var q := fmod(vanish * 1.2 + RBMHeroFx.r(i, 31) * 0.4, 1.0)
				var p := sp_ + Vector2((RBMHeroFx.r(i, 32) - 0.5) * 60.0, 30.0 - RBMHeroFx.r(i, 33) * 110.0 - q * 60.0)
				b_glow.dot_px(p, 1.0 + float(i % 2), Color(gold_hi, 0.9 * sin(q * PI)))
	# 祈りの手に光が集まり、全員へ光の柱が降り注ぐ
	var hands := sp_ + Vector2(15, 2)
	var charge := RBMHeroFx.env(t, 1.6, 1.85, 2.3, 2.45)
	if charge > 0.0:
		star(b_glow, hands, 0.5 * charge, 8, 41, 22.0, 2.4, [white, gold_hi])
		inward(b_glow, hands, t, 14, 43, 3.0, 36.0, 1.1, Color(gold_hi, 0.9), charge, 2.2)
	for i in range(ally_feet.size()):
		var foot: Vector2 = ally_feet[i]
		var la := t - (IMPACT - 0.32 + float(i) * 0.05)
		if la >= 0.0 and la < 1.0:
			var k := RBMHeroFx.env(la, 0.0, 0.1, 0.55, 1.0)
			var top := Vector2(foot.x, foot.y - 150.0)
			b_glow.quad(top + Vector2(-10, 0), top + Vector2(10, 0), foot + Vector2(16, 2), foot + Vector2(-16, 2), Color(gold_hi, 0.0), Color(gold_hi, 0.0), Color(gold_hi, 0.45 * k), Color(gold_hi, 0.45 * k))
			b_glow.quad(top + Vector2(-3, 0), top + Vector2(3, 0), foot + Vector2(5, 2), foot + Vector2(-5, 2), Color(white, 0.0), Color(white, 0.0), Color(white, 0.7 * k), Color(white, 0.7 * k))
			ally_glow(i, 0.8 * k, gold)
		# 回復の瞬間: 輪・十字の光・上へ昇る光の粒
		var ha := t - (IMPACT + float(i) * 0.05)
		if ha >= 0.0 and ha < 0.9:
			var k2 := 1.0 - ha / 0.9
			circle_line(b_front, foot + Vector2(0, 2), 6.0 + 30.0 * RBMHeroFx.burst(ha, 7.0), 1.6, Color(gold_hi, 0.9 * k2), 28, 0.35)
			star(b_front, foot + Vector2(0, -24), RBMHeroFx.env(ha, 0.0, 0.03, 0.08, 0.3), 4, 50 + i, 26.0, 3.0, [white, gold_hi])
			for j in range(8):
				var q := fmod(ha * 0.9 + RBMHeroFx.r(j + i * 8, 51), 1.0)
				var p := foot + Vector2((RBMHeroFx.r(j + i * 8, 52) - 0.5) * 30.0, -q * 60.0)
				b_front.dot_px(p, 1.0 + float(j % 2), Color(gold_hi, 0.9 * k2 * sin(q * PI)))
			ally_glow(i, 0.9 * k2, gold, 1.0 if ha < 0.05 else 0.0)
	# 羽根が舞い落ちる
	var feathers := RBMHeroFx.ramp(t, 1.4, 1.9) * (1.0 - RBMHeroFx.ramp(t, 3.3, END))
	if feathers > 0.0:
		for i in range(12):
			var q := fmod(t * 0.28 + RBMHeroFx.r(i, 61), 1.0)
			var p := center + Vector2((RBMHeroFx.r(i, 62) - 0.5) * 220.0 + sin(t * 2.2 + i * 1.7) * 14.0, -150.0 + q * 170.0)
			var ang := sin(t * 2.2 + i * 1.7) * 0.6
			var d := Vector2.from_angle(ang)
			var n := d.orthogonal()
			var fa := feathers * sin(q * PI)
			b_front.tri(p - d * 5.0, p + d * 5.0, p + n * 2.0, Color(white, 0.85 * fa), Color(gold_hi, 0.6 * fa), Color(white, 0.85 * fa))
	for b in [b_back, b_aura, b_halo, b_glow, b_front]:
		(b as RBMHeroFxBatch).commit()
