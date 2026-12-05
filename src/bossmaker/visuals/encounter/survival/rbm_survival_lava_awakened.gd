extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_awakened_base.gd"
## 覚醒後の耐久勝利（2026-12-04 → 2026-12-05 第2版 → 2026-12-05 採用。試作は prototypes/survival_exit_2026-12-03/scripts_awakened/）: 噴界炉の巨神（熔鉱炉の番人の覚醒後）の耐久勝利・覚醒後「炉の火が落ちる」。表示専用。
## 立ったまま胸の炉を全開にする（炉がまぶしく燃え、煙突から火の粉。2026-12-05 ユーザー「腹を出すポーズはいらない」で腕を広げるポーズをやめた）→ 火が続かず、煙突が黒い煙をボッ、ボッと咳き込む
## → 炉を抱えるようにうずくまる（地響き）→ ジューッと白い蒸気を上げながら冷えていく（溶岩の赤が暗い岩の色へ）
## → 胸の炉に残った小さな火が一度だけ弱く脈打って消える。うずくまった岩の姿のまま動かない。
## 撃破（最後の大噴火・岩の山）・覚醒前の耐久（溶岩の溜まりへ沈む）とは別物: 噴かず・沈まず、その場で冷えて固まる。
## 絵: キーポーズ（awaken 5=立つ → post_all 2=炉を抱えてうずくまる）。

const SOUNDS := ["game:fire_burst", "game:fire_end", "game:hammer_impact", "enc:slime_fizz", "game:wind_end"]
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）
const VFX_PATHS := ["res://assets_bossmaker/battle/lava/motion/awaken/05.png", "res://assets_bossmaker/battle/lava/motion/post_all/02.png"]
const BLAZE := 0.12
const COUGH := [0.8, 1.0, 1.22]
const HUNCH := 1.45
const COOL := 1.6
const PULSE := 2.55
## 炉の中心・煙突の口（足元から、ステージの px）
const CORE_STAND := Vector2(-24, -72)
const CORE_HUNCH := Vector2(-14, -60)
const STACKS := [Vector2(4, -194), Vector2(52, -212)]
var _tex := {}
var _key := "awaken/5"
var _steam_next := 0.0

func duration() -> float:
	return 3.4

func setup() -> void:
	super.setup()
	_key = "awaken/5"

func _pose(key: String) -> Texture2D:
	if not _tex.has(key):
		var parts := key.split("/")
		_tex[key] = load(RBMLavaMotion.pose_path(parts[0], int(parts[1])))
	return _tex[key]

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	bs.foot = h
	_key = "awaken/5" if t < HUNCH else "post_all/2"
	p.at(BLAZE, "blaze", func():
		p.sfx.play("game:fire_burst", -7.0, 0.0, -1.0, 0.7)
		p.camera.shake(2, 0.35))
	if t > BLAZE and t < COUGH[0] and int(t * 14.0) != int((t - _dt) * 14.0):
		for s in STACKS:
			p.fx.embers(h + Vector2(s), 3, Color(1.0, 0.6, 0.25), 6.0, 90.0, 0.7)
	for i in range(COUGH.size()):
		p.at(COUGH[i], "cough%d" % i, func():
			p.sfx.play("game:fire_end", -6.0 - 2.0 * i, 0.0, -1.0, 0.65 - 0.05 * i)
			for s in STACKS:
				p.fx.smoke(h + Vector2(s), 4, Color(0.12, 0.1, 0.1, 0.85), 4.0, 50.0))
	p.at(HUNCH, "hunch", func():
		p.sfx.play("game:hammer_impact", -6.0, 0.0, -1.0, 0.55)
		p.camera.shake(4, 0.35)
		p.fx_back.puff(h + Vector2(-80, 0), 10, 90, Color(0.4, 0.32, 0.28, 0.7), 0.8, 0.4, 1.2)
		p.fx_back.puff(h + Vector2(80, 0), 10, 90, Color(0.4, 0.32, 0.28, 0.7), 0.8, 0.4, 1.2))
	p.at(COOL, "hiss", func(): p.sfx.play("enc:slime_fizz", -6.0, 0.0, -1.0, 0.55))
	p.at(PULSE + 0.3, "last", func(): p.sfx.play("game:wind_end", -12.0, 0.0, -1.0, 0.5))
	# 冷える時の蒸気
	if t > COOL and t < COOL + 1.4 and t >= _steam_next:
		_steam_next = t + 0.1
		p.fx.wisps(h + Vector2(-60 + 120.0 * n1(int(t * 10.0), 3), -40 - 120.0 * n1(int(t * 10.0), 4)), 2, Color(0.92, 0.92, 0.94, 0.45), 10.0, 70.0, 1.2)
	flare_col = Color(1.0, 0.55, 0.2)
	flare = 0.0
	if t > BLAZE and t < HUNCH:
		flare = 0.07 * smoothstep(BLAZE, BLAZE + 0.2, t) * (1.0 - smoothstep(COUGH[0] - 0.1, COUGH[2], t))
	sputter_aura(t, COUGH[0], HUNCH)
	drain = 0.6 * smoothstep(COOL, COOL + 1.0, t)
	dim = 0.6 * smoothstep(COOL, COOL + 1.0, t)
	apply_drain()

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	draw_keypose(ci, _pose(_key), RBMLavaMotion.ORIGIN, Vector2(bs.foot), mod)

func draw_top(ci: CanvasItem) -> void:
	var h := home()
	# 胸の炉の光（全開 → 咳き込むたびに弱まる → 冷えて消える → 最後に一度だけ弱く脈打つ）
	var core := h + (CORE_STAND if age < HUNCH else CORE_HUNCH)
	var k := 0.0
	if age > BLAZE and age < HUNCH:
		k = smoothstep(BLAZE, BLAZE + 0.2, age) * (1.0 - 0.5 * smoothstep(COUGH[0], COUGH[2] + 0.1, age))
		if age > COUGH[0]:
			k *= 0.6 + 0.4 * flicker(age, 0.4, 8)
	elif age >= HUNCH:
		k = 0.4 * (1.0 - smoothstep(COOL, COOL + 0.9, age))
		k += 0.25 * sin(PI * clampf((age - PULSE) / 0.5, 0.0, 1.0))
	if k > 0.0:
		var hot := Color(1.0, 0.85, 0.5).lerp(Color(0.8, 0.2, 0.1), 1.0 - minf(1.0, k * 1.6))
		glow(ci, core, 60.0 * k, Color(1.0, 0.4, 0.1, 0.18 * k))
		glow(ci, core, 30.0 * k, Color(hot, 0.35 * k))
		glow(ci, core, 12.0 * k, Color(1.0, 0.95, 0.8, 0.6 * k))
