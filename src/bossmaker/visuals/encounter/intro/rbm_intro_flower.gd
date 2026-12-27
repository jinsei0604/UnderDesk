extends "res://src/bossmaker/visuals/encounter/rbm_intro_key_base.gd"
## 白磁のカラーの登場（2026-11-14〜15 ユーザーの案・採用。2026-12-27 画面を覆う花びらだけ作り直した物へ）。中身は rbm_flower_fx_intro.gd。
## 花びらが舞い始め、だんだん多くなって全画面を覆い隠す → 一陣の風で晴れると、光の中でお辞儀をしている → 顔を上げて構え・題字。
## 本体は Codex のキーポーズをそのまま使う（借りた絵＝エフェクトの extra_poses() → 立ち姿）。カメラは寄らない。
## 音は1本（assets_bossmaker/audio/flower/intro.wav。演出の0秒＝音の0秒）。
const FxIntro = preload("res://src/bossmaker/visuals/flower/rbm_flower_fx_intro.gd")
const SOUNDS := ["game:flower/intro"]
const EXTRA_PATHS := [
	"res://assets_bossmaker/battle/flower/motion/awaken/02.png", "res://assets_bossmaker/battle/flower/motion/awaken/01.png",
	"res://src/bossmaker/visuals/flower/shaders/petal_veil2.gdshader",
	"res://src/bossmaker/visuals/hero_boss/shaders/actor.gdshader", "res://src/bossmaker/visuals/hero_boss/shaders/post.gdshader",
]
const LEAD := 0.36
## 構えた後、題字を読めるだけ待つ
const HOLD := 0.6

var _textures := {}

func make_fx() -> RBMHeroFxBase:
	var fx := FxIntro.new()
	fx.seq = "intro"
	var extra: Dictionary = fx.extra_poses()
	for key in extra:
		_textures[int(key)] = load(RBMFlowerMotion.pose_path(str(extra[key][0]), int(extra[key][1])))
	_textures[0] = load(RBMFlowerMotion.stance_path("pre"))
	return fx

func track() -> Array:
	return ["game:flower/intro", LEAD, 1.0]

func fx_time(t: float) -> float:
	return _fx.warp(maxf(0.0, t - LEAD))

func advance_fx(te: float) -> void:
	_fx.advance_pose(te)

func apply_pose(info: Dictionary) -> void:
	_body.texture = _textures.get(int(info.get("pose", 0)), _textures[0])
	_body.position = home_foot() + Vector2(info.get("off", Vector2.ZERO)) - RBMFlowerMotion.ORIGIN

func duration() -> float:
	return LEAD + (float(_fx.unwarp(float(FxIntro.T.end))) if _fx != null else float(FxIntro.T.end)) + HOLD

func title_at() -> float:
	return LEAD + 4.35

func accent() -> Color:
	return Color(0.96, 0.94, 0.86)
