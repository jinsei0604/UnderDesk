extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## ヒーロー（漆黒のオメガ）の撃破（2026-12-27 エフェクトだけ作り直した。流れ・時刻・コマ・音は前と同じ）。
## 覚醒前: 鎧の継ぎ目が放電して煙を吹く・胸の灯が赤く点滅 → 片膝（床がひび割れて土ぼこり）→ 灯が消える → 青い光にほどけて夜空へ昇る。
## 覚醒後: 膝をつき、闇の中から青い光が漏れて大きくなる → 闇が爆ぜ、床が割れ、青い炎の柱が闇を吹き飛ばす → 元の姿で膝をつき、青い光にほどける。

const Motion := preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_motion.gd")
const T := RBMHeroFxTiming.DOWN
const TA := RBMHeroFxTiming.FALL
const ROOT := "res://assets_bossmaker/battle/hero_boss_awakened/defeat/"
const SOUNDS := ["game:hero_boss/defeat", "game:hero_boss/awakened_defeat"]
const VFX_PATHS := ["res://assets_bossmaker/battle/hero_boss/motion/cels.png", ROOT + "omega.png", ROOT + "release2.png", ROOT + "release3.png", ROOT + "release1.png",
	"res://assets_bossmaker/battle/hero_boss/aura_fields/release1.res", "res://assets_bossmaker/battle/hero_boss/aura_fields/release2.res", "res://assets_bossmaker/battle/hero_boss/aura_fields/release3.res"]
const CANVAS := Vector2(112, 100)
const CANVAS_FOOT := Vector2(56, 98)
const KNEEL_CENTER := Vector2(42, 98)
const CEL_TOP_LEFT := {"omega": Vector2(-25, -90), "release2": Vector2(-28, -66), "release3": Vector2(-34, -92), "release1": Vector2(-47, -63)}
const SPARK_AT := [Vector2(-16, -70), Vector2(14, -55), Vector2(-6, -32), Vector2(18, -74), Vector2(-12, -48)]
const SPARK_DIR := [-2.4, -0.6, -1.9, -0.9, -2.7]
const BLUE := Color("#5cc6fa")
const PALE := Color("#c8f4ff")
const WHITE := Color("#f4fdff")
const RED := Color("#ff3d3d")
const RED_HOT := Color("#ffb0a0")
const CHEST := {"bridge0": Vector2(-8, -52), "release0": Vector2(0, -56), "release1": Vector2(0, -37), "omega": Vector2(-1, -58), "release2": Vector2(2, -42), "release3": Vector2(4, -62)}
const VOID := [Color("#0a0410"), Color("#5a0c26"), Color("#ff4a66")]
var aw := false
var cel := "bridge0"
var sheet_tex: Texture2D
var tex := {}
var dark_aura: RBMHeroDarkAura
var blue_aura: RBMHeroDarkAura

func duration() -> float:
	return float((TA if asset.ends_with("_awakened") else T).end)

func prepare() -> void:
	aw = asset.ends_with("_awakened")
	cel = "omega" if aw else "bridge0"
	sheet_tex = load(Motion.SHEET_PATH)
	for c in CEL_TOP_LEFT:
		tex[c] = load(ROOT + c + ".png")
	blow = {"hot": Color("#ffffff"), "cool": Color("#ff5a70") if aw else BLUE, "light": Color(1.0, 0.45, 0.5) if aw else Color(0.6, 0.85, 1.0), "chips": RBMFxBook.METAL, "count": 9, "size": 5.0, "dust": RBMFxBook.VOIDDUST if aw else RBMFxBook.MOONDUST, "spark": 28}
	body["pal"] = hexes(["#ffffff", "#c8f4ff", "#5cc6fa", "#1f68e4", "#123a96"])

func begin() -> void:
	super.begin()
	p.sfx.play("game:hero_boss/awakened_defeat" if aw else "game:hero_boss/defeat", 1.0)

func build(f: RBMHeroFxBase) -> void:
	if aw:
		dark_aura = RBMHeroDarkAura.new()
		f.back.add_child(dark_aura)
		dark_aura.setup("dark")
		blue_aura = RBMHeroDarkAura.new()
		f.back.add_child(blue_aura)
		blue_aura.setup("blue")
		blue_aura.visible = false
		f.parts["wave"] = f.wave_quad(f.back, ["#3a0616", "#8c0f2c", "#e4304c", "#ff9aa0", "#ffffff"], {"seed": 4.0, "gaps": 0.4})
		f.parts["wave2"] = f.wave_quad(f.back, ["#0a1a52", "#1f68e4", "#5cc6fa", "#c8f4ff", "#ffffff"], {"seed": 7.0, "gaps": 0.45})
		f.parts["kit"] = f.boom_kit("burst_a", RBMFxBook.VOIDFIRE, RBMFxBook.VOIDSMOKE, {"seed": 6.0, "slab": "slab_slam", "rock": RBMFxBook.ROOFTOP, "dust_pal": RBMFxBook.VOIDDUST, "halo_col": Vector3(1.0, 0.16, 0.26), "lit": Vector3(1.0, 0.35, 0.4)})
		f.parts["plume"] = f.book_quad(f.back, "column", RBMFxBook.BLUEPLASMA, RBMFxBook.BLUESMOKE, {"seed": 3.0, "halo": 1.0, "halo_col": Vector3(0.3, 0.7, 1.0)})
		f.parts["pops"] = [f.pop_quad(f.back, 1, RBMFxBook.VOIDFIRE, RBMFxBook.VOIDSMOKE, {"seed": 3.0}), f.pop_quad(f.back, 2, RBMFxBook.VOIDFIRE, RBMFxBook.VOIDSMOKE, {"seed": 7.0}), f.pop_quad(f.back, 3, RBMFxBook.BLUEPLASMA, RBMFxBook.BLUESMOKE, {"seed": 9.0})]
	else:
		f.parts["wave2"] = f.wave_quad(f.back, ["#0a1a52", "#1f68e4", "#5cc6fa", "#c8f4ff", "#ffffff"], {"seed": 7.0, "gaps": 0.5})
	f.parts["dust"] = f.live(f.puff_layer(f.back, RBMFxBook.BLUEPLASMA, RBMFxBook.VOIDDUST if aw else RBMFxBook.MOONDUST))
	f.parts["rocks"] = f.live(f.rock_layer(f.front, RBMFxBook.ROOFTOP, RBMFxBook.VOIDFIRE))
	f.parts["chips"] = f.live(f.rock_layer(f.front, RBMFxBook.METAL, RBMFxBook.BLUEPLASMA))
	f.parts["smoke"] = f.live(f.puff_layer(f.front, RBMFxBook.VOIDFIRE if aw else RBMFxBook.BLUEPLASMA, RBMFxBook.VOIDSMOKE if aw else RBMFxBook.SOOT))
	f.parts["solid"] = f.live(f.pixel_batch(f.front, false))
	f.parts["add"] = f.live(f.pixel_batch(f.front))

## 鼓動のたびに一段ずつ強くなる値（途中で弱めない。点滅にしない）
static func tension(t: float) -> float:
	var v := RBMHeroFx.ramp(t, float(TA.kneel), float(TA.burst)) * 0.4
	for at in TA.beats:
		v += 0.2 * RBMHeroFx.ramp(t, float(at), float(at) + 0.09)
	return v

func act(t: float, _dt: float) -> void:
	var kneel_at := float(TA.kneel) if aw else float(T.kneel)
	var recoil := 18.0 - 6.0 * RBMHeroFx.ramp(t, 0.0, float(TA.kneel) if aw else float(T.stand))
	bs.foot = home() + Vector2(roundf(recoil / 2.0) * 2.0, 0)
	if aw:
		cel = "omega" if t < float(TA.kneel) else ("release2" if t < float(TA.burst) else ("release3" if t < float(TA.restore) else "release1"))
		if t >= kneel_at and t < float(TA.burst):
			bs.foot += Vector2(sin(t * 47.0), 0.0).snapped(Vector2.ONE) * roundf(tension(t) * 2.0) * 2.0
		var e := t - float(TA.burst)
		var re := t - float(TA.restore)
		body["heat"] = 0.55 * tension(t) if e < 0.0 else 0.0
		body["heat_low"] = 0.0
		body["heat_col"] = Vector3(0.35, 1.0, 1.7)
		body["flash_col"] = Vector3(0.86, 0.97, 1.0)
		white = maxf((1.0 - RBMHeroFx.ramp(e, 0.05, 0.18)) if e >= 0.0 else 0.0, 0.75 * (1.0 - RBMHeroFx.ramp(re, 0.0, 0.32)) if re >= 0.0 else 0.0)
	else:
		cel = "bridge0" if t < float(T.stand) else ("release0" if t < float(T.kneel) else "release1")
		body["desat"] = 0.45 * RBMHeroFx.ramp(t, float(T.out), float(T.out) + 0.25)
		body["dark"] = 0.22 * RBMHeroFx.ramp(t, float(T.out), float(T.out) + 0.25)
		body["dark_col"] = Vector3(0.03, 0.06, 0.16)
	_melt(t)

## 上から青い光にほどける
func _melt(t: float) -> void:
	var t0 := float(TA.fade) if aw else float(T.melt)
	var t1 := (float(TA.gone) if aw else float(T.gone)) - 0.06
	var u := RBMHeroFx.ramp(t, t0, t1)
	var a := pose_area(0, Vector2(bs.foot))
	body["burn"] = u
	body["burn_from"] = Vector2(a.get_center().x, a.position.y - 4.0)
	body["burn_axis"] = Vector2(0, 1)
	body["burn_reach"] = a.size.y + 14.0
	body["burn_dir"] = 0.72
	body["burn_grain"] = 0.13
	gone = t >= t1 + 0.04

func pose_area(_pose: int, foot: Vector2) -> Rect2:
	if cel == "release1" and not aw:
		return Rect2(foot + Vector2(-33, -63) * 2.0, Vector2(66, 63) * 2.0)
	if aw:
		return Rect2(foot + Vector2(CEL_TOP_LEFT[cel]) * 2.0, Vector2(66, -Vector2(CEL_TOP_LEFT[cel]).y) * 2.0)
	var r := Motion.rect(cel)
	return Rect2(foot - Vector2(roundf(r.size.x * 0.5), r.size.y) * 2.0, r.size * 2.0)

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	if mod.a <= 0.003:
		return
	var foot: Vector2 = Vector2(bs.foot) + Vector2(0, sink)
	if aw:
		ci.draw_texture_rect(tex[cel], Rect2(foot - CANVAS_FOOT * 2.0, CANVAS * 2.0), false, mod)
	elif cel == "release1":
		ci.draw_texture_rect(tex["release1"], Rect2(foot - KNEEL_CENTER * 2.0, CANVAS * 2.0), false, mod)
	else:
		var r := Motion.rect(cel)
		ci.draw_texture_rect_region(sheet_tex, Rect2(foot - Vector2(roundf(r.size.x * 0.5), r.size.y) * 2.0, r.size * 2.0), r, mod)

func _step_all(f: RBMHeroFxBase, t: float) -> void:
	super._step_all(f, t)
	if not aw:
		return
	var g := dot(Vector2(bs.get("foot", home())))
	var clock_ := maxf(blow_t, 0.0) + 1.0
	var dark := 0.0
	if t < float(TA.burst):
		dark = 1.0 + 1.6 * tension(maxf(t, 0.0)) if t > 0.0 else 1.0
	dark_aura.show_on(cel, g + Vector2(CEL_TOP_LEFT[cel]), g, 0.0, dark, clock_)
	var blue := 0.8 * RBMHeroFx.ramp(t, float(TA.restore), float(TA.restore) + 0.35) * (1.0 - RBMHeroFx.ramp(t, float(TA.fade) + 0.1, float(TA.gone) - 0.35))
	blue_aura.show_on(cel, g + Vector2(CEL_TOP_LEFT[cel]), g, 0.0, blue, clock_)

func step(f: RBMHeroFxBase, t: float) -> void:
	if aw:
		_after(f, t)
	else:
		_before(f, t)
	_light_away(f, t)

func _chest() -> Vector2:
	return dot(Vector2(bs.foot)) + Vector2(CHEST[cel]) + (Vector2(-14, 0) if aw and cel == "release1" else Vector2.ZERO)

## 体が青い光の粒になって昇る。粒は渦を描いて夜空へ上がり、小さくなって星のようにまたたく
func _light_away(f: RBMHeroFxBase, t: float) -> void:
	var t0 := float(TA.fade) if aw else float(T.melt)
	var t1 := float(TA.gone) if aw else float(T.gone)
	if t < t0:
		return
	var b: RBMHeroFxBatch = f.parts["add"]
	var foot := dot(Vector2(bs.foot))
	var a := pose_area(0, Vector2(bs.foot))
	var cx := a.get_center().x * 0.5
	var top := a.position.y * 0.5
	var tall := a.size.y * 0.5
	for i in range(190):
		var h := n1(i, 501)
		var s := (t - (t0 + (t1 - t0) * (0.03 + 0.94 * h)) - 0.10 * n1(i, 502)) / (0.95 + 0.75 * n1(i, 503))
		if s <= 0.0 or s >= 1.0:
			continue
		var x0 := (n1(i, 504) - 0.5) * (30.0 + 34.0 * h)
		var up := 10.0 * s + (120.0 + 90.0 * n1(i, 505)) * s * s
		var tw := 0.5 + 0.5 * sin(t * (9.0 + 6.0 * n1(i, 506)) + i)
		var q := Vector2(cx + x0 * (1.0 - 0.45 * s) + 15.0 * s * sin(s * 4.5 + TAU * n1(i, 507)), top + tall * h - up)
		var big := i % 9 == 0
		var col: Color = WHITE if s < 0.18 else (PALE if i % 3 != 0 else BLUE)
		var fade := (1.0 - s) * (0.55 + 0.45 * tw) if s > 0.5 else 1.0
		if big:
			f.twinkle(b, q, 5.5 * (1.0 - 0.5 * s) * (0.6 + 0.4 * tw), Color(col, fade))
		else:
			# 四角い粒に見えないように、細い光の尾を引いて昇らせる
			var long_ := (8.0 + 20.0 * s) * (0.55 + 0.9 * n1(i, 508))
			b.line(q, q + Vector2(0, long_), 1.0, Color(PALE, 0.80 * fade), Color(BLUE, 0.0))
			if i % 3 == 0:
				b.line(q + Vector2(0, 1), q + Vector2(0, long_ * 0.5), 2.0, Color(BLUE, 0.42 * fade), Color(BLUE, 0.0))
			b.dot_px(q, 1.0 if i % 4 != 0 else 1.0 + 0.9 * (1.0 - s), Color(col, fade))
	var line_y := top + (tall + 4.0) * RBMHeroFx.ramp(t, t0, t1 - 0.06)
	var w := RBMHeroFx.env(t, t0, t0 + 0.25, t1 - 0.1, t1 + 0.35)
	f.lamp(foot + Vector2(cx - foot.x, 0), maxf(foot.y - line_y, 8.0), 150.0, Color(0.45, 0.80, 1.0), 0.85 * w)
	ally_glow(f, Color("#9ad8ff"), 0.35 * w)

func _before(f: RBMHeroFxBase, t: float) -> void:
	var foot := dot(Vector2(bs.foot))
	var b: RBMHeroFxBatch = f.parts["add"]
	var sm: RBMFxSprites = f.parts["smoke"]
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.0], [0.4, 0.18], [T.kneel, 0.32], [T.out, 0.52], [T.gone, 0.42], [T.end, 0.12]])
	f.view["dim_col"] = Color(0.02, 0.03, 0.09)
	# 鎧の継ぎ目が放電し、煙を吹き、鎧のかけらが落ちる
	for i in range(T.sparks.size()):
		var a := t - float(T.sparks[i])
		if a < 0.0 or a > 1.3:
			continue
		var at := foot + Vector2(SPARK_AT[i])
		if t >= float(T.kneel):
			at = _chest() + Vector2(SPARK_AT[i]) * Vector2(0.55, 0.20)
		f.flecks(b, at, a, 0.55, 26, 61 + i * 7, 230.0, WHITE, BLUE, float(SPARK_DIR[i]), PI * 0.9, 330.0, 1.6)
		if a < 0.20:
			for j in range(3):
				var ang := float(SPARK_DIR[i]) + (float(j) - 1.0) * 0.9
				f.bolt(b, null, at, at + Vector2.from_angle(ang) * (24.0 + 22.0 * n1(i * 3 + j, 41)), int(t * 30.0) * 7 + i * 5 + j, 0.75, Color(BLUE, 0.8), WHITE, 8, 0.24)
			f.view["shake"] += f.hit_shake(a, 3.0, 90.0, 0.12)
		f.lamp(Vector2(at.x, foot.y), foot.y - at.y, 110.0, Color(0.55, 0.82, 1.0), 0.75 * exp(-7.0 * a))
		f.debris(f.parts["chips"], null, Vector2(at.x, foot.y), a, 4, 71 + i, {"speed": 70.0, "up": 70.0, "size": 4.4, "y0": foot.y - at.y, "life": 1.3, "hot": 0.0, "area": Vector2(2, 1)})
		for m in range(17):
			# 1本の細い煙が立ち昇る（離れた玉にしない）
			var j := (m * 5) % 17
			var s := (a - 0.04 - 0.025 * j) / 0.74
			if s <= 0.0 or s >= 1.0:
				continue
			var dir := Vector2.from_angle(float(SPARK_DIR[i]))
			f.plume_puff(sm, at + dir * (5.0 + 9.0 * (1.0 - exp(-4.0 * s))) + Vector2(3.0 * sin(s * 4.0 + i * 2.0 + j * 0.25), -32.0 * s), 8.0 + 13.0 * sqrt(s), s, i * 19 + j, Vector2.UP, 0.95, 0.70)
	# 胸の灯: 赤く点滅し、だんだん速くなる（小さな灯。床の明かりは点滅させず、じわりと弱まる）
	var chest := _chest()
	if t >= float(T.blink) and t < float(T.out):
		var phase := fmod(_phase(t), 1.0)
		var on := phase < 0.5
		RBMHeroRooftop.glow(b, chest, 11.0 if on else 5.0, Color(RED, 0.85 if on else 0.35))
		if on:
			RBMHeroRooftop.glow(b, chest, 3.6, RED_HOT)
			b.line(chest + Vector2(-9, 0), chest + Vector2(9, 0), 1.0, Color(RED_HOT, 0.0), Color(RED_HOT, 0.0))
		f.lamp(foot, foot.y - chest.y, 70.0, Color(1.0, 0.28, 0.24), 0.42 * RBMHeroFx.env(t, float(T.blink), 0.5, 1.4, float(T.out)))
	var oa := t - float(T.out)
	if oa >= 0.0 and oa < 0.5:
		var k := 1.0 - RBMHeroFx.ramp(oa, 0.0, 0.42)
		RBMHeroRooftop.glow(b, chest, 20.0 * k, Color(RED, 0.8 * k))
		f.flecks(b, chest, oa, 0.45, 16, 91, 90.0, RED_HOT, RED, -PI * 0.5, TAU, 120.0, 1.4)
		f.lamp(foot, foot.y - chest.y, 100.0, Color(1.0, 0.35, 0.3), 0.8 * k * k)
	# 片膝をつく: 屋上の床がひび割れ、土ぼこりが左右へ流れる
	var ka := t - float(T.kneel)
	if ka >= 0.0:
		f.debris(f.parts["rocks"], null, foot + Vector2(2, 2), ka, 12, 33, {"speed": 90.0, "up": 150.0, "size": 5.0, "life": 1.2, "hot": 0.0, "area": Vector2(20, 6)})
		_ground_dust(f, foot + Vector2(2, 3), ka, 20, 46.0)
		f.view["shake"] += f.hit_shake(ka, 9.0, 70.0, 0.30)
		f.ripple(foot, 10.0 + 120.0 * (1.0 - exp(-3.6 * ka)), 0.30 * exp(-4.0 * ka), Color(0.62, 0.80, 1.0))
	f.show_wave(f.parts["wave2"], foot + Vector2(0, 3), t - float(T.melt), {"reach": 170.0, "speed": 2.6, "life": 0.60, "lead": 2.4, "trail": 40.0, "squash": 0.25, "power": 0.22})

static func _phase(t: float) -> float:
	var b := float(T.blink)
	var o := float(T.out)
	var tt := minf(t, o) - b
	return maxf(0.0, float(T.blink_f0) * tt + (float(T.blink_f1) - float(T.blink_f0)) * tt * tt / (2.0 * (o - b)))

func _ground_dust(f: RBMHeroFxBase, c: Vector2, a: float, n: int, wide: float) -> void:
	f.dust_run(f.parts["dust"], c, a, n, 131, wide, 17.0, 14.0, 0.85, 7.0, 0.95)

func _after(f: RBMHeroFxBase, t: float) -> void:
	var foot := dot(Vector2(bs.foot))
	var g := dot(home()) + Vector2(6, 0)
	var chest := _chest()
	var b: RBMHeroFxBatch = f.parts["add"]
	var so: RBMHeroFxBatch = f.parts["solid"]
	var ten := tension(t)
	var e := t - float(TA.burst)
	f.view["dim"] = RBMHeroFx.key(t, [[0.0, 0.15], [TA.kneel, 0.36], [float(TA.burst) - 0.04, 0.72], [float(TA.burst) + 0.06, 0.12], [TA.restore, 0.30], [TA.fade, 0.42], [TA.gone, 0.34], [float(TA.end) + 0.5, 0.05]])
	f.view["dim_col"] = Color(0.02, 0.0, 0.05)
	# 膝をつく
	var ka := t - float(TA.kneel)
	if ka >= 0.0 and ka < 1.0:
		_ground_dust(f, g + Vector2(0, 3), ka, 14, 34.0)
		f.debris(f.parts["rocks"], null, g + Vector2(0, 2), ka, 8, 33, {"speed": 80.0, "up": 130.0, "size": 4.6, "life": 0.9, "hot": 0.0, "area": Vector2(18, 5)})
		f.view["shake"] += f.hit_shake(ka, 5.0, 70.0, 0.24)
	if e < 0.0:
		# 闇の奥から青い光が漏れ、だんだん大きくなる
		var n := int(1.0 + ten * 5.0)
		var sd := int(t * 15.0)
		for i in range(n):
			var ang := TAU * n1(i, sd)
			var reach := 18.0 + 46.0 * ten * n1(i, sd + 5)
			var from := chest + Vector2((n1(i, sd + 7) - 0.5) * 18.0, (n1(i, sd + 9) - 0.5) * 26.0)
			f.bolt(b, so, from, from + Vector2.from_angle(ang) * reach * Vector2(1.0, 0.8), sd * 3 + i * 13, 0.7 + 0.5 * ten, Color(BLUE, 0.85), WHITE, 9, 0.24)
		f.gather(b, chest, t, 34, 17, 96.0, PALE, minf(ten, 1.0), 1.8, 0.85)
		f.embers(b, Rect2(g.x - 60, g.y - 26, 120, 34), t, 40, 11, 130.0, Color("#ff5a70"), minf(ten * 1.3, 1.0), 1.8, 8.0)
		f.lamp(g, g.y - chest.y, 90.0 + 130.0 * ten, Color(0.40, 0.76, 1.0), 0.95 * minf(ten, 1.0))
		ally_glow(f, Color("#8fd0ff"), 0.5 * minf(ten, 1.0))
		for i in range(TA.beats.size()):
			f.view["shake"] += f.hit_shake(t - float(TA.beats[i]), 3.0 + 2.0 * i, 62.0, 0.16)
		return
	# 闇が爆ぜる: 床が割れ、黒紅の爆炎が横へ広がり、青い炎の柱がそれを突き破る
	f.show_kit(f.parts["kit"], g + Vector2(0, 4), 2.10, e, {"life": 1.0, "out": 1.0 - smoothstep(0.50, 1.15, e), "dust": 1.55, "light": 1.05, "heat": 1.0, "cool": 0.55, "start": 0.06, "kick": 0.20, "speed": 1.30, "slab_unit": 1.2, "slab_heat": 0.5})
	var pe := e - 0.10
	f.show_book(f.parts["plume"], g + Vector2(-4, 2), 1.75, pe, {"speed": 1.15, "start": 0.08, "kick": 0.36, "heat": 1.1 - 0.35 * RBMHeroFx.ramp(pe, 0.5, 1.1), "erode": RBMHeroFx.ramp(pe, 0.55, 1.10), "light": 1.25, "tail": 1.0, "foot": 1.0})
	f.show_wave(f.parts["wave"], g + Vector2(0, 3), e, {"reach": 480.0, "speed": 3.6, "life": 0.78, "lead": 4.0, "trail": 66.0, "squash": 0.25, "power": 1.0})
	f.show_wave(f.parts["wave2"], g + Vector2(0, 3), t - float(TA.restore), {"reach": 260.0, "speed": 3.0, "life": 0.80, "lead": 3.0, "trail": 40.0, "squash": 0.25, "power": 0.9})
	for i in range(3):
		var pa: float = e - float([0.05, 0.12, 0.17][i])
		if pa >= 0.0:
			f.show_pop(f.parts["pops"][i], g + [Vector2(-94, -46), Vector2(98, -64), Vector2(52, -122)][i], [1.25, 1.20, 1.05][i], pa, {"life": 0.66})
		else:
			(f.parts["pops"][i] as ColorRect).visible = false
	f.debris(f.parts["rocks"], f.parts["smoke"], g, e, 28, 61, {"speed": 290.0, "up": 380.0, "size": 10.0, "life": 1.4, "hot": 0.6, "trail": 0.22, "trail_to": 0.35, "area": Vector2(38, 10)})
	f.lamp(g, 60.0, 400.0, Color(1.0, 0.40, 0.46), 1.35 * exp(-6.0 * e))
	f.lamp(g, 74.0, 380.0, Color(0.42, 0.78, 1.0), 1.25 * RBMHeroFx.env(e, 0.08, 0.20, 0.5, 1.7))
	f.ripple(g, 30.0 + 420.0 * (1.0 - exp(-3.6 * e)), 0.65 * exp(-3.8 * e), Color(0.48, 0.76, 1.0))
	ally_glow(f, Color("#ff9aa4").lerp(Color("#9ad8ff"), RBMHeroFx.ramp(e, 0.08, 0.3)), exp(-1.6 * e))
	gust(f, e, 1.15, 0.95)
	f.view["shake"] += f.hit_shake(e, 19.0, 63.0, 0.7)
	f.flecks(b, chest, e, 0.80, 56, 43, 620.0, Color("#ffd0d6"), Color("#ff3a58"), -PI * 0.5, TAU, 180.0, 2.0)
	f.flecks(b, chest, pe, 0.95, 60, 47, 520.0, WHITE, BLUE, -PI * 0.5, TAU, 170.0, 1.9)
	# はがれた闇のかけら（黒く、縁だけ紅い）が飛び散って消える
	for i in range(46):
		var life := 0.65 + 0.55 * n1(i, 161)
		if e >= life:
			continue
		var ang := TAU * n1(i, 162)
		var sp_ := 150.0 + 330.0 * n1(i, 163)
		var q := chest + Vector2(cos(ang) * sp_, sin(ang) * sp_ * 0.75 - 70.0) * (1.0 - exp(-2.6 * e)) / 2.6 + Vector2(0, 130.0 * e * e)
		f.pane(so, q, (4.0 + 7.0 * n1(i, 164)) * (1.0 - 0.5 * e / life), i, e * 9.0 * (n1(i, 165) - 0.5) + i, cos(e * 8.0 + i), VOID, 1.0 - smoothstep(life * 0.6, life, e))
	# 元の姿に戻った後: 体と床から青い光が立ちのぼる
	var rise := RBMHeroFx.env(t, float(TA.restore), float(TA.restore) + 0.3, float(TA.fade) + 0.4, float(TA.gone))
	f.embers(b, Rect2(foot.x - 52, foot.y - 40, 76, 44), t, 34, 63, 90.0, PALE, rise, 2.0, 8.0)
	f.embers(b, Rect2(g.x - 90, g.y - 30, 180, 40), e, 46, 53, 120.0, Color("#ff5a70"), RBMHeroFx.env(e, 0.10, 0.35, 0.8, 1.3), 1.9, 14.0)
