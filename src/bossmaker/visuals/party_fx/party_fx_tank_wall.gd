extends RBMPartyFxBase
## ハンマー使い・全体防御「鉄壁」（2026-12-02 採用。試作 2026-11-30）: 体の動き（構え→ハンマーを地面に立てる）と効果の確定・音は今の技のまま。
## 構える間に鋼色の光の粒がハンマー使いへ集まる → ハンマーを立てた瞬間、足元から地面を走る光の輪がパーティー全員の下を通る
## → 地面から六角形の板が下から順に組み上がり、パーティー全体を包む半球の盾になる
## → 完成の瞬間（命中）に金色の光が盾の面を走り、一人ずつ胸に小さな盾の印が光る → 盾は光りながら六角形のかけらになって昇り、消える。
## 時刻は rbm_tank_wall.gd（解放 0.48・命中 0.68・長さ 1.38）。

const REL := 0.48
const HIT := 0.68
const CELL := 9.0

var b_back: RBMHeroFxBatch
var b_fill: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var ring: ColorRect
var _cells: Array = []
var _c := Vector2.ZERO
var _rx := 100.0
var _h := 120.0

func duration() -> float:
	return 1.38

func impact() -> float:
	return HIT

func _build() -> void:
	b_back = batch(back)
	ring = ring_quad(back, ["#2f5a8c", "#7fb4e6", "#d8ecff", "#ffffff"], {"glow_col": Color("#9fd4ff"), "glow": 0.7})
	b_fill = batch(mid)
	b_front = batch(front)
	# 盾の大きさ: パーティーの足元を囲む
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in ally_feet:
		lo = lo.min(Vector2(p))
		hi = hi.max(Vector2(p))
	if ally_feet.is_empty():
		lo = actor_home
		hi = actor_home
	_c = Vector2((lo.x + hi.x) * 0.5, hi.y + 6.0)
	_rx = (hi.x - lo.x) * 0.5 + 46.0
	_h = (hi.y - lo.y) + 78.0
	# 六角形の並び（盾の輪郭の内側だけ）。nx: 横の位置、ny: 地面からの高さ（0..1）
	var dx := CELL * 1.732
	var dy := CELL * 1.5
	var row := 0
	var y := _c.y + CELL
	while y > _c.y - _h - CELL:
		var off := 0.0 if row % 2 == 0 else dx * 0.5
		var x := _c.x - _rx - dx + off
		while x < _c.x + _rx + dx:
			var nx := (x - _c.x) / _rx
			var ny := (_c.y - y) / _h
			var base := -0.14 * sqrt(maxf(0.0, 1.0 - nx * nx))
			if nx * nx + maxf(ny, 0.0) * maxf(ny, 0.0) < 1.0 and ny > base:
				_cells.append(Vector4(x, y, nx, ny))
			x += dx
		y -= dy
		row += 1

func _hex(b: RBMHeroFxBatch, p: Vector2, r: float, wd: float, c: Color) -> void:
	var prev := p + Vector2(0, -r)
	for k in range(1, 7):
		var th := -PI * 0.5 + float(k) * TAU / 6.0
		var q := p + Vector2(cos(th), sin(th)) * r
		b.line(prev, q, wd, c, c)
		prev = q

func _hex_fill(b: RBMHeroFxBatch, p: Vector2, r: float, c_mid: Color, c_edge: Color) -> void:
	for k in range(6):
		var t0 := -PI * 0.5 + float(k) * TAU / 6.0
		var t1 := t0 + TAU / 6.0
		b.tri(p, p + Vector2(cos(t0), sin(t0)) * r, p + Vector2(cos(t1), sin(t1)) * r, c_mid, c_edge, c_edge)

func _step(t: float) -> void:
	for b in [b_back, b_fill, b_front]:
		(b as RBMHeroFxBatch).reset()
	var steel := Color("#6aa8e8")
	var pale := Color("#bfe0ff")
	var deep := Color("#2f5a8c")
	var gold := Color("#ffd27a")
	var white := Color("#ffffff")
	var me := actor_index()
	var me_c := actor_home + Vector2(0, -24)
	# 構え: 光の粒が集まる
	var gather := RBMHeroFx.env(t, 0.06, 0.2, REL - 0.04, REL + 0.02)
	if gather > 0.0:
		inward(b_front, me_c, t, 18, 11, 6.0, 56.0, 1.3, Color(pale, 0.85), gather, 2.0)
		circle_line(b_back, actor_home + Vector2(0, 2), 22.0 + 4.0 * sin(t * 10.0), 1.4, Color(steel, 0.8 * gather), 6, 0.35)
		ally_glow(me, 0.45 * gather, steel)
	# ハンマーを立てる: 地面を走る輪
	var e := t - REL
	if e >= 0.0 and e < 0.6:
		show_ring(ring, actor_home + Vector2(0, 2), e, 0.55, 2.2 * _rx, 4.0, 6.0, 0.01)
		if e < 0.08:
			set_post({"flash": 0.12 * (1.0 - e / 0.08), "flash_col": pale})
			view["shake"] = hit_shake(e, 6.0, 100.0, 0.12)
	else:
		ring.visible = false
	# 盾: 下から組み上がる → 完成で金の光が走る → かけらになって昇る
	var build := RBMHeroFx.ramp(t, REL, HIT)
	var done := t - HIT
	var vanish := RBMHeroFx.ramp(t, 1.0, 1.36)
	if build > 0.0 and vanish < 1.0:
		# 半球の面の薄い光（縁ほど明るい）
		var fill_a := build * (1.0 - vanish)
		var n := 28
		for k in range(n):
			var th0 := PI + PI * float(k) / float(n)
			var th1 := PI + PI * float(k + 1) / float(n)
			var p0 := _c + Vector2(cos(th0) * _rx, sin(th0) * _h)
			var p1 := _c + Vector2(cos(th1) * _rx, sin(th1) * _h)
			var mid_ := _c + Vector2(0, -_h * 0.4)
			b_fill.tri(mid_, p0, p1, Color(steel, 0.02 * fill_a), Color(steel, 0.16 * fill_a), Color(steel, 0.16 * fill_a))
		# 金の光の帯の位置（完成の瞬間に左下から右上へ走る）
		var sweep := RBMHeroFx.ramp(done, 0.0, 0.3)
		for i in range(_cells.size()):
			var cell: Vector4 = _cells[i]
			var p := Vector2(cell.x, cell.y)
			var ny := maxf(cell.w, 0.0)
			var rim := clampf(sqrt(cell.z * cell.z + ny * ny), 0.0, 1.0)
			var rnd := RBMHeroFx.r(i, 21)
			# 組み上がる時刻（下から上へ、少しばらつく）
			var at := ny * 0.72 + rnd * 0.22
			var g := RBMHeroFx.ramp(build, at, at + 0.12)
			if g <= 0.0:
				continue
			# 消える時: 上の方から順にかけらになって昇る
			var vt := (1.0 - ny) * 0.4 + rnd * 0.3
			var v := RBMHeroFx.ramp(vanish, vt, vt + 0.3)
			if v >= 1.0:
				continue
			var lift := Vector2(0, -24.0 * v * v)
			var r := CELL * 0.92 * g * (1.0 - 0.5 * v)
			var edge_a := (0.08 + 0.75 * pow(rim, 3.0)) * (1.0 - v)
			var pop := 1.0 - RBMHeroFx.ramp(build, at + 0.04, at + 0.2)
			var band := 0.0
			if done >= 0.0:
				var s := (cell.z * 0.5 + 0.5) * 0.6 + ny * 0.4
				band = maxf(0.0, 1.0 - absf(s - sweep * 1.3 + 0.15) / 0.12) * (1.0 - RBMHeroFx.ramp(done, 0.25, 0.4))
			var line_col := steel.lerp(pale, pop).lerp(gold, band)
			_hex(b_front, p + lift, r, 1.0, Color(line_col, minf(1.0, edge_a + pop * 0.45 + band * 0.8)))
			if pop > 0.0 or band > 0.0:
				_hex_fill(b_fill, p + lift, r, Color(white if band <= 0.0 else gold, 0.35 * pop + 0.45 * band), Color(steel, 0.0))
		# 盾の縁と、地面の輪
		var rim_a := fill_a * (1.0 - 0.6 * vanish)
		var prev := _c + Vector2(-_rx, 0)
		var top := RBMHeroFx.ramp(build, 0.0, 1.0)
		for k in range(1, 33):
			var th := PI + PI * float(k) / 32.0
			var q := _c + Vector2(cos(th) * _rx, sin(th) * _h)
			if absf(cos(th)) >= 1.0 - top * 2.0 or top >= 1.0:
				b_front.line(prev, q, 1.4, Color(pale, 0.7 * rim_a), Color(pale, 0.7 * rim_a))
			prev = q
		circle_line(b_back, _c, _rx, 1.6, Color(steel, 0.8 * rim_a), 40, 0.22)
		circle_line(b_back, _c, _rx * 0.92, 1.0, Color(pale, 0.5 * rim_a), 36, 0.22)
	# 完成の瞬間: 閃光、一人ずつ胸に盾の印
	if done >= 0.0:
		set_post({"flash": 0.22 * (1.0 - RBMHeroFx.ramp(done, 0.0, 0.12)), "flash_col": Color(1.0, 0.95, 0.85)})
		star(b_front, _c + Vector2(0, -_h * 0.62), RBMHeroFx.env(done, 0.0, 0.03, 0.06, 0.25), 8, 31, 40.0, 3.0, [white, gold, pale])
		for i in range(ally_feet.size()):
			var ha := done - 0.05 - float(i) * 0.04
			if ha < 0.0 or ha > 0.6:
				continue
			var k := 1.0 - RBMHeroFx.ramp(ha, 0.2, 0.6)
			var cpos := ally_chest(i) + Vector2(0, -2)
			var s := 5.0 + 3.0 * RBMHeroFx.burst(ha, 12.0)
			# 小さな盾の印（上が平らで下がとがった形）
			var pts := [cpos + Vector2(-s, -s * 0.9), cpos + Vector2(s, -s * 0.9), cpos + Vector2(s, s * 0.1), cpos + Vector2(0, s * 1.1), cpos + Vector2(-s, s * 0.1)]
			for j in range(5):
				b_front.line(pts[j], pts[(j + 1) % 5], 1.4, Color(gold, 0.95 * k), Color(gold, 0.95 * k))
			b_front.tri(pts[0], pts[1], pts[3], Color(gold, 0.25 * k), Color(gold, 0.25 * k), Color(gold, 0.1 * k))
			star(b_front, cpos, RBMHeroFx.env(ha, 0.0, 0.02, 0.05, 0.2), 4, 41 + i, 16.0, 2.0, [white, gold])
			ally_glow(i, 0.7 * k, Color("#ffe6a8"), 1.0 if ha < 0.04 else 0.0)
	for b in [b_back, b_fill, b_front]:
		(b as RBMHeroFxBatch).commit()
