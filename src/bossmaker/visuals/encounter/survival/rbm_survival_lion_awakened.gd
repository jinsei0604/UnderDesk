extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_awakened_base.gd"
## 覚醒後の耐久勝利（2026-12-04 → 2026-12-05 第3版 → 2026-12-05 採用。試作は prototypes/survival_exit_2026-12-03/scripts_awakened/）: 日蝕の獅皇（金環の聖獣の覚醒後）の耐久勝利・覚醒後「蝕が明ける前に」。表示専用。
## 2026-12-05 ユーザー「最初の立ち姿から一切変えずに、吹き出しを出してから死ぬように」→ ポーズは最初の立ち姿（post_all 1）だけ。吠えない・伏せない。
## 背に深紅の日食が昇り、最後に光冠が燃え上がる → 光冠が細く途切れ途切れになる → 月が日を覆い尽くして光が消える
## （黒い円だけが残り、溶けるように消える）→ 立ったまま吹き出し「見事だ。汝を認めよう。」
## → 吹き出しが消えると、たてがみの最後の火の粉が消え、立ったまま色が抜け切って（石のように）息絶える。
## 撃破（深紅の日食が爆ぜて剣が残る）・覚醒前の耐久（金環に包まれて消える）とは別物: 輪は爆ぜず・包まず、光が尽きて消える。
## 日食は聖獣の eclipse.gdshader。

const SOUNDS := ["game:heal_sp", "game:wind_end", "game:ui_cursor"]
## 決着の前に読み終えておく物（RBMVictoryPlayer.survival_warm_paths()）
const VFX_PATHS := ["res://assets_bossmaker/battle/lion/motion/post_all/01.png", "res://src/bossmaker/visuals/lion/shaders/eclipse.gdshader"]
const RISE := 0.1
## 光冠が最後に燃え上がる時刻（吠えはしない）
const ROAR := 0.45
const CRACK := 0.95
const DARK := 1.3
const SAY := 1.55
var DEATH := 1.55
const CRIMSON := Color(0.95, 0.22, 0.2)

class LionFx extends RBMLionFxBase:
	var build_fn: Callable
	var step_fn: Callable
	var parts := {}
	func _build() -> void:
		build_fn.call(self)
	func _step(t: float) -> void:
		step_fn.call(self, t)

var _tex := {}
var _key := "post_all/1"
var _ember_next := 0.0

func duration() -> float:
	return DEATH + 1.3

func setup() -> void:
	super.setup()
	say("見事だ。汝を認めよう。", SAY, CRIMSON, 12.0, -1.0, 0.6)
	line_lean = 0.9
	DEATH = line_end() + 0.15
	_key = "post_all/1"
	var f := LionFx.new()
	f.build_fn = _fx_build
	f.step_fn = _fx_step
	make_fx(f)

func _pose(key: String) -> Texture2D:
	if not _tex.has(key):
		var parts := key.split("/")
		_tex[key] = load(RBMLionMotion.pose_path(parts[0], int(parts[1])))
	return _tex[key]

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	step_fx(t)
	bs.foot = h
	_key = "post_all/1"
	p.at(RISE, "rise", func(): p.sfx.play("game:heal_sp", -10.0, 0.0, -1.0, 0.6))
	p.at(DARK, "dark", func(): p.sfx.play("game:wind_end", -9.0, 0.0, -1.0, 0.5))
	p.at(DEATH, "death", func(): p.sfx.play("game:wind_end", -11.0, 0.0, -1.0, 0.38))
	# たてがみからこぼれる火の粉（話す間は止まり、息絶える時に最後の数粒）
	if t > CRACK and (t < SAY + 0.4 or (t > DEATH and t < DEATH + 0.5)) and t >= _ember_next:
		_ember_next = t + 0.16
		p.fx.embers(h + Vector2(-10, -110), 2, Color(1.0, 0.4, 0.3), 40.0, 50.0, 0.8)
	sputter_aura(t, CRACK, DARK + 0.1)
	drain = 0.25 * smoothstep(DARK, DARK + 0.5, t) + 0.6 * smoothstep(DEATH, DEATH + 0.6, t)
	dim = 0.1 * smoothstep(DARK, DARK + 0.5, t) + 0.25 * smoothstep(DEATH, DEATH + 0.6, t)
	apply_drain()
	sag = 0.0
	talk(t)
	line_tip = h + Vector2(-92, -196)

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	draw_keypose(ci, _pose(_key), RBMLionMotion.ORIGIN, Vector2(bs.foot), mod)

func _fx_build(fx) -> void:
	var q := ColorRect.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(RBMLionFxBase.SHADER_ROOT + "eclipse.gdshader")
	q.material = m
	q.visible = false
	fx.back.add_child(q)
	fx.sp(q, {"pal": RBMHeroFx.pal(RBMLionFxBase.ECLIPSE), "seed": 5.3})
	fx.parts.eclipse = q

func _fx_step(fx, t: float) -> void:
	var c := home() * 0.5 + Vector2(44, -150)
	var appear := RBMHeroFx.ramp(t, RISE, RISE + 0.35)
	var roar := RBMHeroFx.env(t, ROAR, ROAR + 0.06, ROAR + 0.2, ROAR + 0.5)
	# 光冠がかすれて途切れる → 光が消える → 黒い円が溶ける
	var crack := RBMHeroFx.ramp(t, CRACK, DARK)
	var on := flicker(t, crack * 0.75, 13) if t > CRACK and t < DARK else 1.0
	var corona := (8.0 + 6.0 * appear + 7.0 * roar) * (1.0 - crack) * on
	var power := (0.5 + 0.4 * appear + 0.5 * roar) * (1.0 - 0.8 * crack) * on
	var fade := appear * (1.0 - RBMHeroFx.ramp(t, DARK - 0.1, DARK + 0.35))
	if fade <= 0.0:
		fx.parts.eclipse.visible = false
		return
	fx.show_eclipse(fx.parts.eclipse, c, 18.0, maxf(corona, 1.0),
		{"flow": t * 0.8, "power": power, "fade": fade, "sun_fill": 1.0, "moon_k": 0.84 + 0.16 * crack, "wane": 0.0,
		"disc_fade": 1.0 - crack, "dread": 1.0, "rim": 1.0 - crack, "sun_col": Vector3(1.0, 0.42, 0.26)})
