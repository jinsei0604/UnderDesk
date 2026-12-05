extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 朽ちた機械武者・零式の耐久勝利「動力切れ」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 体ががくがくと引っかかるように震える → 刀を地に突いて杖のように体を支える（金属音）→ 体じゅうに青白い放電が走り、関節から火花、
## 単眼が不規則に明滅する → 駆動音が下がっていく → 単眼が消える
## → 体の色が抜けて暗くなり（電源が落ちた）、肩から細い煙が立ちのぼる。刀を杖にしたまま動かなくなって戦場に残る。
## 2026-12-04 ユーザー「充電切れを表したいから、刀を杖のように使って充電が切れた様子を表して」。
## 絵: 本番の武者のコマ（rbm_musha_frames.gd）。idle → p4（切っ先を地に突いて支える）のまま止まる。

const SOUNDS := ["enc:musha_stance", "enc:musha_drop_hit", "enc:musha_eye", "game:lightning_impact_light", "game:lightning_cast", "enc:musha_drone", "enc:golem_pebbles"]
const Frames = preload("res://src/bossmaker/visuals/rbm_musha_frames.gd")
## 使うコマ（事前読み込み。RBMIntroPlayer.frame_paths_of）
const FRAMES := ["idle", "p4"]
const EYE := Color(1.0, 0.12, 0.12)
const ARC := Color(0.7, 0.9, 1.0)
const LEAN := 0.4
const CRACKLE := 0.6
const OFF := 2.05
## 放電の時刻と場所（足元からの相対）
const ARCS := [[0.62, Vector2(-18, -118), Vector2(14, -86)], [0.8, Vector2(16, -64), Vector2(-6, -30)], [0.98, Vector2(-22, -92), Vector2(10, -128)],
	[1.12, Vector2(-8, -70), Vector2(-26, -40)], [1.3, Vector2(18, -110), Vector2(-14, -78)], [1.46, Vector2(4, -50), Vector2(22, -20)], [1.6, Vector2(-16, -128), Vector2(8, -100)]]
var fr := "idle"
var eye := 1.0
var dim := 0.0

func duration() -> float:
	return 3.1

func impact_pose() -> void:
	(p.stage.get("_visuals")["boss"] as Control).visible = false
	bs = {"foot": home()}

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	# 体の動き: 引っかかる震え → 刀を突いて支える → 電源が落ちる（頭は動かさない。2026-12-04 ユーザー「最後の頭の揺れはいらない」で引きつりと頭の垂れを削除）
	if t < LEAN:
		fr = "idle"
		bs.foot = h + Vector2(2.0 if int(t / 0.07) % 2 == 0 else 0.0, 0)
	elif t < OFF:
		fr = "p4"
		bs.foot = h
	else:
		# 頭は動かさない（p4 のまま）。電源が落ちた瞬間に体が 2px だけ沈む
		fr = "p4"
		bs.foot = h + Vector2(0, 2)
	p.at(0.02, "stall", func(): p.sfx.play("enc:musha_stance", -10.0, 0.0, -1.0, 0.7))
	p.at(LEAN, "lean", func():
		p.sfx.play("enc:musha_drop_hit", -5.0, 0.0, -1.0, 0.8)
		p.camera.shake(1, 0.15)
		var s := Frames.state("p4", h)
		var b := Frames.blade(s)
		var tip: Vector2 = b[1] if b.size() == 2 else h + Vector2(-30, 0)
		p.fx_back.puff(tip, 6, 30, Color(0.5, 0.45, 0.4, 0.6), 0.5, 0.4))
	p.at(CRACKLE - 0.05, "drone", func(): p.sfx.play("enc:musha_drone", -9.0, 0.0, 1.2, 0.75))
	for k in range(ARCS.size()):
		var ev: Array = ARCS[k]
		p.at(float(ev[0]), "arc%d" % k, func():
			var o: Vector2 = h + Vector2(ev[1])
			p.fx.sparks(o, 10, Color(1, 0.98, 0.85), Color(0.5, 0.8, 1.0), -PI * 0.5, PI * 1.4, 0.7)
			p.sfx.play("game:lightning_impact_light", -13.0 - (k % 3) * 2, 0.0, 0.18, 1.4 + 0.08 * k))
	p.at(OFF, "off", func():
		p.sfx.play("enc:musha_drone", -12.0, 0.0, 0.7, 0.4)
		p.sfx.play("enc:musha_eye", -9.0, 0.0, -1.0, 0.5)
		p.camera.shake(1, 0.12))
	for k in range(5):
		p.at(OFF + 0.2 + k * 0.18, "smoke%d" % k, func():
			var side := -1.0 if k % 2 == 0 else 1.0
			p.fx.wisps(h + Vector2(side * 16.0, -118), 2, Color(0.6, 0.6, 0.64, 0.55), 6.0, 34.0, 0.6))
	# 単眼: いつも光る → 明滅（だんだん暗い時間が長い）→ 消える
	if t < CRACKLE:
		eye = 1.0
	elif t < OFF:
		var q := (t - CRACKLE) / (OFF - CRACKLE)
		eye = 1.6 if n1(int(t * 16.0), 5) > 0.35 + 0.55 * q else 0.0
	else:
		eye = 0.0
	# 電源が落ちて色が抜ける
	dim = smoothstep(OFF, OFF + 0.45, t)

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	var s := Frames.state(fr, Vector2(bs.foot))
	var k := 1.0 - 0.45 * dim
	Frames.draw(ci, s, Color(mod.r * k, mod.g * k, mod.b * (k + 0.06 * dim), mod.a))

func draw_top(ci: CanvasItem) -> void:
	if bs.is_empty():
		return
	var h := home()
	var s := Frames.state(fr, Vector2(bs.foot))
	# 放電（青白いぎざぎざ。それぞれ0.12秒）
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
			ci.draw_line(prev.snapped(Vector2(2, 2)), nx.snapped(Vector2(2, 2)), Color(ARC, 0.35 * f), 6.0)
			ci.draw_line(prev.snapped(Vector2(2, 2)), nx.snapped(Vector2(2, 2)), Color(1, 1, 1, 0.95 * f), 2.0)
			prev = nx
	# 単眼
	if not Frames.has_point(s, "eye"):
		return
	var e := Frames.point(s, "eye").round()
	if eye <= 0.01:
		ci.draw_rect(Rect2(e - Vector2(4, 3), Vector2(8, 6)), Color(0.05, 0.04, 0.05, 1.0))
		return
	ci.draw_rect(Rect2(e - Vector2(12, 5), Vector2(24, 10)), Color(EYE, 0.14 * eye))
	ci.draw_rect(Rect2(e - Vector2(6, 2), Vector2(12, 4)), Color(EYE, 0.4 * eye))
	ci.draw_rect(Rect2(e - Vector2(2, 1), Vector2(4, 2)), Color(1.0, 0.7, 0.65, 1.0))
