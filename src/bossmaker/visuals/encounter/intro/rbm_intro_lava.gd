extends "res://src/bossmaker/visuals/encounter/rbm_intro_key_base.gd"
## 熔鉱炉の番人の登場（2026-11-14 ユーザーの案。2026-12-27 エフェクトを作り直し）。中身は rbm_lava_fx_intro.gd。
## 画面の右上から溶岩の塊が降ってきて地響きとともに小山になる → だんだん震え始める → 白熱してふくらみ一気に爆発
## → 爆発の中から両腕を広げた巨人が現れて構え・題字。
## 本体は Codex のキーポーズをそのまま使う（借りた絵＝エフェクトの extra_poses() → 立ち姿）。カメラは寄らない（揺れだけ）。
## 音は1本（assets_bossmaker/audio/lava/intro.wav。演出の0秒＝音の0秒）。

const FxIntro = preload("res://src/bossmaker/visuals/lava/rbm_lava_fx_intro.gd")
const SOUNDS := ["game:lava/intro"]
const EXTRA_PATHS := [
	"res://assets_bossmaker/battle/lava/motion/pre_all/03.png", "res://assets_bossmaker/battle/lava/motion/awaken/01.png",
	"res://src/bossmaker/visuals/hero_boss/shaders/actor.gdshader", "res://src/bossmaker/visuals/hero_boss/shaders/post.gdshader",
	"res://src/bossmaker/visuals/lava/shaders/molten.gdshader",
]
const LEAD := 0.36
## 構えた後、題字を読めるだけ待つ
const HOLD := 0.4

var _textures := {}

func make_fx() -> RBMHeroFxBase:
	var fx := FxIntro.new()
	fx.seq = "intro"
	var extra: Dictionary = fx.extra_poses()
	for key in extra:
		_textures[int(key)] = load(RBMLavaMotion.pose_path(str(extra[key][0]), int(extra[key][1])))
	_textures[0] = load(RBMLavaMotion.stance_path("pre"))
	return fx

func track() -> Array:
	return ["game:lava/intro", LEAD, 1.0]

func fx_time(t: float) -> float:
	return _fx.warp(maxf(0.0, t - LEAD))

func advance_fx(te: float) -> void:
	_fx.advance_pose(te)

func apply_pose(info: Dictionary) -> void:
	_body.texture = _textures.get(int(info.get("pose", 0)), _textures[0])
	_body.position = home_foot() + Vector2(info.get("off", Vector2.ZERO)) - RBMLavaMotion.ORIGIN

func duration() -> float:
	return LEAD + (float(_fx.unwarp(float(FxIntro.T.end))) if _fx != null else float(FxIntro.T.end)) + HOLD

func cues(t: float) -> void:
	var T: Dictionary = FxIntro.T
	p.at(LEAD + float(T.boom), "brace", func(): allies_brace(true, 4.0))
	p.at(LEAD + float(T.stance) + 0.3, "relax", func(): allies_brace(false))

func title_at() -> float:
	return LEAD + 4.0

func accent() -> Color:
	return Color(1.0, 0.62, 0.25)
