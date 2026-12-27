extends "res://src/bossmaker/visuals/encounter/rbm_intro_key_base.gd"
## ヒーローの登場「救難信号」（2026-11-17。2026-12-27 エフェクトを作り直し）。中身は rbm_hero_fx_intro.gd（時刻 RBMHeroFxTiming.INTRO）。
## 屋上の2つの照射器が最初から着地点の床を照らしている（動かさない）→ 流れ星が光の中へ落ちてヒーロー着地 → 立ち上がり、照射器に照らされて腕を組む
## → 腕を組んだまま背後で大爆発 → 構え・題字。本体は正式モーションのコマ（motion/cels.png）をそのまま切り替えるだけ（中割り・変形なし）。
## カメラは寄らない（揺れだけ）。音は1本（assets_bossmaker/audio/hero_boss/intro.wav。演出の0秒＝音の0秒）。
const FxIntro = preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_fx_intro.gd")
const Motion = preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_motion.gd")
const SOUNDS := ["game:hero_boss/intro"]
const EXTRA_PATHS := [
	"res://assets_bossmaker/battle/hero_boss/motion/cels.png",
	"res://src/bossmaker/visuals/hero_boss/shaders/actor.gdshader", "res://src/bossmaker/visuals/hero_boss/shaders/post.gdshader",
]
const HOME_FOOT := Vector2(390, 238)
const LEAD := 0.36
## 構えた後、題字を読めるだけ待つ
const HOLD := 0.35

func home_foot() -> Vector2:
	return HOME_FOOT

func make_fx() -> RBMHeroFxBase:
	_body.texture = load(Motion.SHEET_PATH) as Texture2D
	_body.region_enabled = true
	return FxIntro.new()

func track() -> Array:
	return ["game:hero_boss/intro", LEAD, 1.0]

func advance_fx(te: float) -> void:
	_fx.advance(te, _fx.cel_at(te), HOME_FOOT, HOME_FOOT)

func apply_pose(info: Dictionary) -> void:
	var r := Motion.rect(str(info.get("cel", "normal")))
	_body.region_rect = r
	_body.position = (HOME_FOOT - Vector2(round(r.size.x * 0.5), r.size.y)).round()

func rim_side() -> float:
	return 1.0

func duration() -> float:
	return LEAD + float(FxIntro.T.end) + HOLD

func cues(_t: float) -> void:
	var T: Dictionary = FxIntro.T
	p.at(LEAD + float(T.land), "brace", func(): allies_brace(true, 3.0))
	p.at(LEAD + float(T.settle), "relax", func(): allies_brace(false))

func title_at() -> float:
	return LEAD + 3.2

func accent() -> Color:
	return Color(0.36, 0.78, 0.98)
