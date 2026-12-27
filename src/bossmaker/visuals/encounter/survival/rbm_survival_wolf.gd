extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 蒼牙の狼の耐久勝利「遠吠えを残して吹雪に消える」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 低くうなる → 天を仰いで長く遠吠え（声の輪が昇る）→ 振り返る → 雪を蹴って、目にも止まらない速さで右へ消える
## → 雪煙と蹴った跡だけが残る。雪は初めから終わりまで同じ向き・同じ速さで静かに降る（2026-12-04 ユーザーの指摘で、途中で向きを変えない）。撃破（鳴いてのけぞり、伏せて霊気になって昇る）とは逆に、自分の足で去る。
## ポーズ: 9=うなる 7=立つ 5=遠吠え 8・3=走る（集める・伸びる）

const SOUNDS := ["enc:wolf_growl", "enc:wolf_howl_short", "enc:wolf_run", "enc:wolf_skid", "game:wind_swing"]
const SNOW := Color(0.93, 0.97, 1.0)
const ICE := Color(0.62, 0.8, 1.0)
const HOWL := 0.42
const TURN := 1.42
const RUN := 1.56
const DASH := 0.12
var _ghosts: Array = []

func duration() -> float:
	return 2.4

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	p.at(0.0, "growl", func(): p.sfx.play("enc:wolf_growl", -4.0))
	p.at(HOWL, "howl", func():
		p.sfx.play("enc:wolf_howl_short", -1.0)  # 2026-12-27 本物の狼の声。口を閉じて走り去る時刻に合う、短い方
		p.camera.shake(1, 0.6))
	p.at(TURN - 0.02, "turn", func(): p.sfx.play("enc:wolf_skid", -12.0, 0.0, 0.25))
	p.at(RUN, "run", func():
		p.sfx.play("enc:wolf_run", -3.0, 0.0, 0.35)
		p.sfx.play("game:wind_swing", -10.0, 0.0, -1.0, 0.8))
	flip = false
	if t < 0.3:
		bs.pose = 9
		bs.foot = h
	elif t < HOWL:
		bs.pose = 7
		bs.foot = h
	elif t < 1.22:
		bs.pose = 5
		bs.foot = h
	elif t < TURN:
		bs.pose = 7
		bs.foot = h
	elif t < RUN:
		bs.pose = 8
		flip = true
		bs.foot = h + Vector2(-6, 0)
	else:
		# 一瞬で右へ（0.12秒で画面の外。伸びた姿＋残像）
		flip = true
		bs.pose = 3
		var q := clampf((t - RUN) / DASH, 0.0, 1.0)
		bs.foot = (h + Vector2(-6.0 + 900.0 * q * q, -2)).round()
		_ghosts = []
		for g in [0.02, 0.04, 0.06]:
			var qg := clampf((t - g - RUN) / DASH, 0.0, 1.0)
			_ghosts.append((h + Vector2(-6.0 + 900.0 * qg * qg, -2)).round())
		p.at(RUN, "kick", func():
			p.fx_back.puff(Vector2(h.x - 10, h.y), 12, 70, Color(SNOW, 0.8), 1.2, 0.6)
			p.fx.speed_lines(Rect2(h.x - 40, h.y - 150, 900, 140), 16, Vector2(1, 0), Color(1, 1, 1, 0.55), 0.22))
		if q >= 1.0:
			gone = true

func draw_top(ci: CanvasItem) -> void:
	var h := home()
	var D := 2.0
	# 遠吠えの声の輪（口から斜め上へ広がって薄れる）
	if age > HOWL and age < 1.5:
		var mouth := Sprites.pose_rect(asset, 5, h)
		var m := mouth.position + Vector2(mouth.size.x * 0.1, mouth.size.y * 0.06)
		for i in range(4):
			var a := age - HOWL - i * 0.16
			if a < 0.0 or a > 0.7:
				continue
			var r := 14.0 + 120.0 * a
			var f := (1.0 - a / 0.7)
			for s in range(26):
				var ang := -PI * 0.5 - 0.95 + 1.5 * float(s) / 25.0
				var q := (m + Vector2(cos(ang), sin(ang)) * r).snapped(Vector2(D, D))
				ci.draw_rect(Rect2(q, Vector2(D * 2, D)), Color(ICE, 0.55 * f))
	# 雪（初めから終わりまで、同じ向き・同じ速さで静かに降る）
	var dens := smoothstep(0.0, 0.3, age)
	if dens > 0.0:
		var wind := 60.0
		for i in range(240):
			if n1(i, 1) > dens:
				continue
			var sp := 0.6 + 0.8 * n1(i, 2)
			var x0 := -100.0 + 1480.0 * n1(i, 3)
			var y0 := -40.0 + 760.0 * n1(i, 4)
			var tt := age + 3.0 * n1(i, 5)
			var x := fposmod(x0 + wind * sp * tt, 1480.0) - 100.0
			var y := fposmod(y0 + 70.0 * sp * tt + 10.0 * sin(tt * 3.0 + i), 760.0) - 40.0
			var big := 2.0 if n1(i, 6) > 0.55 else 1.0
			ci.draw_rect(Rect2(Vector2(x, y).snapped(Vector2(D, D)), Vector2(D * big, D * big)), Color(SNOW, 0.7 + 0.3 * n1(i, 7)))

func _draw_body(ci: CanvasItem) -> void:
	var h := home()
	# 蹴った跡（雪の地面に残る）
	if age > RUN:
		var a := 1.0 - clampf((age - RUN - 0.6) / 1.2, 0.0, 1.0)
		for s in [-1.0, 1.0]:
			ci.draw_rect(Rect2(Vector2(h.x - 14.0 + s * 10.0, h.y - 2.0 + s * 2.0).snapped(Vector2(2, 2)), Vector2(18, 2)), Color(0.25, 0.32, 0.45, 0.5 * a))
	if gone or bs.is_empty():
		return
	var save: Vector2 = bs.foot
	for i in range(_ghosts.size()):
		bs.foot = _ghosts[i]
		draw_sprite(ci, Color(0.8, 0.9, 1.0, 0.35 - 0.1 * i))
	bs.foot = save
	draw_sprite(ci, Color.WHITE)
