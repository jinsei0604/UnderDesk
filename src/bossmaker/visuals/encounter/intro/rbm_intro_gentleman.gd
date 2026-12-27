extends "res://src/bossmaker/visuals/encounter/rbm_intro_stage_base.gd"
## 異形紳士の登場「硝子の弾痕」（2026-11-23 作り直し。ユーザー「機械武者と同じように画面全体を使って、画面が真っ暗の中で
## 銃弾を撃って画面にひび割れが起きるような」）。機械武者と同じ長い登場（約6.5秒）。
## 闇: 画面は黒いガラスに覆われて真っ暗。遠くで鐘が鳴る。
## 三発: 闇の中から銃声だけが響き、弾が画面（ガラス）に当たって弾痕とひびが走る（2026-11-23 ユーザー「弾痕だけにして、
##       異形紳士は映さないように」→ 闇の中では紳士の姿・銃口の光・赤い目は描かない。ひびが一瞬光るだけ）。
## 間: 撃鉄を起こす音だけ。
## 最後の一発: 画面の真ん中に撃ち込まれ、ひびが画面じゅうに走って一瞬止まり → ガラスが真ん中から砕け散る。
## 登場: 破片の向こうに、銃を構えたままの紳士（銃口から煙）。銃を下ろして帽子に手をかけ、深く一礼 → 題字。
## 2026-12-27 作り直し: 流れ・音・時刻はそのまま。最後のひびのとおりに割れる破片（夜の街が映る）、弾痕から飛ぶ欠片、床を這う霧が
## 砕けた風で吹き払われて戻る動き、月明かり、石畳へ落ちて跳ねるガラス、銃口から立つ細い煙。
## ガラスの層は rbm_intro_gentleman_glass.gd。絵は本番の紳士のコマ（motion_frames）をそのまま使い、伸縮・回転はしない。
## 音は1本の専用の音（gent_intro_v2.wav、tools/gentleman/audio/build_intro.mjs が下の T の時刻で作る）。

const Glass = preload("res://src/bossmaker/visuals/encounter/rbm_intro_gentleman_glass.gd")
const GMotion = preload("res://src/bossmaker/visuals/rbm_gentleman_motion.gd")
## この演出で鳴らす音（事前読み込みの宣言）。
const SOUNDS := ["enc:gent_intro_v2"]
## 本番の紳士のコマ（motion_frames）。
const FRAMES := ["hat_reach_00", "hat_reach_15", "normal_draw_fire_05", "normal_draw_fire_11", "normal_draw_fire_15",
	"bow_down_04", "bow_down_08", "bow_down_15", "bow_up_08"]
## 時刻（秒、登場の再生の時刻）。音の組み立て（build_intro.mjs）もこれを読む。
const T := {"track": 0.30, "bell": 0.50, "eyes": 0.95, "shot1": 1.40, "shot2": 1.88, "shot3": 2.28, "cock": 2.78, "final": 3.22, "break": 3.58, "lower": 4.30, "hat": 4.50, "bow": 4.90, "up": 5.55, "end": 6.50}
## 闇の中の三発 [時刻の名前, 立つ場所（元の場所からの横のずれ）, 弾痕の場所（画面）, ひびの半径, 放射のひびの数]
const SHOTS := [["shot1", 0.0, Vector2(500, 290), 230.0, 11], ["shot2", -300.0, Vector2(235, 455), 200.0, 10], ["shot3", 170.0, Vector2(905, 180), 210.0, 10]]
const CENTER := Vector2(640, 345)

const UNIT := 160.0 / 94.0
const RED := Color(1.0, 0.15, 0.15)
const FOG := Color(0.62, 0.64, 0.72)
const AIM := "normal_draw_fire_15"
const RECOIL := "normal_draw_fire_11"
## 目の位置（コマの画素、足元からの相対）
const EYES := {"hat_reach_00": [Vector2(-6, -80), Vector2(-2, -80)], "normal_draw_fire_15": [Vector2(-12, -73), Vector2(-8, -74)]}
## 撃鉄（構えた絵、足元からの相対）
const HAMMER := Vector2(-28, -67)

var glass: Glass
var gf := ""           # 砕けた後の本体のコマ（戦場に描く）
var home := Vector2.ZERO
# 闇の中の紳士（ガラスの上に描く）
var fig_frame := ""
var fig_foot := Vector2.ZERO
var fig_k := 0.0
var dark_eyes := 0.0
var dark_eye_frame := "hat_reach_00"
var hammer_k := 0.0

func prepare() -> void:
	super.prepare()
	eye_color = RED
	home = p.boss_foot()
	glass = Glass.new()
	glass.name = "IntroGentlemanGlassLayer"
	p.add_child(glass)
	glass.setup(p.view, p.camera)
	glass.scene = fx.stage_bg()
	glass.figure_fn = _draw_figure
	glass.extra_glow_fn = _draw_dark_glow

func duration() -> float:
	return float(T.end)

# --- 描画 -------------------------------------------------------------------

func draw_body(ci: CanvasItem) -> void:
	if gf.is_empty():
		return
	ci.draw_set_transform(home.round(), 0.0, Vector2(UNIT, UNIT))
	ci.draw_texture(GMotion.texture(gf), Vector2(-72, -112), Color.WHITE)
	ci.draw_set_transform(Vector2.ZERO)

func draw_flat(_ci: CanvasItem) -> void:
	pass

func eye_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for e in EYES.get(gf, []):
		out.append((home + Vector2(e) * UNIT).round())
	return out

## 戦場の座標 → 画面の座標（ガラスの層は画面の座標）。
func scr(v: Vector2) -> Vector2:
	return p.stage.get_global_transform_with_canvas() * v - Vector2(glass.glass_layer.offset)

func _muzzle(foot: Vector2, frame: String) -> Dictionary:
	var g := GMotion.gun(frame, "near")
	return {"p": foot + Vector2(g.p) * UNIT, "d": Vector2(g.d)}

## 闇の中で銃口の光に照らされた紳士（暖かい光で明るく、光が消えると闇に沈む）と、銃口の煙。
func _draw_figure(ci: CanvasItem) -> void:
	var xf: Transform2D = Transform2D(0.0, -Vector2(glass.glass_layer.offset)) * p.stage.get_global_transform_with_canvas()
	if fig_k > 0.0 and not fig_frame.is_empty():
		var k := fig_k
		ci.draw_set_transform_matrix(xf * Transform2D(0.0, Vector2(UNIT, UNIT), 0.0, fig_foot.round()))
		ci.draw_texture(GMotion.texture(fig_frame), Vector2(-72, -112), Color(0.35 + 1.25 * k, 0.3 + 0.95 * k, 0.28 + 0.7 * k, minf(1.0, k * 1.6)))
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)

## 加算の光: 照らされた床・闇の中の赤い目・撃鉄の閃き。
func _draw_dark_glow(ci: CanvasItem) -> void:
	if fig_k > 0.0:
		var f := scr(fig_foot)
		ci.draw_set_transform(f.round(), 0.0, Vector2(1.0, 0.22))
		for i in range(4):
			ci.draw_circle(Vector2.ZERO, 150.0 - i * 32.0, Color(1.0, 0.6, 0.3, 0.07 * fig_k), true, -1.0, false)
		ci.draw_set_transform(Vector2.ZERO)
	if dark_eyes > 0.0:
		var k := dark_eyes
		for e in EYES[dark_eye_frame]:
			var at := scr(home + Vector2(e) * UNIT).round()
			# 闇の中の目: 赤いにじみ・横に細く伸びる光・明るい芯
			for i in range(4):
				ci.draw_circle(at, 26.0 - i * 6.0, Color(RED, 0.05 * k), true, -1.0, false)
			ci.draw_rect(Rect2(at + Vector2(-38, -1), Vector2(76, 2)), Color(RED, 0.22 * k))
			ci.draw_rect(Rect2(at + Vector2(-16, -1), Vector2(32, 2)), Color(1.0, 0.35, 0.3, 0.45 * k))
			glow(ci, at, k, RED)
			ci.draw_rect(Rect2(at + Vector2(-2, -1), Vector2(4, 2)), Color(1.0, 0.75, 0.7, minf(1.0, k)))
	if hammer_k > 0.0:
		glint(ci, scr(home + HAMMER * UNIT), hammer_k)

# --- 振付 -------------------------------------------------------------------

func act(t: float, dt: float) -> void:
	home = p.boss_foot()
	_flow(t)
	glass.advance(dt)

func _flow(t: float) -> void:
	open_from_list(t)
	fade_in(t, 0.36, 0.10)
	var brk: float = T["break"]
	bars(t, brk + 0.15)
	p.se(float(T.track), "enc:gent_intro_v2", 0.0, float(T.track))
	# 砕けるまで: 戦場の絵は描かない（ガラスの下）。砕けた後は暗がりから明るさが戻る
	var lift := smoothstep(brk, brk + 0.9, t)
	dark_bg = 0.85 * (1.0 - lift) + 0.18 * lift
	ally_tint(Color(0.5, 0.5, 0.58).lerp(Color.WHITE, lift))
	# 闇の中では紳士を映さない（目も光らない）
	dark_eyes = 0.0
	# --- 三発 ---
	fig_k = 0.0
	glass.lit = 0.0
	for s in SHOTS:
		var at: float = T[s[0]]
		var hole: Vector2 = s[2]
		p.at(at, str(s[0]), func():
			glass.crack(hole, float(s[3]), int(s[4]), 0.05)
			glass.chip_burst(hole, 16, 420.0)
			p.camera.shake(5, 0.22))
		_glass_lit(t, at)
	# --- 間: 撃鉄を起こす音だけ（音の中） ---
	hammer_k = 0.0
	# --- 最後の一発: 真ん中にひびが画面じゅうへ走り、止まり、砕ける ---
	var fin: float = T.final
	p.at(fin, "final", func():
		glass.crack_final(CENTER, 0.12)
		glass.chip_burst(CENTER, 34, 640.0)
		p.camera.shake(8, 0.3))
	_glass_lit(t, fin)
	p.at(brk, "break", func():
		glass.shatter(CENTER, 0.22)
		p.camera.shake(12, 0.55))
	# --- 砕けた向こうの紳士: 構えたまま（銃口から煙）→ 銃を下ろす → 帽子に手 → 一礼 → 顔を上げる ---
	gf = ""
	if t >= brk:
		gf = _pose_after(t)
	eye = 0.0
	if t >= brk and t < float(T.lower):
		eye = 0.9
	p.at(brk + 0.08, "brace", func(): allies_brace(true, 4.0))
	p.at(float(T.end) - 0.55, "relax", func(): allies_brace(false))
	title_card(t, brk + 0.45, Color(1.0, 0.35, 0.4))

## 弾が当たった瞬間から0.2秒、ひびが光る（闇の中では紳士の姿・銃口の光は描かない）。
func _glass_lit(t: float, at: float) -> void:
	if t < at or t >= at + 0.2:
		return
	glass.lit = maxf(glass.lit, pow(1.0 - (t - at) / 0.2, 1.4))

func _pose_after(t: float) -> String:
	var lower: float = T.lower
	var hat: float = T.hat
	var bow: float = T.bow
	var up: float = T.up
	if t < lower:
		return AIM
	if t < hat:
		return "normal_draw_fire_05" if t < lower + 0.1 else "hat_reach_00"
	if t < bow:
		return "hat_reach_00" if t < hat + 0.2 else "hat_reach_15"
	if t < bow + 0.45:
		return ["hat_reach_15", "bow_down_04", "bow_down_08", "bow_down_15"][clampi(int((t - bow) / 0.45 * 4.0), 0, 3)]
	if t < up:
		return "bow_down_15"
	if t < up + 0.45:
		return ["bow_down_08", "bow_up_08", "hat_reach_15", "hat_reach_00"][clampi(int((t - up) / 0.45 * 4.0), 0, 3)]
	return "hat_reach_00"

# --- エフェクト（論理ドット） --------------------------------------------------

const FOG7 := ["#121726", "#1a2135", "#262f49", "#374362", "#50607f", "#70829f", "#9aabc2"]
const GLASS3 := [Color(0.10, 0.13, 0.20), Color(0.32, 0.42, 0.58), Color(0.86, 0.94, 1.0)]
const MOON_COL := Color(0.58, 0.70, 1.0)
const LAMP_COL := Color(1.0, 0.58, 0.24)
const MOON := Vector2(393, 20)

func build(f: RBMHeroFxBase) -> void:
	f.parts["fog_b"] = f.mist_quad(f.back, FOG7, {"grain": Vector2(150, 20), "seed": 6.0, "cover": 0.50})
	f.parts["beam"] = f.live(f.pixel_batch(f.back))
	f.parts["pane_b"] = f.live(f.batch(f.back, false))
	f.parts["pane_f"] = f.live(f.batch(f.front, false))
	f.parts["smoke"] = f.live(f.pixel_batch(f.front, false))
	f.parts["fog_f"] = f.mist_quad(f.front, FOG7, {"grain": Vector2(130, 18), "seed": 11.0, "cover": 0.46})
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func step(f: RBMHeroFxBase, t: float) -> void:
	var brk: float = T["break"]
	var a := t - brk
	if a < 0.0:
		return
	var g := dot(home)
	var out := tail(t)
	var up := smoothstep(0.0, 0.9, a)
	# 月明かりと街灯
	f.beam(f.parts["beam"], MOON, g, 7.0, 30.0, Color(MOON_COL, 0.20 * smoothstep(0.35, 1.3, a) * out), t, 0.35, 2.0)
	f.motes(f.parts["beam"], Rect2(g.x - 26, 46, 52, g.y - 60), t, 14, 71, Color(MOON_COL, 0.5 * smoothstep(0.5, 1.4, a) * out))
	f.lamp(g, 34.0, 120.0, MOON_COL, 0.34 * up * out)
	f.lamp(Vector2(560, 232), 30.0, 90.0, LAMP_COL, 0.16 * up * out)
	# 霧: 砕けた風で外へ吹き払われ、ゆっくり戻って足元を這う
	var hole := 40.0 + 330.0 * ease_out(a / 0.75) - 300.0 * smoothstep(0.9, 2.7, a)
	var fog := 0.92 * smoothstep(0.0, 0.25, a) * out
	var opt := {"hole": Vector4(g.x - 40.0, g.y + 4.0, hole, 0.34), "lit": Vector3(0.05, 0.08, 0.15) * up, "lit_at": Vector3(g.x, g.y - 6.0, 130.0),
		"lit2": Vector3(0.05, 0.022, 0.006) * up, "lit2_at": Vector3(560.0, 226.0, 120.0)}
	f.show_mist(f.parts["fog_b"], Rect2(-10, 176, 660, 92), t, fog, opt)
	f.show_mist(f.parts["fog_f"], Rect2(-10, 232, 660, 96), t * 1.2 + 5.0, fog * 0.85, opt)
	gust(f, a, 0.55, 0.6)
	ally_glow(f, Color(0.75, 0.86, 1.0), 0.45 * exp(-5.0 * a))
	_falling_glass(f, g, a, out)
	_gun_smoke(f, t, a)

## 砕けたガラスが石畳へ落ちて跳ね、寝たまま月の光を返す（味方の上には落とさない）
func _falling_glass(f: RBMHeroFxBase, g: Vector2, a: float, out: float) -> void:
	for i in range(46):
		var to := Vector2(lerpf(238.0, 620.0, n1(i, 11)), 206.0 + 116.0 * n1(i, 12))
		if absf(to.x - g.x) < 20.0 and to.y > g.y - 10.0 and to.y < g.y + 12.0:
			to.x += 34.0 * (1.0 if n1(i, 13) < 0.5 else -1.0)
		var fall := 0.34 + 0.30 * n1(i, 14)
		var s := a - 0.05 - 0.42 * n1(i, 15)
		if s <= 0.0:
			continue
		var size_ := (3.0 + 5.0 * n1(i, 16)) * (0.75 + 0.45 * (to.y - 206.0) / 116.0)
		var from := to + Vector2((to.x - 320.0) * -0.35, -210.0 - 50.0 * n1(i, 17))
		var q := to
		var face := 0.24
		var rot := 6.28 * n1(i, 18)
		var hit := s - fall
		if hit < 0.0:
			var u := s / fall
			q = Vector2(lerpf(from.x, to.x, u), lerpf(from.y, to.y, u * u))
			rot += 7.0 * (n1(i, 19) - 0.5) * (fall - s) * 2.0
			face = cos(s * (12.0 + 10.0 * n1(i, 20)) + i)
		else:
			# 1回目は高く、2回目は低く跳ねて寝る
			var b1 := 0.20 + 0.10 * n1(i, 21)
			var side := 9.0 * (n1(i, 22) - 0.5)
			if hit < b1:
				q += Vector2(side * hit / b1, -14.0 * n1(i, 23) * 4.0 * (hit / b1) * (1.0 - hit / b1))
				face = cos(hit * 24.0 + i)
			elif hit < b1 * 1.7:
				var u2 := (hit - b1) / (b1 * 0.7)
				q += Vector2(side * (1.0 + 0.3 * u2), -4.0 * 4.0 * u2 * (1.0 - u2) * n1(i, 23))
				face = 0.4
			else:
				q += Vector2(side * 1.3, 0.0)
			var k := pow(maxf(0.0, 1.0 - hit / 0.22), 1.5)
			if k > 0.05:
				f.twinkle(f.parts["add"], to, 5.0 * k * (0.5 + n1(i, 24)), Color(0.82, 0.92, 1.0, k))
			elif i % 3 == 0:
				var w := pow(maxf(0.0, sin(hit * 2.1 + i * 2.3)), 26.0) * out
				f.twinkle(f.parts["add"], q, 4.0 * w, Color(0.80, 0.90, 1.0, w))
		f.pane(f.parts["pane_b"] if q.y < g.y else f.parts["pane_f"], q, size_, 31 + i, rot, face, GLASS3, 0.92 * out)

## 銃口から立つ細い煙: 出た所から順に上へ流れ、うねりながら幅が広がって消える（2本の筋がからむ）
func _gun_smoke(f: RBMHeroFxBase, t: float, a: float) -> void:
	var from: float = T.final
	var stop: float = float(T.lower) + 0.06
	var m := dot(_muzzle(home, AIM).p)
	var b: RBMHeroFxBatch = f.parts["smoke"]
	const N := 34
	const LIFE := 1.55
	for strand in range(2):
		var prev := Vector2.ZERO
		var pw := 0.0
		var pa := 0.0
		var has := false
		for j in range(N + 1):
			var age_ := LIFE * float(j) / N
			var te := t - age_
			if te < from or te > stop:
				has = false
				continue
			var u := age_ / LIFE
			var swing := (1.4 + 7.0 * u) * minf(1.0, age_ * 3.0)
			var x := sin(age_ * 6.4 - te * 2.6 + strand * 1.9) * swing + sin(age_ * 13.0 + te * 4.1 + strand * 3.0) * swing * 0.28 - 6.0 * u
			var q := m + Vector2(x, -56.0 * age_ * (1.0 - 0.26 * age_ / LIFE))
			var w := (0.9 + 4.6 * u) * (1.0 if strand == 0 else 0.6)
			var al := (0.62 if strand == 0 else 0.46) * pow(1.0 - u, 1.25) * minf(1.0, age_ * 14.0 + 0.4)
			if has:
				var d := (q - prev)
				var n := Vector2(-d.y, d.x).normalized() if d.length() > 0.01 else Vector2.RIGHT
				var c0 := Color(0.80, 0.84, 0.92, pa)
				var c1 := Color(0.80, 0.84, 0.92, al)
				var e0 := Color(0.50, 0.55, 0.68, 0.0)
				b.quad(prev - n * pw, q - n * w, q, prev, e0, e0, c1, c0)
				b.quad(prev, q, q + n * w, prev + n * pw, c0, c1, e0, e0)
			prev = q
			pw = w
			pa = al
			has = true
	# 熱の残る銃口
	var hot := pow(maxf(0.0, 1.0 - (t - from) / 1.1), 1.4)
	if hot > 0.02 and a >= 0.0:
		RBMHeroRooftop.glow(f.parts["add"], m, 5.0, Color(1.0, 0.45, 0.16, 0.8 * hot))
		f.parts["add"].dot_px(m, 1.0, Color(1.0, 0.82, 0.55, hot))
