extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_awakened_base.gd"
## 覚醒後の耐久勝利（2026-12-04 → 2026-12-05 採用。試作は prototypes/survival_exit_2026-12-03/scripts_awakened/）: 黒竜の耐久勝利・覚醒後「息吹が尽きる」。表示専用。
## 天を仰いで最後の息吹を溜める（口に赤い光・黒い稲妻が体を走る）→ 首を振り下ろして吐こうとするが、
## 出るのは黒い煙と火の粉だけ（息吹が出ない）→ 稲妻とオーラが途切れ途切れに消える → よろめいて、地響きとともに倒れ伏す
## → 色が抜け、鼻先から細い煙を吐きながら、肩で息をしたまま動かない。
## ポーズ: 0=立つ 4=天を仰ぐ 2=首を低く口を開く 10=倒れ伏す

const SOUNDS := ["enc:dragon_roar", "enc:dragon_burn", "game:fire_end", "enc:dragon_land", "enc:dragon_fall", "game:wind_end"]
const GATHER := 0.12
const BREATH := 0.85
const FAIL := 1.05
const STAGGER := 1.35
const FALL := 1.7
var _smoke_next := 0.0

func duration() -> float:
	return 3.3

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	p.at(GATHER, "gather", func():
		p.sfx.play("enc:dragon_roar", -6.0, 0.0, 0.75, 0.82)
		p.camera.shake(2, 0.3))
	p.at(BREATH, "breath", func():
		p.sfx.play("enc:dragon_burn", -8.0, 0.0, 0.5, 0.7)
		p.sfx.play("game:fire_end", -6.0, 0.0, -1.0, 0.7)
		var m := _mouth(2)
		p.fx.smoke(m + Vector2(-10, 0), 8, Color(0.12, 0.1, 0.11, 0.85), 10.0, 30.0)
		p.fx.sparks(m, 8, Color(1.0, 0.6, 0.4), Color(0.8, 0.15, 0.1), PI, 0.7, 0.35)
		p.fx.embers(m, 6, Color(1.0, 0.45, 0.3), 10.0, 30.0, 0.8))
	p.at(FAIL, "fail", func(): p.sfx.play("game:wind_end", -10.0, 0.0, -1.0, 0.6))
	p.at(FALL, "fall", func():
		p.sfx.play("enc:dragon_land", -2.0, 0.0, -1.0, 0.85)
		p.sfx.play("enc:dragon_fall", -8.0)
		p.camera.shake(5, 0.45)
		var dust := Color(0.42, 0.36, 0.34, 0.8)
		p.fx_back.puff(h + Vector2(-120, 0), 14, 120, dust, 1.2, 0.4, 1.3)
		p.fx_back.puff(h + Vector2(110, 0), 14, 120, dust, 1.2, 0.4, 1.3)
		p.fx.rocks(h + Vector2(-60, -6), 8, Color(0.4, 0.36, 0.3), 0.6, 0.8, h.y + 6))
	# 本体
	bs.foot = h
	sag_split = INF
	sag = 0.0
	if t < GATHER:
		bs.pose = 0
	elif t < BREATH:
		bs.pose = 4
	elif t < STAGGER:
		bs.pose = 2
	elif t < FALL:
		bs.pose = 2
		# よろめく（重く、左右に）
		var k := (t - STAGGER) / (FALL - STAGGER)
		bs.foot = h + Vector2(roundf(sin(k * PI * 2.0) * 3.0) * 2.0, 0)
	else:
		bs.pose = 10
		var r := Sprites.pose_rect(asset, 10, h)
		sag_split = r.position.y + r.size.y * 0.5
		sag = breath(t - FALL - 0.5, 1.3) if t > FALL + 0.5 else 0.0
		# 鼻先から細い煙
		if t > FALL + 0.4 and t >= _smoke_next:
			_smoke_next = t + 0.75
			p.fx.wisps(_mouth(10), 3, Color(0.35, 0.32, 0.34, 0.6), 4.0, 30.0, 0.8)
	# 力が抜ける
	flare = 0.0
	if t > GATHER and t < BREATH:
		flare = 0.16 * smoothstep(GATHER, BREATH, t) * (0.7 + 0.3 * sin(t * 40.0))
		flare_col = Color(0.85, 0.1, 0.12)
	sputter_aura(t, BREATH, FALL)
	drain = 0.55 * smoothstep(FAIL, FALL + 0.6, t)
	dim = 0.35 * smoothstep(FAIL, FALL + 0.6, t)
	apply_drain()

func _mouth(pose: int) -> Vector2:
	var r := Sprites.pose_rect(asset, pose, home())
	match pose:
		4:
			return r.position + Vector2(r.size.x * 0.16, r.size.y * 0.08)
		2:
			return r.position + Vector2(r.size.x * 0.04, r.size.y * 0.66)
		10:
			return r.position + Vector2(r.size.x * 0.04, r.size.y * 0.5)
	return r.position + Vector2(r.size.x * 0.1, r.size.y * 0.3)

func draw_top(ci: CanvasItem) -> void:
	# 口に溜まる赤い光（吐こうとした瞬間にしぼむ）
	if age > GATHER and age < BREATH + 0.18:
		var k := smoothstep(GATHER, BREATH, age) if age < BREATH else 1.0 - (age - BREATH) / 0.18
		var m := _mouth(4 if age < BREATH else 2)
		glow(ci, m, 26.0 * k, Color(0.9, 0.1, 0.1, 0.25 * k))
		glow(ci, m, 12.0 * k, Color(1.0, 0.55, 0.4, 0.55 * k))
		glow(ci, m, 5.0 * k, Color(1.0, 0.95, 0.85, 0.85 * k))
	# 黒い稲妻（溜める間は強く、途切れ途切れに消える）
	if age > GATHER and age < FALL:
		var q := smoothstep(BREATH, FALL, age)
		if flicker(age, q, 7) > 0.0:
			var r := Sprites.pose_rect(asset, int(bs.pose), home())
			var c := r.get_center()
			var frame := int(age * 24.0)
			for b in range(4):
				var ang := TAU * n1(b, frame)
				var len := (70.0 + 80.0 * n1(b, frame + 3)) * (1.0 - 0.6 * q)
				var prev := c + Vector2(cos(ang), sin(ang)) * 20.0
				for s in range(5):
					var nxt := prev + Vector2(cos(ang), sin(ang)) * (len / 5.0) + Vector2(n1(b * 7 + s, frame) - 0.5, n1(b * 5 + s, frame + 1) - 0.5) * 22.0
					ci.draw_line(prev.snapped(Vector2(2, 2)), nxt.snapped(Vector2(2, 2)), Color(0.9, 0.15, 0.2, 0.6 * (1.0 - q)), 6.0)
					ci.draw_line(prev.snapped(Vector2(2, 2)), nxt.snapped(Vector2(2, 2)), Color(0.03, 0.0, 0.03, 0.9 * (1.0 - q)), 2.0)
					prev = nxt
