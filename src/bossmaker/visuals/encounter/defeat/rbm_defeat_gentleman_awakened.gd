extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## 覚醒後の異形紳士が倒れる「最後の一発」（2026-12-27 作り直し。火薬が爆ぜて黒い外套が煙に消える、という前の流れのまま）:
## よろめきながら二丁の銃を構え、赤い目が光る → 撃鉄の音 → 静けさ → 銃が暴発。圧力が石畳の上を左右へ走る
## → 外套の切れ端が燃えながら舞い、黒い煙の中で残りの弾がぱちぱちと爆ぜる → 銃が一丁落ちてきて、石畳の上で回って止まる。

const SOUNDS := ["enc:gent_eyes", "enc:gent_cock", "enc:gentleman_burst", "enc:gent_vanish", "game:neutral_staff_tap", "game:lightning_impact_light"]
const GMotion = preload("res://src/bossmaker/visuals/rbm_gentleman_motion.gd")
const VFX_PATHS := ["res://assets_bossmaker/battle/gentleman/motion_frames/legacy_dual_aim.png"]
const UNIT := 160.0 / 94.0
const AIM := 0.24
const COCK := 0.50
const BLAST := 0.94
const LAND := 2.02
const MUZZLE := Vector2(-38, -72)
## 残る銃（1文字=1ドット。銀の銃身・金の飾り・赤木の握り）
const GUN_ART := [
	"...........k.....k..",
	"kkkkkkkkkkkkkkkkgGk.",
	"kWWWWWWWWWWgGkkgGgk.",
	"kSSSSSSSSSSgGGGGgkk.",
	"kDDDDDDDDDDggGGgkRRk",
	".kkkkkkkkkkkgkkkRrRk",
	"..........kg.kgkRrrk",
	"...........kggk.krRk",
	"............kk..krrk",
	".................kGk",
	".................kk."]
const GUN_COLS := {"k": Color("#0d0c12"), "W": Color("#f4f6fb"), "S": Color("#bcc4d2"), "D": Color("#7a8498"), "g": Color("#b07c2c"), "G": Color("#f4c866"), "R": Color("#a8402e"), "r": Color("#6a2220")}
const COAT := [Color("#080a12"), Color("#1e2536"), Color("#46506a")]
const LINING := [Color("#30060e"), Color("#7e1020"), Color("#c83844")]
const HOT := Color("#ffe6cc")
const RED := Color("#ff5a48")
var gun: Node2D

func duration() -> float:
	return 3.35

func prepare() -> void:
	blow = {"hot": Color("#ffe6de"), "cool": Color("#d02c40"), "light": Color(1.0, 0.62, 0.52), "chips": [], "count": 0, "size": 0.0, "dust": RBMFxBook.INKSMOKE, "spark": 24}

func _stand() -> Vector2:
	return home() + Vector2(10, 0)

func build(f: RBMHeroFxBase) -> void:
	f.parts["fog"] = f.mist_quad(f.back, ["#0d0c14", "#16141f", "#211d2b", "#2f2938", "#403748", "#54485a", "#6e5f70"], {"grain": Vector2(92, 30), "seed": 7.0, "cover": 0.80})
	f.parts["surge_l"] = f.book_quad(f.back, "surge", RBMFxBook.GUNFIRE, RBMFxBook.INKSMOKE, {"halo": 0.6, "halo_col": Vector3(1.0, 0.28, 0.18), "seed": 3.0})
	f.parts["surge_r"] = f.book_quad(f.back, "surge", RBMFxBook.GUNFIRE, RBMFxBook.INKSMOKE, {"halo": 0.6, "halo_col": Vector3(1.0, 0.28, 0.18), "seed": 6.0})
	f.parts["kit"] = f.boom_kit("burst_b", RBMFxBook.GUNFIRE, RBMFxBook.INKSMOKE, {"slab": "slab_slam", "rock": RBMFxBook.COBBLE, "dust_pal": RBMFxBook.COBBLE, "seed": 2.0, "lit": Vector3(1.0, 0.42, 0.26), "halo_col": Vector3(1.0, 0.30, 0.18)})
	f.parts["wave"] = f.wave_quad(f.back, ["#2a1016", "#6e1a22", "#c03a34", "#ff8a62", "#ffe2c8"])
	f.parts["smoke"] = f.live(f.puff_layer(f.back, RBMFxBook.GUNFIRE, RBMFxBook.INKSMOKE))
	f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.COBBLE, RBMFxBook.GUNFIRE))
	f.parts["cloth"] = f.live(f.pixel_batch(f.front, false))
	var pops: Array = []
	for i in range(3):
		pops.append(f.pop_quad(f.front, i, RBMFxBook.GUNFIRE, RBMFxBook.INKSMOKE, {"halo_col": Vector3(1.0, 0.35, 0.2)}))
	f.parts["pops"] = pops
	f.parts["fog_f"] = f.mist_quad(f.front, ["#0d0c14", "#16141f", "#211d2b", "#2f2938", "#403748", "#54485a", "#6e5f70"], {"grain": Vector2(80, 22), "seed": 9.0, "cover": 0.66})
	var art: ImageTexture = f.pixel_art(GUN_ART, GUN_COLS)
	gun = f.live(one_shape(f.front, art, [Vector2.ZERO, Vector2(20, 0), Vector2(20, 11), Vector2(0, 11)], Vector2.ZERO, 1.0))
	f.parts["wisp"] = f.live(f.puff_layer(f.front, RBMFxBook.GUNFIRE, ["#3a3844", "#4c4a58", "#605e6e", "#787688", "#9290a2", "#aeacbc", "#ccccd8"]))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func act(t: float, _dt: float) -> void:
	p.at(AIM, "eyes", func(): p.sfx.play("enc:gent_eyes", -4.0))
	p.at(COCK, "cock", func(): p.sfx.play("enc:gent_cock", 0.0))
	p.at(BLAST, "blast", func():
		p.sfx.play("enc:gentleman_burst", 1.0)
		p.sfx.play("enc:gent_vanish", -7.0, 0.0, 1.7, 0.7)
		p.camera.shake(7, 0.42))
	for i in range(3):
		p.at(BLAST + 0.34 + 0.17 * i, "round%d" % i, func(): p.sfx.play("game:lightning_impact_light", -9.0, 0.0, 0.16, 1.7 - 0.2 * i))
	p.at(LAND, "gunland", func(): p.sfx.play("game:neutral_staff_tap", -3.0, 0.0, -1.0, 1.35))
	p.at(LAND + 0.20, "gunland2", func(): p.sfx.play("game:neutral_staff_tap", -8.0, 0.0, -1.0, 1.55))
	bs.pose = 11 if t < AIM else 10
	bs.foot = _stand() + Vector2(sin(t * 66.0), 0).snapped(Vector2.ONE) * 2.0 * (1.0 if t > COCK + 0.10 and t < BLAST else 0.0)
	body["heat"] = 0.40 * smoothstep(COCK, BLAST, t)
	body["heat_col"] = Vector3(1.5, 0.45, 0.36)
	gone = t > BLAST + 0.06

func muzzles() -> Array:
	var o := dot(_stand())
	return [o + Vector2(-46, -66) * UNIT * 0.5, o + Vector2(-32, -52) * UNIT * 0.5]

func step(f: RBMHeroFxBase, t: float) -> void:
	var g := dot(_stand())
	var b: RBMHeroFxBatch = f.parts["add"]
	var e := t - BLAST
	var fire := Color(1.0, 0.46, 0.30)
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [AIM, 0.30], [BLAST - 0.05, 0.58], [BLAST + 0.10, 0.25], [BLAST + 0.8, 0.40], [duration(), 0.0]])
	f.view["dim_col"] = Color(0.02, 0.0, 0.02)
	var wide := 270.0
	var fog := 0.7 * smoothstep(0.1, 0.8, t) * (1.0 - smoothstep(BLAST + 0.10, BLAST + 0.75, t))
	var hole := Vector4(g.x, g.y, 320.0 * (1.0 - exp(-4.0 * e)) if e > 0.0 else 0.0, 0.30)
	var glow := Vector3(1.0, 0.30, 0.18) * (0.9 * exp(-2.6 * e) if e >= 0.0 else 0.20 * smoothstep(COCK, BLAST, t))
	f.show_mist(f.parts["fog"], Rect2(g.x - wide, g.y - 66.0, wide * 2.0, 92.0), t, fog, {"hole": hole, "lit": glow, "lit_at": Vector3(g.x, g.y - 18.0, 170.0)})
	f.show_mist(f.parts["fog_f"], Rect2(g.x - wide, g.y - 4.0, wide * 2.0, 50.0), t + 5.0, fog * 0.8, {"hole": hole, "lit": glow, "lit_at": Vector3(g.x, g.y, 160.0)})
	if e < 0.0:
		# 赤い目が光り、火の粉が銃口へ吸い寄せられる
		var k := RBMHeroFx.env(t, AIM, AIM + 0.08, AIM + 0.16, AIM + 0.34)
		var eye := g + Vector2(-9.0, -84.0) * UNIT * 0.5
		if k > 0.0:
			f.twinkle(b, eye, 13.0 * k, Color(1.0, 0.30, 0.26, k))
		var c := smoothstep(COCK, BLAST - 0.10, t)
		for m in muzzles():
			f.gather(b, m, t, 16, 31, 34.0, RED, c)
			if c > 0.05:
				b.dot_px(m, 1.0 + 1.5 * c, Color(1.0, 0.75, 0.6, c))
		f.lamp(g + Vector2(-20, 0), 40.0, 120.0, Color(1.0, 0.36, 0.28), 0.42 * c)
		var pf: RBMFxSprites = f.parts["smoke"]
		for i in range(12):
			var u := fposmod(t * 1.1 + n1(i, 21), 1.0)
			f.book_puff(pf, g + Vector2((n1(i, 22) - 0.5) * 34.0 + 10.0 * u, -8.0 - 60.0 * u * (0.4 + 0.6 * n1(i, 23))), 9.0 + 11.0 * u, 0.35 + 0.6 * u, i, 0.0, 0.8, 0.8 * smoothstep(0.1, 0.6, t))
		return
	_explode(f, g, e, b, fire)
	_cloth(f, g, e, b)
	_pistol(f, g, t)

func _explode(f: RBMHeroFxBase, g: Vector2, e: float, b: RBMHeroFxBatch, fire: Color) -> void:
	f.show_kit(f.parts["kit"], g + Vector2(-6, 0), 1.65, e, {"life": 1.45, "dust": 1.30, "lift": 8.0, "speed": 1.12, "start": 0.06, "kick": 0.17, "flare": 0.18, "cool": 0.7, "slab_unit": 1.10, "out": 1.0 - smoothstep(1.6, 2.5, e), "dust_life": 1.2})
	var so := {"speed": 1.35, "start": 0.10, "kick": 0.16, "erode": smoothstep(0.42, 0.95, e), "light": 0.9, "heat": 1.0 - 0.55 * smoothstep(0.2, 0.7, e)}
	f.show_book(f.parts["surge_l"], g + Vector2(-26, 6), 0.72, e - 0.02, so)
	so["flip"] = true
	f.show_book(f.parts["surge_r"], g + Vector2(20, 6), 0.66, e - 0.04, so)
	f.show_wave(f.parts["wave"], g + Vector2(0, 3), e, {"reach": 380.0, "speed": 4.4, "life": 0.60, "lead": 3.0, "trail": 36.0, "squash": 0.24, "power": 0.85})
	f.lamp(g, 46.0, 390.0, fire, 1.20 * exp(-4.0 * e))
	f.ripple(g, 30.0 + 260.0 * (1.0 - exp(-4.6 * e)), 0.5 * exp(-5.0 * e))
	ally_glow(f, Color("#ff9a78"), exp(-3.2 * e))
	gust(f, e, 0.95, 0.85)
	f.view["shake"] += f.hit_shake(e, 16.0, 78.0, 0.5)
	f.flecks(b, g + Vector2(-10, -34), e, 0.9, 70, 201, 520.0, HOT, RED, -PI * 0.5, TAU, 230.0, 1.8)
	f.debris(f.parts["rocks"], f.parts["smoke"], g, e, 18, 211, {"speed": 190.0, "up": 230.0, "size": 7.0, "life": 1.6, "hot": 0.5, "glow": 0.4, "area": Vector2(30, 8)})
	# 煙の中で残りの弾が爆ぜる
	for i in range(3):
		var a := e - 0.34 - 0.17 * i
		var at: Vector2 = g + [Vector2(-24, -58), Vector2(20, -76), Vector2(-4, -36)][i]
		f.show_pop(f.parts["pops"][i], at, 0.20 + 0.03 * i, a, {"life": 0.40})
		if a >= 0.0 and a < 0.4:
			f.flecks(b, at, a, 0.34, 12, 221 + i * 7, 300.0, HOT, RED, [2.6, -0.6, -2.2][i], 1.2, 80.0, 1.3)
			f.lamp(Vector2(at.x, g.y), g.y - at.y, 120.0, fire, 0.45 * exp(-12.0 * a))
	# 黒い煙がゆっくりねじれながら昇る
	var pf: RBMFxSprites = f.parts["smoke"]
	for j in range(24):
		var i := (j * 7) % 24
		var s := e - 0.25 - 0.65 * float(i) / 24.0
		var u := s / (0.85 + 0.35 * n1(i, 232))
		if u <= 0.0 or u >= 1.0:
			continue
		var y := 14.0 + 120.0 * u * (0.75 + 0.25 * n1(i, 233))
		var sw := sin(y * 0.055 + i * 0.7 + e * 1.8) * (8.0 + 12.0 * u)
		f.plume_puff(pf, g + Vector2(sw + 16.0 * u, -y), (30.0 + 10.0 * n1(i, 234)) * (0.55 + 0.6 * sqrt(u)), u, i, Vector2.UP, 1.1, 0.55)

## 外套の切れ端（裏地は深紅）が、縁を燃やしながら舞い落ちる
func _cloth(f: RBMHeroFxBase, g: Vector2, e: float, b: RBMHeroFxBatch) -> void:
	var sb: RBMHeroFxBatch = f.parts["cloth"]
	for i in range(46):
		var a := e - 0.05 * n1(i, 301)
		var life := 1.1 + 0.9 * n1(i, 302)
		if a <= 0.0 or a >= life:
			continue
		var th := -PI * 0.5 + (n1(i, 303) - 0.5) * 2.8
		var v := (170.0 + 250.0 * n1(i, 304)) * (1.0 - exp(-3.0 * a)) / 3.0
		var pos := g + Vector2((n1(i, 305) - 0.5) * 30.0, -18.0 - 56.0 * n1(i, 306)) + Vector2.from_angle(th) * v * 1.5 + Vector2(10.0 * sin(a * 3.4 + i), 20.0 * a + 26.0 * a * a)
		if pos.y > g.y + 26.0:
			continue
		var flip := sin(a * (5.0 + 4.0 * n1(i, 307)) + i)
		var size_ := 4.0 + 4.5 * n1(i, 308)
		var rot := a * (2.0 - 4.0 * n1(i, 309)) + i
		var fade := 1.0 - smoothstep(life * 0.72, life, a)
		f.leaf(sb, pos, size_, size_ * 0.62, rot, 0.3 + 0.7 * absf(flip), COAT if flip > 0.0 else LINING, fade)
		var em := 0.5 + 0.5 * sin(a * 19.0 + i * 2.0)
		if a < life * 0.85:
			b.dot_px(pos + Vector2.from_angle(rot) * size_, 1.0, Color(RED.lerp(HOT, em), 0.9 * (1.0 - a / life)))

## 銃: 高く飛ばされて落ち、弾んで、石畳の上で回って止まる
func _pistol(f: RBMHeroFxBase, g: Vector2, t: float) -> void:
	var a := t - BLAST - 0.03
	if a < 0.0:
		return
	var from: Vector2 = muzzles()[0] + Vector2(8, 0)
	var rest := Vector2(g.x - 40.0, g.y + 9.0)
	var fly := LAND - BLAST - 0.03
	var grav := 640.0
	var vy := (grav * 0.5 * fly * fly - (rest.y - from.y)) / fly
	var x: float
	var y: float
	var rot: float
	var flat := 1.0
	# 止まる向き（銃身が左）から逆算して、回る速さを決める
	var spin := 15.0 * 0.95 * 0.95 * 0.62
	var stop := TAU * roundf((fly * 17.0 + spin - 0.16) / TAU) + 0.16
	if a < fly:
		x = lerpf(from.x, rest.x + 14.0, a / fly)
		y = from.y - vy * a + 0.5 * grav * a * a
		rot = a * (stop - spin) / fly
	else:
		var s := a - fly
		var hop := maxf(0.0, 9.0 * 4.0 * (s / 0.2) * (1.0 - s / 0.2) * 0.5) if s < 0.2 else 0.0
		x = rest.x + 14.0 * exp(-3.2 * s)
		y = rest.y - hop
		# 床の上で回り、だんだん遅くなって止まる
		var left := maxf(0.0, 0.95 - s)
		rot = stop - 15.0 * left * left * 0.62
		flat = 0.52
		var sh := Color(0.01, 0.01, 0.03, 0.5)
		var sb: RBMHeroFxBatch = f.parts["cloth"]
		sb.quad(Vector2(x - 8, y + 3), Vector2(x + 8, y + 3), Vector2(x + 6, y + 5), Vector2(x - 6, y + 5), sh, sh, sh, sh)
		var dir := Vector2(cos(rot + PI), sin(rot + PI) * flat)
		# 止まりかけた銃口から、細い煙が1本立つ
		f.smoke_line(sb, Vector2(x, y) + dir * 9.0 + Vector2(0, -1), t, LAND + 0.66, LAND + 60.0, Color(0.80, 0.84, 0.92, 0.62), 1.45, 48.0, 0.9)
	gun.add(0, Vector2(x, y), rot, Color.WHITE, 1.0, flat)
	# 街灯に照らされて鈍く光る。止まった時に一度きらめく
	var ad: RBMHeroFxBatch = f.parts["add"]
	var still := a - fly
	if still > 0.0:
		f.lamp(Vector2(x, g.y + 4.0), 22.0, 100.0, Color(1.0, 0.72, 0.42), 0.42 * smoothstep(0.0, 0.5, still))
		var gl := RBMHeroFx.env(still, 0.92, 1.0, 1.06, 1.30)
		f.twinkle(ad, Vector2(x, y) + Vector2(cos(rot + PI), sin(rot + PI) * flat) * 5.0, 11.0 * gl, Color(1.0, 0.94, 0.82, gl))
