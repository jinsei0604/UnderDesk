extends "res://src/bossmaker/visuals/encounter/rbm_intro_key_base.gd"
## 金環の聖獣の登場（2026-11-13 ユーザーの案。2026-12-27 エフェクトを作り直し）。中身は rbm_lion_fx_intro.gd
## （剣の雨 → 巨大な剣 → 金の大爆発 → 聖獣が現れて咆哮）。
## 本体は Codex のキーポーズをそのまま使い（咆哮＝覚醒前全体の3枚目 → 立ち姿）、エフェクトは戦闘の演出と同じ部品で描く。
## カメラは寄らない（揺れだけ。ヒーローで「ズームが見づらい」と言われたため）。音は1本（assets_bossmaker/audio/lion/intro.wav）。

const FxIntro = preload("res://src/bossmaker/visuals/lion/rbm_lion_fx_intro.gd")
const SOUNDS := ["game:lion/intro"]
const EXTRA_PATHS := [
	"res://assets_bossmaker/battle/lion/motion/pre_all/03.png", "res://assets_bossmaker/battle/lion/motion/awaken/01.png",
	"res://src/bossmaker/visuals/hero_boss/shaders/actor.gdshader", "res://src/bossmaker/visuals/hero_boss/shaders/post.gdshader",
]

var _textures := {}

func make_fx() -> RBMHeroFxBase:
	_textures[3] = load(RBMLionMotion.pose_path("pre_all", 3))
	_textures[0] = load(RBMLionMotion.stance_path("pre"))
	var fx := FxIntro.new()
	fx.seq = "pre_all"
	return fx

func track() -> Array:
	return ["game:lion/intro", 0.34, 1.0]

func fx_time(t: float) -> float:
	return _fx.warp(t)

func advance_fx(te: float) -> void:
	_fx.advance_pose(te)

func apply_pose(info: Dictionary) -> void:
	_body.texture = _textures.get(int(info.get("pose", 0)), _textures[0])
	_body.position = home_foot() + Vector2(info.get("off", Vector2.ZERO)) - RBMLionMotion.ORIGIN

func duration() -> float:
	return float(_fx.unwarp(float(FxIntro.T.end))) if _fx != null else 5.1

func cues(t: float) -> void:
	var T: Dictionary = FxIntro.T
	p.at(float(T.giant_hit), "brace", func(): allies_brace(true, 4.0))
	p.at(float(T.stance) + 0.3, "relax", func(): allies_brace(false))

func title_at() -> float:
	return 3.45

func accent() -> Color:
	return Color(1.0, 0.82, 0.4)
