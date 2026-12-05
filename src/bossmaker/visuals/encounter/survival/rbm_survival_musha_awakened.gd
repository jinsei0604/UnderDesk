extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_awakened_base.gd"
## 覚醒後の耐久勝利（2026-12-04 → 2026-12-05 第4版 → 2026-12-05 採用。試作は prototypes/survival_exit_2026-12-03/scripts_awakened/）: 機械武者（覚醒後の墨の姿）の耐久勝利・覚醒後「墨に還る」。表示専用。
## 第3版（覚醒前の「動力切れ」と同じ運び）に、2026-12-05 ユーザー「機械武者が死んだ瞬間に墨のように体が消えていくようにして、
## 吹き出しもその体の崩壊が始まってからにしよう」を足し、さらに同日「朽ちぬは身にあらず が出てから体を崩壊させてほしい」で順番を入れ替えた。
## 体ががくがくと引っかかるように震える → 刀に体重を預ける（金属音・切っ先から土ぼこり）
## → 体じゅうに放電（芯が白、まわりが深紅）が走り、関節から火花。単眼と、体にまとう墨（ステージの墨の層）が
## 電気の切れかけた灯りのように一緒に明滅する（だんだん消えている時間が長くなる）。墨が体からしたたり落ちる。駆動音が段々と下がる
## → 電源が落ちて死ぬ: 単眼が明滅して消え、まとう墨が消え、色が抜けて 2px 沈む。戦場の暗さが戻る
## → 立ったまま吹き出しが開き、1行目「朽ちぬは身にあらず」が出る
## → 1行目が出終わってから、笠の上から墨が体に染みて黒くなり、その少し後ろから墨が垂れ落ちるように体が消えていく
## （消える縁から墨のしずくが落ち、細い墨の煙が立つ。足元の墨溜まりへ流れ込んで広がる）。2行目「ただ君への想いなり」は崩れる間に出る
## → 吹き出しは体が消え終わるまで残る → 吹き出しが消えても、地面の墨溜まりはそのまま残る（2026-12-05 ユーザー「地面に墨が残った状態のままにしよう」）。
## 絵: 本番の覚醒後の待機のコマ（rbm_musha_frames.gd の a3＝刀を地に突いた立ち姿）だけ。頭は動かさない。
## 溶ける絵は試作のシェーダー shaders/musha_ink_melt.gdshader（形はそのまま、色と消え方だけ）。

const SOUNDS := ["enc:musha_stance", "enc:musha_drop_hit", "enc:musha_eye", "game:lightning_impact_light", "enc:musha_drone",
	"game:wind_end", "enc:musha_ink_burst", "enc:musha_drop_fall", "game:ui_cursor"]
const Frames = preload("res://src/bossmaker/visuals/rbm_musha_frames.gd")
const MELT_SHADER = preload("res://src/bossmaker/visuals/encounter/survival/shaders/rbm_survival_musha_ink_melt.gdshader")
const FRAMES := ["a3"]
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）（覚醒後の素材 ID では FRAMES からコマの絵を引けないので、コマの絵も書く）
const VFX_PATHS := ["res://assets_bossmaker/battle/musha_frames/a3.png", "res://src/bossmaker/visuals/encounter/survival/shaders/rbm_survival_musha_ink_melt.gdshader"]
const LEAN := 0.4
const CRACKLE := 0.6
## 電源が落ちて死ぬ
const OFF := 2.05
## 吹き出し（死んだ後、立ったまま出す）
const SAY := OFF + 0.45
## 墨が染み始める・消え始める（吹き出しの1行目「朽ちぬは身にあらず」が出終わってから。setup で決める）・消える長さ
var STAIN := 4.0
var MELT := 4.35
const MELT_LEN := 2.6
const INK_COL := Color(0.06, 0.05, 0.06)
const ARC_GLOW := Color(0.95, 0.15, 0.2)
const EYE_RED := Color(1.0, 0.1, 0.1)
## 溶ける時の体の上端・下端（足元からの相対。笠のてっぺん〜足の裏）と左右（a3 の体は足元より左寄り）
const BODY_TOP := -190.0
const BODY_BOTTOM := 2.0
const BODY_X := Vector2(-62, 10)
## 放電の時刻と場所（足元からの相対）
const ARCS := [[0.62, Vector2(-40, -122), Vector2(-6, -90)], [0.78, Vector2(-4, -64), Vector2(-28, -30)], [0.94, Vector2(-46, -96), Vector2(-12, -132)],
	[1.08, Vector2(-30, -70), Vector2(-50, -40)], [1.24, Vector2(-2, -112), Vector2(-36, -80)], [1.4, Vector2(-18, -50), Vector2(4, -20)],
	[1.56, Vector2(-38, -134), Vector2(-14, -104)], [1.72, Vector2(-52, -66), Vector2(-26, -96)], [1.88, Vector2(-8, -88), Vector2(-30, -58)]]
## 駆動音が下がっていく（時刻・高さ・長さ）
const DRONE := [[0.55, 0.8, 0.5], [1.0, 0.68, 0.5], [1.45, 0.57, 0.5], [1.85, 0.47, 0.4]]
## 墨がしたたり落ちる所（足元からの相対）
const DRIPS := [Vector2(-60, -96), Vector2(-8, -120), Vector2(-40, -60), Vector2(10, -84), Vector2(-26, -140), Vector2(-50, -30)]
var fr := "a3"
var eye := 1.0
var _ink := 1.0
var _stain := 0.0
var _melt := 0.0
var _end := 8.0
var _body: Node2D

class InkBody extends Node2D:
	var draw_fn: Callable
	func _draw() -> void:
		if draw_fn.is_valid():
			draw_fn.call(self)

func duration() -> float:
	return _end

func setup() -> void:
	super.setup()
	say("朽ちぬは身にあらず\nただ君への想いなり", SAY, ARC_GLOW, 13.0, -1.0, 0.7)
	# 2026-12-05 ユーザー「朽ちぬは身にあらず が出てから体を崩壊させてほしい」→ 1行目が出終わってから墨が染み始める（英語でも1行目）
	# 1行目の後に間をおき、その間に崩れ始める。2行目は崩れていく間に出る
	line_break_pause = 0.75
	var ts := _times()
	var nl := line_text.find("\n")
	var first_done := (line_t0 + float(ts[nl - 1]) + 1.0 / line_cps) if nl > 0 else line_typed()
	STAIN = first_done + 0.1
	MELT = STAIN + 0.35
	# 吹き出しは体が消え終わるまで残す（読む時間より短くはしない）
	var hold := line_close() - line_typed()
	line_hold = maxf(hold, MELT + MELT_LEN * 0.92 + 0.3 - line_typed())
	_end = maxf(line_end(), MELT + MELT_LEN) + 0.9
	_body = InkBody.new()
	_body.name = "SurvivalMushaInk"
	_body.z_index = 1
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = MELT_SHADER
	_body.material = m
	_body.draw_fn = _draw_ink_body
	p.stage.add_child(_body)
	p.stage.move_child(_body, p.boss_dissolve.get_index() + 1)

func impact_pose() -> void:
	(p.stage.get("_visuals")["boss"] as Control).visible = false
	bs = {"foot": home()}

## 消える縁の高さ（ステージの y）
func _melt_y(h: Vector2) -> float:
	var k := clampf(_melt * 1.3 - 0.15, 0.0, 1.0)
	return h.y + lerpf(BODY_TOP, BODY_BOTTOM, k)

func advance(t: float, dt: float) -> void:
	age = t
	var h := home()
	# 引っかかる震え → 刀に体重を預ける（2px 沈む）→ 死んだ時にもう 2px
	if t < LEAN:
		bs.foot = h + Vector2(2.0 if int(t / 0.07) % 2 == 0 else 0.0, 0)
	elif t < OFF:
		bs.foot = h + Vector2(0, 2)
	else:
		bs.foot = h + Vector2(0, 4)
	p.at(0.02, "stall", func(): p.sfx.play("enc:musha_stance", -10.0, 0.0, -1.0, 0.7))
	p.at(LEAN, "lean", func():
		p.sfx.play("enc:musha_drop_hit", -5.0, 0.0, -1.0, 0.8)
		p.camera.shake(1, 0.15)
		var b := Frames.blade(Frames.state(fr, h))
		var tip: Vector2 = b[1] if b.size() == 2 else h + Vector2(-60, 0)
		p.fx_back.puff(tip, 6, 30, Color(0.5, 0.45, 0.4, 0.6), 0.5, 0.4))
	for k in range(DRONE.size()):
		var d: Array = DRONE[k]
		p.at(float(d[0]), "drone%d" % k, func(): p.sfx.play("enc:musha_drone", -9.0 - k, 0.0, float(d[2]), float(d[1])))
	for k in range(ARCS.size()):
		var ev: Array = ARCS[k]
		p.at(float(ev[0]), "arc%d" % k, func():
			var o: Vector2 = h + Vector2(ev[1])
			p.fx.sparks(o, 10, Color(1, 0.95, 0.9), ARC_GLOW, -PI * 0.5, PI * 1.4, 0.7)
			p.sfx.play("game:lightning_impact_light", -13.0 - (k % 3) * 2, 0.0, 0.18, 1.3 + 0.05 * k))
	# 墨がしたたり落ちる（放電のたびに増える）
	if t > CRACKLE and t < OFF + 0.3 and int(t * 6.0) != int((t - dt) * 6.0):
		var i := int(t * 6.0)
		var o: Vector2 = h + Vector2(DRIPS[i % DRIPS.size()])
		p.fx.drops(o, 2 + int(3.0 * smoothstep(CRACKLE, OFF, t)), Color(INK_COL, 0.95), 0.25, h.y + 2, 0.1)
	# 電源が落ちて死ぬ
	p.at(OFF, "off", func():
		p.sfx.play("enc:musha_drone", -12.0, 0.0, 0.7, 0.36)
		p.sfx.play("enc:musha_eye", -9.0, 0.0, -1.0, 0.5)
		p.sfx.play("game:wind_end", -10.0, 0.0, -1.0, 0.55)
		p.camera.shake(1, 0.12))
	# 墨に還る: 染みる → 垂れ落ちるように消える → 消え終わる
	p.at(STAIN, "stain", func(): p.sfx.play("enc:musha_ink_burst", -15.0, 0.0, -1.0, 0.55))
	p.at(MELT, "melt", func(): p.sfx.play("enc:musha_drop_fall", -12.0, 0.0, -1.0, 0.7))
	p.at(MELT + MELT_LEN * 0.92, "melted", func(): p.sfx.play("enc:musha_drop_hit", -14.0, 0.0, -1.0, 0.6))
	_stain = ease_out((t - STAIN) / 0.9) if t > STAIN else 0.0
	_melt = clampf((t - MELT) / MELT_LEN, 0.0, 1.0) if t > MELT else 0.0
	if _melt > 0.0 and _melt < 0.97:
		var y := _melt_y(h)
		# 消える縁から墨のしずくが落ち、細い墨の煙が立つ
		if int(t * 12.0) != int((t - dt) * 12.0):
			var i := int(t * 12.0)
			var x := lerpf(BODY_X.x, BODY_X.y, n1(i, 21))
			p.fx.drops(Vector2(h.x + x, y + 4.0), 1 + i % 2, Color(INK_COL, 0.95), 0.18, h.y + 2, 0.05)
		if int(t * 7.0) != int((t - dt) * 7.0):
			var j := int(t * 7.0)
			var x2 := lerpf(BODY_X.x, BODY_X.y, n1(j, 23))
			p.fx.wisps(Vector2(h.x + x2, y), 1, Color(0.07, 0.06, 0.08, 0.55), 8.0, 26.0, 0.9)
	talk(t)
	# 単眼とまとう墨: いつも灯る → 一緒に明滅（だんだん消えている時間が長い）→ 死ぬ時に単眼が明滅して消える
	if t < CRACKLE:
		eye = 1.0
		_ink = 1.0
	elif t < OFF:
		var q := (t - CRACKLE) / (OFF - CRACKLE)
		var on := n1(int(t * 16.0), 5) > 0.3 + 0.55 * q
		eye = 1.4 if on else 0.0
		_ink = (1.0 - 0.35 * q) if on else 0.05
	elif t < OFF + 0.3:
		eye = 0.6 * flicker(t, smoothstep(OFF, OFF + 0.3, t), 11)
		_ink = 0.0
	else:
		eye = 0.0
		_ink = 0.0
	# 足元の墨溜まり: 明滅はさせず、だんだん小さくなる → 体が溶けて流れ込むと広がる → そのまま地面に残る
	var pool := 1.0 - 0.45 * smoothstep(CRACKLE, OFF, t)
	pool = lerpf(pool, 1.0, smoothstep(MELT, MELT + MELT_LEN, t))
	_drive_ink(dt, _ink, pool)
	# 戦場全体の変質（暗さ）は明滅させない（画面全体の点滅を避ける）。死んだら 0.6 秒で戻る
	if awake and is_instance_valid(aura) and "power_override" in aura:
		aura.power_override = 1.0 - smoothstep(OFF, OFF + 0.6, t)
	# 死んで色が抜け、暗くなる
	var off := smoothstep(OFF, OFF + 0.45, t)
	drain = 0.7 * off
	dim = 0.5 * off
	apply_drain()
	line_tip = h + Vector2(-28, -192)
	_update_ink_body(h)

func _update_ink_body(h: Vector2) -> void:
	if not is_instance_valid(_body):
		return
	var g := _body.get_global_transform()
	var m := _body.material as ShaderMaterial
	m.set_shader_parameter("top_y", (g * Vector2(h.x, h.y + BODY_TOP)).y)
	m.set_shader_parameter("foot_y", (g * Vector2(h.x, h.y + BODY_BOTTOM)).y)
	m.set_shader_parameter("stain", _stain)
	m.set_shader_parameter("melt", _melt)
	m.set_shader_parameter("desat", clampf(drain, 0.0, 1.0))
	_body.queue_redraw()

## 墨が染み始めたら、体は溶ける層（_body）だけで描く
func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	if age >= STAIN:
		return
	var s := Frames.state(fr, Vector2(bs.foot))
	s.eye = false
	Frames.draw(ci, s, mod)

func _draw_ink_body(ci: CanvasItem) -> void:
	if bs.is_empty() or age < STAIN or _melt >= 1.0:
		return
	var s := Frames.state(fr, Vector2(bs.foot))
	s.eye = false
	Frames.draw(ci, s, body_col())

func draw_top(ci: CanvasItem) -> void:
	if bs.is_empty():
		return
	var h := home()
	# 放電（白い芯・深紅のまわり。それぞれ0.12秒）
	for k in range(ARCS.size()):
		var ev: Array = ARCS[k]
		var a := age - float(ev[0])
		if a < 0.0 or a > 0.12:
			continue
		var f := 1.0 - a / 0.12
		var from: Vector2 = h + Vector2(ev[1])
		var to: Vector2 = h + Vector2(ev[2])
		var prev := from
		var frame := int(age * 30.0)
		for i in range(1, 7):
			var u := float(i) / 6.0
			var nx := from.lerp(to, u) + (Vector2(n1(i + k * 7, frame), n1(i + k * 5, frame + 1)) - Vector2(0.5, 0.5)) * 14.0 * (1.0 if i < 6 else 0.0)
			ci.draw_line(prev.snapped(Vector2(2, 2)), nx.snapped(Vector2(2, 2)), Color(ARC_GLOW, 0.4 * f), 6.0)
			ci.draw_line(prev.snapped(Vector2(2, 2)), nx.snapped(Vector2(2, 2)), Color(1, 0.95, 0.92, 0.95 * f), 2.0)
			prev = nx
	# 単眼（覚醒後の赤い線。明るさ eye）
	var s := Frames.state(fr, Vector2(bs.foot))
	if not Frames.has_point(s, "eye") or eye <= 0.01:
		return
	var e := Frames.point(s, "eye").round()
	ci.draw_rect(Rect2(e - Vector2(10, 3), Vector2(20, 6)), Color(EYE_RED, 0.18 * eye))
	ci.draw_rect(Rect2(e - Vector2(4, 1), Vector2(8, 2)), Color(1.0, 0.25 * eye, 0.2 * eye, minf(1.0, eye)))

## 武者の墨の層（ステージの _musha_ink）の強さを退場が動かす。
## 墨の層は表示用のシェーダーが透明度（modulate）を使わないので、層そのものの強さ（em_aura・em_sheath・em_pool）を決める。
## 層は毎コマ自分で強さを 1 に戻すので、退場の間は層の _process を止め、退場の advance から1コマずつ進める。
var _ink_dir: Node = null

func _drive_ink(dt: float, body_k: float, pool_k: float) -> void:
	if _ink_dir == null:
		var ink = p.stage.get("_musha_ink")
		if not is_instance_valid(ink):
			return
		_ink_dir = ink
		_ink_dir.set_process(false)
	if not is_instance_valid(_ink_dir):
		return
	_ink_dir._process(dt)
	_ink_dir.em_aura = clampf(body_k, 0.0, 1.0)
	_ink_dir.em_sheath = clampf(body_k, 0.0, 1.0)
	_ink_dir.em_pool = clampf(pool_k, 0.0, 1.0)
	_ink_dir._update_pool()

func _cleanup() -> void:
	super._cleanup()
	if is_instance_valid(_body):
		_body.queue_free()
	if is_instance_valid(_ink_dir):
		_ink_dir.set_process(true)
	_ink_dir = null
	if is_instance_valid(aura) and "power_override" in aura:
		aura.power_override = -1.0
