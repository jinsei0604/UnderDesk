extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 白磁のカラー（覚醒後は喪華のカラー女王）の耐久勝利「花に還る」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## うつむいて一礼する（花びらが数枚こぼれる）→ 足元に技と同じ大きな白磁の花が開く（淡い光）→ 花の真ん中へ静かに沈んでいく
## → 沈みきると、花がゆっくり閉じながら薄れていき、花びらがふわりと舞う。次の季節まで眠る。
## 2026-12-04 ユーザー「細長い花ではなく、技にあるくらいの大きさの花にしよう」。花は技と同じ bloom.gdshader（白磁の色）。
## 絵: キーポーズ（覚醒前 awaken 1=立つ・2=うつむく。覚醒後 awaken 5・4）。

const SOUNDS := ["game:wind_cast", "game:heal_sp", "game:wind_move", "game:wind_end", "enc:sparkle"]
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）。覚醒後の絵は覚醒後の退場を採用した時に足す
const VFX_PATHS := ["res://assets_bossmaker/battle/flower/motion/awaken/01.png", "res://assets_bossmaker/battle/flower/motion/awaken/02.png", "res://src/bossmaker/visuals/flower/shaders/bloom.gdshader"]
const PORCELAIN := ["#2e3a32", "#4a5a4c", "#728470", "#9eae98", "#c4d0bc", "#e0e8d8", "#f4f6ee", "#ffffff"]
const MOURN := ["#08020a", "#160412", "#26081c", "#3a0e28", "#521634", "#6e2244", "#8e3458", "#b45276"]
const BOW := 0.18
const BLOOM := 0.55
const SINK := 1.15
const UNDER := 1.85
const CLOSE := 1.95
const GONE := 2.75

class FlowerFx extends RBMFlowerFxBase:
	var build_fn: Callable
	var step_fn: Callable
	var parts := {}
	func _build() -> void:
		build_fn.call(self)
	func _step(t: float) -> void:
		step_fn.call(self, t)

var _tex := {}
var _key := ""

func duration() -> float:
	return 3.1

func setup() -> void:
	super.setup()
	# 決着（耐久成功の行）から本体を始めるまでの間も描かれるので、最初のポーズ（advance(0) と同じ）を先に決めておく
	_key = "awaken/1" if not awake else "awaken/5"
	var f := FlowerFx.new()
	f.build_fn = _fx_build
	f.step_fn = _fx_step
	make_fx(f)
	keep_aura()

func _pose(seq: String, n: int) -> Texture2D:
	var k := "%s/%d" % [seq, n]
	if not _tex.has(k):
		_tex[k] = load(RBMFlowerMotion.pose_path(seq, n))
	return _tex[k]

func advance(t: float, _dt: float) -> void:
	age = t
	step_fx(t)
	var h := home()
	if not awake:
		_key = "awaken/1" if t < BOW else "awaken/2"
	else:
		_key = "awaken/5" if t < BOW else "awaken/4"
	bs.foot = h
	bs.ground = h.y - 4.0
	if t >= SINK:
		var q := clampf((t - SINK) / (UNDER - SINK), 0.0, 1.0)
		sink = roundf(200.0 * q * q / 2.0) * 2.0
	p.at(BOW, "bow", func(): p.sfx.play("game:wind_cast", -12.0, 0.0, -1.0, 1.2))
	p.at(BLOOM, "bloom", func(): p.sfx.play("game:heal_sp", -7.0, 0.0, -1.0, 0.8))
	p.at(SINK, "sink", func(): p.sfx.play("game:wind_move", -11.0, 0.0, 0.7, 0.8))
	p.at(CLOSE, "close", func(): p.sfx.play("game:wind_end", -8.0, 0.0, -1.0, 0.8))
	p.at(GONE - 0.2, "petals", func(): p.sfx.play("enc:sparkle", -12.0, 0.0, -1.0, 0.9))
	if awake:
		fade_aura(1.0 - smoothstep(SINK, UNDER, t))
	if t >= UNDER:
		gone = true

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	var parts := _key.split("/")
	draw_keypose(ci, _pose(parts[0], int(parts[1])), RBMFlowerMotion.ORIGIN, Vector2(bs.foot) + Vector2(0, sink), mod, float(bs.get("ground", INF)))

func _fx_build(fx) -> void:
	var outline := Vector3(.16, .2, .16) if not awake else Vector3(.06, .01, .04)
	fx.parts.flower = fx.bloom_quad(fx.back, PORCELAIN if not awake else MOURN, [], {"petals": 10.0, "seed": 3.0, "outline_col": outline})
	fx.parts.front = fx.batch(fx.front, false)
	fx.parts.add = fx.batch(fx.front)

func _fx_step(fx, t: float) -> void:
	var front: RBMHeroFxBatch = fx.parts.front
	var add: RBMHeroFxBatch = fx.parts.add
	front.reset(); add.reset()
	var f: Vector2 = fx.foot
	var tip := Color("#fbf8ee") if not awake else Color("#c24a7c")
	var hi := Color.WHITE if not awake else Color("#f0a0c0")
	var line := Color("#4c5c4a") if not awake else Color("#1c0a14")
	# こぼれる花びら（一礼の時）
	if t > BOW and t < BLOOM + 0.8:
		fx.petal_cloud(front, f + Vector2(0, -60), t - BOW, 6, 21, 30.0, 5.0, Color(tip, 0.95), Color(hi, 0.9), 1.0, "burst", 0.45, Color(line, 0.8))
	# 足元の大きな花: 開く → 沈む間は開いたまま光る → 閉じながら薄れる
	var open := RBMHeroFx.ramp(t, BLOOM, BLOOM + 0.5)
	open = 1.0 - (1.0 - open) * (1.0 - open)
	var closing := RBMHeroFx.ramp(t, CLOSE, GONE)
	var fade := 1.0 - RBMHeroFx.ramp(t, GONE - 0.35, GONE)
	var r := 96.0 * (0.4 + 0.6 * open) * (1.0 - 0.35 * closing)
	if open > 0.0 and fade > 0.0:
		fx.show_bloom(fx.parts.flower, f + Vector2(0, -2), r, {"open": open * (1.0 - 0.85 * closing), "rot": t * 0.15, "squash": 0.4,
			"glow": 0.25 * open + 0.45 * RBMHeroFx.env(t, SINK, SINK + 0.2, UNDER, CLOSE + 0.3), "fade": fade})
	else:
		fx.parts.flower.visible = false
	# 沈む所の光
	var k := RBMHeroFx.env(t, SINK - 0.1, SINK + 0.2, UNDER, CLOSE + 0.4)
	if k > 0.0:
		RBMHeroRooftop.glow(add, f + Vector2(0, -6), 34.0, Color(hi, 0.22 * k))
	# 閉じる時に舞う花びら
	if t > CLOSE:
		fx.petal_cloud(front, f + Vector2(0, -10), t - CLOSE, 14, 33, 60.0, 6.0, Color(tip, 0.95), Color(hi, 0.9), 1.0, "burst", 0.45, Color(line, 0.8))
	front.commit(); add.commit()
