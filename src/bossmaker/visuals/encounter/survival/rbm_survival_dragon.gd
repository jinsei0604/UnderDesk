extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 翠鱗の竜（覚醒後は黒竜）の耐久勝利「天へ飛び去る」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 天を仰いで咆哮（声の輪）→ 身を低く沈める → 翼をひと打ちして、一気に空へ（単体攻撃の飛び立ちと同じく、途中で止まらない）
## 2026-12-04 ユーザー「途中で飛ぶ動作を表すのではなく、単体攻撃のように一気に空に」
## → しばらくして巨大な影が戦場の上を横切り、風が吹き抜ける → 遠くでもう一度だけ鳴き声。
## 覚醒後は、飛び立つまで赤黒いオーラを残し、咆哮と飛び立ちに黒い稲妻が走る。
## ポーズ: 4=天を仰いで咆哮 10=身を沈める 9=翼を広げて飛ぶ

const SOUNDS := ["enc:dragon_roar", "enc:dragon_wing", "enc:dragon_wind", "enc:dragon_cry", "enc:dragon_land"]
const ROAR := 0.12
const CROUCH := 0.92
const LAUNCH := 1.14
const SOAR := 1.14
const SHADOW := 1.75
var _lift := 0.0
var _ghosts: Array = []

func duration() -> float:
	return 2.85

func setup() -> void:
	super.setup()
	keep_aura()

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	var dust := Color(0.6, 0.55, 0.45, 0.7) if not awake else Color(0.4, 0.3, 0.32, 0.75)
	p.at(ROAR, "roar", func():
		p.sfx.play("enc:dragon_roar", -2.0)
		p.camera.shake(3, 0.5)
		var m := _mouth(4)
		p.fx.shock(m, 10, 140, 0.55, Color(1, 1, 1, 0.5) if not awake else Color(1.0, 0.3, 0.3, 0.55), 4.0, 0.8)
		p.fx.shock(m, 10, 100, 0.45, Color(1, 1, 1, 0.35) if not awake else Color(0.6, 0.1, 0.15, 0.5), 3.0, 0.8))
	p.at(ROAR + 0.22, "roar2", func():
		p.fx.shock(_mouth(4), 10, 170, 0.6, Color(1, 1, 1, 0.3) if not awake else Color(1.0, 0.25, 0.25, 0.4), 3.0, 0.8))
	p.at(CROUCH, "crouch", func(): p.sfx.play("enc:dragon_land", -12.0, 0.0, 0.3))
	p.at(LAUNCH, "launch", func():
		p.sfx.play("enc:dragon_wing", 0.0)
		p.sfx.play("enc:dragon_wind", -4.0)
		p.camera.shake(4, 0.35)
		p.fx_back.puff(h + Vector2(-90, 0), 14, 110, dust, 1.5, 0.5, 1.3)
		p.fx_back.puff(h + Vector2(90, 0), 14, 110, dust, 1.5, 0.5, 1.3)
		p.fx.rocks(h + Vector2(0, -10), 12, Color(0.45, 0.4, 0.32), 0.9, 0.9, h.y + 6)
		p.fx.speed_lines(Rect2(h.x - 260, h.y - 300, 520, 300), 14, Vector2(0, -1), Color(1, 1, 1, 0.35), 0.3))
	p.at(SHADOW + 0.1, "wing2", func():
		p.sfx.play("enc:dragon_wing", -6.0)
		p.fx.speed_lines(Rect2(-40, 300, 1360, 260), 18, Vector2(-1, 0.05), Color(1, 1, 1, 0.3), 0.4))
	p.at(2.45, "cry", func(): p.sfx.play("enc:dragon_cry", -15.0))
	if awake:
		fade_aura(1.0 - smoothstep(SOAR, SOAR + 0.2, t))
	if t < ROAR:
		bs.pose = 0
		bs.foot = h
	elif t < CROUCH:
		bs.pose = 4
		bs.foot = h
	elif t < LAUNCH:
		bs.pose = 10
		bs.foot = h + Vector2(0, 2)
	else:
		bs.pose = 9
		var x := t - SOAR
		var y0 := h.y
		bs.foot = Vector2(h.x + 60.0 * x, y0 - 900.0 * x - 4200.0 * x * x).round()
		_ghosts = []
		for g in [0.025, 0.05, 0.075]:
			var xg := maxf(0.0, x - g)
			_ghosts.append(Vector2(h.x + 60.0 * xg, y0 - 900.0 * xg - 4200.0 * xg * xg).round())
		if bs.foot.y < -80.0:
			gone = true

func _mouth(pose: int) -> Vector2:
	var r := Sprites.pose_rect(asset, pose, home())
	return r.position + Vector2(r.size.x * 0.16, r.size.y * 0.08)

func _draw_body(ci: CanvasItem) -> void:
	# 飛び去った後、戦場を横切る巨大な影
	var a := age - SHADOW
	if a > 0.0 and a < 0.9:
		var cx := lerpf(1500.0, -300.0, a / 0.9)
		var k := sin(PI * a / 0.9)
		for i in range(4):
			var rx := 300.0 - 55.0 * i
			var ry := 46.0 - 8.0 * i
			var pts := PackedVector2Array()
			for s in range(28):
				var ang := TAU * s / 28.0
				pts.append(Vector2(cx + cos(ang) * rx + 60.0 * cos(ang) * absf(sin(ang)), 470.0 + sin(ang) * ry).snapped(Vector2(2, 2)))
			ci.draw_colored_polygon(pts, Color(0.02, 0.03, 0.05, 0.16 * k))
	if bs.is_empty() or gone:
		return
	for i in range(_ghosts.size()):
		var g: Vector2 = _ghosts[i]
		var save: Vector2 = bs.foot
		bs.foot = g
		draw_sprite(ci, Color(1, 1, 1, 0.28 - 0.12 * i))
		bs.foot = save
	draw_sprite(ci, Color.WHITE)

## 覚醒後: 咆哮と飛び立ちに黒い稲妻（赤い縁）。
func draw_top(ci: CanvasItem) -> void:
	if not awake:
		return
	for ev in [[ROAR, 0.35, 4], [LAUNCH, 0.3, 9]]:
		var a := age - float(ev[0])
		if a < 0.0 or a > float(ev[1]):
			continue
		var r := Sprites.pose_rect(asset, int(ev[2]), home())
		var c := r.get_center()
		var f := 1.0 - a / float(ev[1])
		var frame := int(a * 30.0)
		for b in range(5):
			var ang := TAU * n1(b, frame)
			var len := 90.0 + 90.0 * n1(b, frame + 3)
			var prev := c + Vector2(cos(ang), sin(ang)) * 30.0
			for s in range(6):
				var nxt := prev + Vector2(cos(ang), sin(ang)) * (len / 6.0) + Vector2(n1(b * 7 + s, frame) - 0.5, n1(b * 5 + s, frame + 1) - 0.5) * 26.0
				ci.draw_line(prev.snapped(Vector2(2, 2)), nxt.snapped(Vector2(2, 2)), Color(0.9, 0.15, 0.2, 0.7 * f), 6.0)
				ci.draw_line(prev.snapped(Vector2(2, 2)), nxt.snapped(Vector2(2, 2)), Color(0.03, 0.0, 0.03, 0.95 * f), 2.0)
				prev = nxt
