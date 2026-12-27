extends "res://src/bossmaker/visuals/encounter/rbm_intro_stage_base.gd"
## 宇宙飛行士の登場（流れと時刻は案B・第2版のまま。2026-12-27 エフェクトを作り直し）。静かで不思議な訪問者。
## 覚醒の意匠（紫のバイザー・紫の渦）は使わない。
## 寄り: 夜空を、青白い火の玉が尾を引いて斜めに落ちてくる（燃えかすが後ろへ散り、まわりの星がまたたく）。
## 引き: 光の柱が月面に届いて月の砂が輪になって広がり、宇宙飛行士が足の噴射で砂を吹き分けながらゆっくり降り立つ
## → 手元の端末から光の幕が味方をなぞり、ひとりずつ枠で囲んで調べる → バイザーに光が走る → 題字。
const SOUNDS := ["enc:astro_radio", "enc:astro_fall", "enc:astro_arrive", "enc:astro_land", "enc:astro_beep", "enc:astro_visor"]
const CYAN := Color(0.55, 0.9, 1.0)
const CYANC := ["#0c2438", "#14506c", "#1f84a4", "#3fb8d4", "#7adcf0", "#b2f0fc", "#dcfaff", "#ffffff", "#ffffff"]
const COOLSMOKE := ["#141c30", "#1e2a44", "#2c3c5c", "#3f5276", "#586e92", "#7a90b0", "#a4b6ce"]
const JET := [Color(0.10, 0.42, 0.80, 0.55), Color(0.35, 0.80, 1.0, 0.70), Color(0.92, 1.0, 1.0, 0.85)]
const FALL := 0.45
const ARRIVE := 1.30
const LAND := 2.25
const SCAN := 2.70

func prepare() -> void:
	super.prepare()
	eye_color = CYAN

func duration() -> float:
	return 4.6

func visor_point() -> Vector2:
	return px(Vector2(41, 28), Vector2(bs.foot))

func eye_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if bs.is_empty() or int(bs.pose) != 0:
		return out
	out.append(visor_point())
	return out

func build(f: RBMHeroFxBase) -> void:
	f.parts["sky"] = f.live(f.pixel_batch(f.back))
	f.parts["comet"] = f.book_quad(f.back, "flame", CYANC, COOLSMOKE, {"halo": 0.6, "halo_col": Vector3(0.25, 0.65, 0.9), "seed": 4.0})
	f.parts["db"] = f.book_quad(f.back, "dust_back", CYANC, RBMFxBook.MOONDUST, {"halo": 0.0, "seed": 5.0})
	f.parts["dust"] = f.live(f.puff_layer(f.back, CYANC, RBMFxBook.MOONDUST))
	f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.MOONROCK, CYANC))
	f.parts["df"] = f.book_quad(f.front, "dust_front", CYANC, RBMFxBook.MOONDUST, {"halo": 0.0, "seed": 7.0})
	f.parts["dust_f"] = f.live(f.puff_layer(f.front, CYANC, RBMFxBook.MOONDUST))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	var home: Vector2 = p.boss_foot()
	open_from_list(t)
	fade_in(t, 0.36, 0.3)
	bars(t, 0.30)
	if t < ARRIVE:
		p.camera.cut(2, Vector2(820, 170))
		dark_bg = 0.45
		ally_tint(Color(0.4, 0.4, 0.5))
		bs = {}
		p.se(0.36, "enc:astro_radio", -3.0)
		p.se(0.45, "enc:astro_fall", -3.0)
		return
	p.at(ARRIVE, "cut2", func():
		p.camera.cut(1, Vector2(640, 360))
		p.sfx.play("enc:astro_arrive", -1.0))
	var lift := smoothstep(ARRIVE, 1.5, t)
	dark_bg = 0.45 * (1.0 - lift) + 0.20 * lift * (1.0 - smoothstep(3.5, 4.2, t))
	ally_tint(Color(0.4, 0.4, 0.5).lerp(Color.WHITE, lift))
	bs = {"pose": 0, "foot": home + Vector2(0, height(t))}
	p.at(LAND, "land", func(): p.sfx.play("enc:astro_land", -2.0))
	if t >= 2.55 and t < 3.55:
		bs.pose = 1
	p.se(2.60, "enc:astro_beep", -3.0)
	p.at(2.75, "brace", func(): allies_brace(true, 2.0))
	eye = 0.0
	if t >= 3.6:
		eye = 1.0 - smoothstep(3.6, 3.9, t)
	p.at(3.6, "visor", func(): p.sfx.play("enc:astro_visor", -5.0))
	p.at(3.7, "relax", func(): allies_brace(false))
	title_card(t, 2.85, CYAN)

## 低い重力: 上からゆっくり降り、着地の直前でさらに減速する（ステージの座標）
func height(t: float) -> float:
	return roundf(lerpf(-300.0, 0.0, ease_out(clampf((t - ARRIVE) / 0.95, 0.0, 1.0))) / 2.0) * 2.0

func _comet(t: float) -> Vector2:
	var k := clampf((t - FALL) / 0.8, 0.0, 1.0)
	return Vector2(500, 20) + Vector2(-0.55, 1.0).normalized() * 150.0 * k * k

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(p.boss_foot())
	var b: RBMHeroFxBatch = f.parts["add"]
	var sky: RBMHeroFxBatch = f.parts["sky"]
	var du: RBMFxSprites = f.parts["dust"]
	var out := tail(t)
	var blue := Color(0.42, 0.78, 1.0)
	# 夜空を落ちてくる火の玉
	var q: ColorRect = f.parts["comet"]
	if t < ARRIVE + 0.02:
		var on := smoothstep(FALL, FALL + 0.16, t)
		var head := _comet(t)
		var dir := Vector2(-0.55, 1.0).normalized()
		for i in range(26):
			var s := Vector2(330.0 + 170.0 * n1(i, 11), 8.0 + 120.0 * n1(i, 12))
			var near := exp(-pow(s.distance_to(head) / 46.0, 2.0)) * on
			var tw := 0.35 + 0.35 * sin(t * (4.0 + 3.0 * n1(i, 13)) + i * 2.1) + near
			f.twinkle(sky, s, (2.0 + 2.0 * n1(i, 14)) * tw + 4.0 * near, Color(0.78, 0.92, 1.0, clampf(tw, 0.0, 1.0)))
		if on > 0.0:
			f.show_flame(q, head + dir * 9.0, dir, 0.44 + 0.10 * on, t, {"rate": 1.35, "heat": 1.05, "erode": 1.0 - on})
			RBMHeroRooftop.glow(sky, head, 58.0, Color(blue, 0.42 * on))
			f.twinkle(b, head, 9.0 * on * (0.8 + 0.2 * sin(t * 50.0)), Color(0.92, 1.0, 1.0, on))
			for i in range(44):
				var s0 := FALL + 0.05 + 0.80 * float(i) / 44.0
				var u := (t - s0) / (0.28 + 0.34 * n1(i, 21))
				if u <= 0.0 or u >= 1.0:
					continue
				var o := _comet(s0) + Vector2((n1(i, 22) - 0.5) * 60.0 * u, (n1(i, 23) - 0.62) * 46.0 * u + 26.0 * u * u)
				var c := Color("#ffffff").lerp(Color("#3fb8d4"), u)
				b.dot_px(o, 1.0 if i % 3 != 0 else 2.0, Color(c, 1.0 - u))
		else:
			q.visible = false
	else:
		q.visible = false
	if t < ARRIVE:
		return
	# 光の柱: 月面に届いて砂の輪が広がる
	var a := t - ARRIVE
	var foot := dot(Vector2(bs.foot))
	var shaft := RBMHeroFx.env(t, ARRIVE, ARRIVE + 0.06, 2.05, 2.55)
	beam(sky, Vector2(g.x + 4, -10), g + Vector2(0, 3), 17.0, 34.0, Color(0.44, 0.84, 1.0, 0.46 * shaft), t, 0.55)
	beam(sky, Vector2(g.x + 4, -10), g + Vector2(0, 3), 7.0, 14.0, Color(0.80, 0.97, 1.0, 0.30 * shaft), t * 1.7, 0.5, 3.0)
	f.lamp(g, 26.0, 150.0, blue, 0.55 * shaft + 0.45 * exp(-6.0 * a))
	for i in range(34):
		var u := fposmod(t * (0.55 + 0.35 * n1(i, 31)) + n1(i, 32), 1.0)
		var w := lerpf(26.0, 15.0, u)
		b.dot_px(Vector2(g.x + (n1(i, 33) - 0.5) * 2.0 * w, g.y - 6.0 - (g.y - 10.0) * u), 1.0 if i % 3 != 0 else 1.6, Color(0.75, 0.97, 1.0, 0.8 * sin(PI * u) * shaft))
	var od := {"speed": 0.80, "start": 0.03, "erode": smoothstep(0.24, 0.92, a), "light": 0.92, "lit": Vector3(0.70, 0.86, 1.0), "lit_k": 0.55 * exp(-3.0 * a)}
	f.show_book(f.parts["db"], g, 0.98, a, od)
	f.show_book(f.parts["df"], g + Vector2(0, 3), 0.98, a, od)
	gust(f, a, 0.35, 0.8)
	ally_glow(f, Color("#a8e6ff"), 0.55 * exp(-3.5 * a))
	f.view["shake"] += f.hit_shake(a, 6.0, 70.0, 0.35)
	# 足の噴射: 降りるにつれて砂を外へ吹き分ける
	var jet := RBMHeroFx.env(t, ARRIVE + 0.04, ARRIVE + 0.12, LAND - 0.06, LAND + 0.02)
	if jet > 0.02:
		var beat := 0.85 + 0.15 * sin(t * 47.0)
		for side in [-7.0, 6.0]:
			flame_edge(b, foot + Vector2(side, -1), foot + Vector2(side * 1.15, 17.0 * beat), 4.2, t + side, jet, JET, side)
	# 足元のまわりへ隙間なく流れる低い輪（離れた玉にしない）
	var blow_ := RBMHeroFx.env(t, 1.62, 1.80, LAND + 0.02, LAND + 0.30)
	if blow_ > 0.02:
		var near := clampf(inverse_lerp(1.62, LAND, t), 0.0, 1.0)
		for i in range(44):
			# 外へ走る細い砂の筋
			var u := fposmod(t * 2.3 + n1(i, 46), 1.0)
			var th := TAU * float(i) * 0.618034 + 0.3 * n1(i, 47)
			var r0 := 9.0 + (46.0 + 34.0 * near) * (1.0 - pow(1.0 - u, 1.9))
			var way := Vector2(cos(th), sin(th) * 0.27)
			b.spike(g + way * r0 + Vector2(0, 3), way.normalized(), (9.0 + 12.0 * n1(i, 48)) * (1.0 - 0.4 * u) * maxf(way.length(), 0.35), 1.3, Color(0.50, 0.60, 0.74, 0.42 * blow_ * sin(PI * u)), Color(0.50, 0.60, 0.74, 0.0))
		for i in range(26):
			var u := fposmod(t * 1.15 + n1(i, 41), 1.0)
			var th := TAU * float(i) * 0.618034
			var run := 16.0 + 10.0 * near + (34.0 + 34.0 * near) * (1.0 - pow(1.0 - u, 1.8))
			f.book_puff(f.parts["dust_f"] if sin(th) > 0.0 else du, g + Vector2(cos(th) * run, sin(th) * run * 0.27 + 4.0 - 5.0 * u), 24.0 + 24.0 * u, 0.12 + 0.70 * u, i, 0.0, 0.98, 0.46 * blow_ * smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.55, 1.0, u)))
	# 着地: 低い重力で、砂がゆっくり舞い、小石が浮く
	var al := t - LAND
	if al >= 0.0:
		for i in range(32):
			var u := al / (0.55 + 0.35 * n1(i, 52))
			if u <= 0.0 or u >= 1.0:
				continue
			var th := TAU * (float(i) + 0.6 * n1(i, 51)) / 32.0
			var run := (4.0 + 62.0 * (1.0 - exp(-3.4 * al))) * (0.35 + 0.65 * sqrt(n1(i, 53)))
			f.book_puff(f.parts["dust_f"] if sin(th) > -0.1 else du, g + Vector2(cos(th) * run, sin(th) * run * 0.26 + 4.0 - (6.0 + 8.0 * n1(i, 55)) * sin(PI * 0.5 * u)), (24.0 + 12.0 * n1(i, 56)) * (0.55 + 0.6 * sqrt(u)), 0.10 + 0.84 * u, i, 0.0, 1.0, 0.55)
		f.debris(f.parts["rocks"], null, g + Vector2(0, 2), al, 10, 61, {"speed": 34.0, "up": 62.0, "size": 5.0, "grav": 84.0, "life": 1.7, "hot": 0.0, "area": Vector2(16, 6)})
		f.view["shake"] += f.hit_shake(al, 5.0, 70.0, 0.25)
	# 端末の光の幕が、味方をひとりずつ調べる
	_scan(f, b, t, out)
	# バイザーに光が走る
	var v := (t - 3.60) / 0.34
	if v > 0.0 and v < 1.0 and int(bs.pose) == 0:
		var c := dot(visor_point())
		f.twinkle(b, c + Vector2(lerpf(-5.0, 6.0, v), lerpf(3.0, -3.0, v)), 10.0 * sin(PI * v), Color(0.90, 1.0, 1.0, 1.0))

func _scan(f: RBMHeroFxBase, b: RBMHeroFxBatch, t: float, _out: float) -> void:
	var u := (t - SCAN) / 0.72
	var from := dot(px(Vector2(30, 52), Vector2(bs.foot)))
	var x0 := from.x - 70.0
	var x1 := 26.0
	var line_x := lerpf(x0, x1, clampf(u, 0.0, 1.0))
	if u > 0.0 and u < 1.0:
		var k := smoothstep(0.0, 0.10, u) * (1.0 - smoothstep(0.86, 1.0, u))
		var top := Vector2(line_x, 122.0)
		var low := Vector2(line_x - 8.0, 244.0)
		# 光の幕（端末から広がる薄い三角）と、なぞる線
		var n := 18
		for i in range(n):
			var v0 := float(i) / n
			var v1 := float(i + 1) / n
			var ka := 0.10 * k * (0.65 + 0.35 * sin(v0 * 40.0 + t * 30.0))
			b.tri(from, top.lerp(low, v0), top.lerp(low, v1), Color(CYAN, 0.02 * k), Color(CYAN, ka), Color(CYAN, ka))
		b.line(top, low, 1.0, Color(0.80, 1.0, 1.0, 0.85 * k), Color(0.80, 1.0, 1.0, 0.85 * k))
		b.line(top + Vector2(2, 0), low + Vector2(2, 0), 2.0, Color(CYAN, 0.30 * k), Color(CYAN, 0.30 * k))
		b.line(from, top, 1.0, Color(CYAN, 0.10 * k), Color(CYAN, 0.45 * k))
		b.line(from, low, 1.0, Color(CYAN, 0.10 * k), Color(CYAN, 0.45 * k))
		RBMHeroRooftop.glow(b, from, 12.0, Color(CYAN, 0.6 * k))
	# なぞられた味方を、四隅の枠で囲む
	var keys: Array = p.ally_keys()
	for i in range(keys.size()):
		var foot := dot(p.ally_foot(keys[i]))
		var hit := SCAN + 0.72 * clampf((foot.x - x0) / (x1 - x0), 0.0, 1.0)
		var s := t - hit
		if s < 0.0 or s > 0.72:
			continue
		var on := 1.0 if s > 0.10 or int(s * 40.0) % 2 == 0 else 0.25
		on *= 1.0 - smoothstep(0.54, 0.72, s)
		ally_glow(f, Color("#a8f0ff"), 0.75 * exp(-5.0 * s), i)
		var grow := 9.0 * exp(-16.0 * s)
		var r := Rect2(foot + Vector2(-17.0 - grow, -47.0 - grow), Vector2(34.0 + 2.0 * grow, 51.0 + 2.0 * grow))
		var c := Color(0.62, 0.96, 1.0, 0.95 * on)
		for cx in [0.0, 1.0]:
			for cy in [0.0, 1.0]:
				var q := r.position + r.size * Vector2(cx, cy)
				var sx := 1.0 - 2.0 * float(cx)
				var sy := 1.0 - 2.0 * float(cy)
				b.line(q, q + Vector2(7.0 * sx, 0), 1.0, c, c)
				b.line(q, q + Vector2(0, 7.0 * sy), 1.0, c, c)
		# 読み取りの短い目盛り
		for j in range(4):
			var w := 2.0 + 7.0 * n1(i * 5 + j + int(t * 14.0), 71)
			var y := r.position.y + 14.0 + 4.0 * j
			b.line(Vector2(r.end.x + 4.0, y), Vector2(r.end.x + 4.0 + w, y), 1.0, Color(c, 0.7 * on), Color(c, 0.7 * on))
