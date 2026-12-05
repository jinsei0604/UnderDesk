extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_awakened_base.gd"
## 覚醒後の耐久勝利（2026-12-04 → 2026-12-05 第2版 → 2026-12-05 採用。試作は prototypes/survival_exit_2026-12-03/scripts_awakened/）: 鋼鉄のヒーロー（覚醒後の黒紅の姿）の耐久勝利・覚醒後「燃え尽きる」。表示専用。
## 両腕を広げて残りの黒紅の力をすべて燃やす（体が赤黒く光り、火の粉が噴き上がる）→ 炎がしぼんで途切れる
## → 低くよろめき、片膝をついて手を膝に置く（地面に響く音・鎧の継ぎ目から火花と蒸気）
## → 吹き出し「よく止めてくれた…／感謝する」（2026-12-05 ユーザーの指示。倒れ込んだ後）→ 吹き出しが消えると、鎧の赤い灯が一つずつ消えていく
## → 色の抜けた鎧のまま、肩で息をして動かない。
## 撃破（膝をつき、闇が爆ぜて青い光になって昇る）とは違い、爆ぜず・昇らず、その場で燃え尽きる。
## 絵: 本番の正式モーションのコマ（cels.png）。omega → release3（腕を広げる）→ step3（よろめく）→ bridge2（片膝・手を膝に）。

const SOUNDS := ["game:fire_cast", "game:lightning_cast", "game:fire_end", "game:neutral_impact_heavy", "enc:sparkle", "game:wind_end", "game:ui_cursor"]
const Motion = preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_motion.gd")
const VFX_PATHS := ["res://assets_bossmaker/battle/hero_boss/motion/cels.png"]
const BURN := 0.12
const GUTTER := 0.85
const STAGGER := 1.15
const KNEEL := 1.5
const SAY := 2.0
var LIGHTS := 1.9
const CRIMSON := Color(0.93, 0.15, 0.3)
var cel := "omega"
var _sheet: Texture2D
var _steam_next := 0.0

func duration() -> float:
	return LIGHTS + 1.3

func setup() -> void:
	super.setup()
	say("よく止めてくれた…\n感謝する", SAY, CRIMSON, 13.0, -1.0, 0.8)
	LIGHTS = line_end() + 0.1
	_sheet = load(Motion.SHEET_PATH) as Texture2D

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	bs.foot = h
	if t < BURN:
		cel = "omega"
	elif t < STAGGER:
		cel = "release3"
	elif t < KNEEL:
		cel = "step3"
	else:
		cel = "bridge2"
	p.at(BURN, "burn", func():
		p.sfx.play("game:fire_cast", -6.0, 0.0, -1.0, 0.8)
		p.sfx.play("game:lightning_cast", -10.0, 0.0, -1.0, 0.7)
		p.camera.shake(2, 0.4))
	p.at(GUTTER, "gutter", func(): p.sfx.play("game:fire_end", -6.0, 0.0, -1.0, 0.6))
	p.at(KNEEL, "kneel", func():
		p.sfx.play("game:neutral_impact_heavy", -6.0, 0.0, -1.0, 0.7)
		p.camera.shake(4, 0.3)
		p.fx_back.puff(h + Vector2(-50, 0), 10, 70, Color(0.5, 0.48, 0.5, 0.7), 0.8, 0.4, 1.1)
		p.fx_back.puff(h + Vector2(50, 0), 10, 70, Color(0.5, 0.48, 0.5, 0.7), 0.8, 0.4, 1.1)
		p.fx.sparks(h + Vector2(-10, -80), 8, Color(1.0, 0.9, 0.8), Color(1.0, 0.5, 0.3), -PI / 2, PI * 1.4, 0.45))
	p.at(KNEEL + 0.25, "spark2", func():
		p.sfx.play("enc:sparkle", -14.0, 0.0, -1.0, 0.6)
		p.fx.sparks(h + Vector2(20, -100), 5, Color(1.0, 0.9, 0.8), Color(1.0, 0.5, 0.3), -PI / 2, PI, 0.35))
	p.at(LIGHTS + 0.5, "last", func(): p.sfx.play("game:wind_end", -12.0, 0.0, -1.0, 0.6))
	# 燃やす → しぼむ
	flare_col = CRIMSON
	flare = 0.0
	if t > BURN and t < STAGGER:
		var up := smoothstep(BURN, BURN + 0.3, t)
		var down := smoothstep(GUTTER, STAGGER, t)
		flare = 0.16 * up * (1.0 - down) * (0.75 + 0.25 * sin(t * 36.0)) * (flicker(t, down * 0.8, 2) if t > GUTTER else 1.0)
	if t > BURN and t < GUTTER and int(t * 12.0) != int((t - _dt) * 12.0):
		p.fx.embers(h + Vector2(0, -70), 6, Color(1.0, 0.4, 0.4), 50.0, 130.0, 1.0)
		p.fx.embers(h + Vector2(0, -20), 3, Color(0.35, 0.05, 0.12), 50.0, 90.0, 0.8)
	# 鎧の継ぎ目から蒸気
	if t > KNEEL + 0.1 and t >= _steam_next:
		_steam_next = t + 0.45
		p.fx.wisps(h + Vector2(-24 + 48.0 * n1(int(t * 10.0), 1), -96), 2, Color(0.8, 0.8, 0.82, 0.4), 10.0, 40.0, 0.9)
	sputter_aura(t, GUTTER, KNEEL)
	drain = 0.25 * smoothstep(KNEEL, KNEEL + 0.8, t) + 0.25 * smoothstep(LIGHTS, LIGHTS + 0.9, t)
	dim = 0.15 * smoothstep(KNEEL, KNEEL + 0.8, t) + 0.15 * smoothstep(LIGHTS, LIGHTS + 0.9, t)
	apply_drain()
	sag = breath(t - KNEEL - 0.6, 1.2) if t > KNEEL + 0.6 else 0.0
	talk(t)
	line_tip = h + Vector2(-8, -142 + roundf(sag / 2.0) * 2.0)

## コマの中の赤い灯の画素（消える順番＝上から）。赤い灯が消えるのは片膝の bridge2 の時だけ。
## 戦闘中に画像を読み戻すと止まるので、前もって count_reds() で数えた値を使う（絵を描き直したら数え直す。テストが元の画像で比べる）。
const REDS := {"bridge2": [Vector2(10, 12), Vector2(7, 13), Vector2(7, 14), Vector2(17, 23), Vector2(20, 23), Vector2(21, 23)]}

func _red_pixels(name: String) -> Array:
	return REDS.get(name, [])

## コマの赤い灯の画素を数える（テスト・数え直し用。戦闘中には呼ばない）。img はコマの一覧の画像。
static func count_reds(img: Image, name: String) -> Array:
	var r := Motion.rect(name)
	var out: Array = []
	for y in range(int(r.position.y), int(r.end.y)):
		for x in range(int(r.position.x), int(r.end.x)):
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.r > 0.7 and c.g < 0.35 and c.b < 0.45:
				out.append(Vector2(x, y) - r.position)
	return out

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	var r := Motion.rect(cel)
	var size := r.size * 2.0
	var foot: Vector2 = Vector2(bs.foot).round()
	var o := foot - Vector2(size.x * 0.5, size.y)
	var dy := roundf(sag / 2.0) * 2.0
	if dy <= 0.0:
		ci.draw_texture_rect_region(_sheet, Rect2(o, size), r, mod)
	else:
		# 肩で息をする: 腰より上を下へ
		var split := size.y * 0.45
		ci.draw_texture_rect_region(_sheet, Rect2(o + Vector2(0, split), Vector2(size.x, size.y - split)), Rect2(r.position + Vector2(0, split / 2.0), Vector2(r.size.x, r.size.y - split / 2.0)), mod)
		ci.draw_texture_rect_region(_sheet, Rect2(o + Vector2(0, dy), Vector2(size.x, split)), Rect2(r.position, Vector2(r.size.x, split / 2.0)), mod)
	# 赤い灯が一つずつ消える
	if age > LIGHTS and mod.a > 0.5:
		var reds := _red_pixels(cel)
		var n := int(reds.size() * smoothstep(LIGHTS, LIGHTS + 0.9, age))
		for i in range(n):
			var q: Vector2 = reds[i] * 2.0 + o
			if reds[i].y * 2.0 < size.y * 0.45:
				q.y += dy
			ci.draw_rect(Rect2(q, Vector2(2, 2)), Color(0.1, 0.06, 0.08, 0.9))

func _draw_flat(ci: CanvasItem) -> void:
	if bs.is_empty() or flare <= 0.003:
		return
	p.shader(p.boss_flat, "flat_color", flare_col)
	var save := age
	age = 0.0
	draw_sprite(ci, Color(1, 1, 1, clampf(flare, 0.0, 1.0)))
	age = save

func draw_top(ci: CanvasItem) -> void:
	# 胸の灯に力が集まって燃える（しぼむ時は途切れ途切れ）
	if age > BURN and age < STAGGER + 0.1:
		var up := smoothstep(BURN, BURN + 0.3, age)
		var down := smoothstep(GUTTER, STAGGER + 0.1, age)
		var k := up * (1.0 - down) * (0.8 + 0.2 * sin(age * 30.0))
		if k > 0.0 and flicker(age, down * 0.7, 6) > 0.0:
			var c := home() + Vector2(0, -132)
			glow(ci, c, 70.0 * k, Color(CRIMSON, 0.10 * k))
			glow(ci, c, 30.0 * k, Color(CRIMSON, 0.25 * k))
			glow(ci, c, 10.0 * k, Color(1.0, 0.75, 0.75, 0.6 * k))
