extends "res://src/bossmaker/visuals/encounter/rbm_intro_key_base.gd"
## 振り子の給仕長の登場（2026-11-16〜17 ユーザーが確認動画で採用。2026-12-27 エフェクトを作り直し）。中身は rbm_clock_fx_intro.gd。
## 戦場が暗くなる → 上から鎖に吊られた懐中時計が降りてきて揺れながら刻む → 12時でひびが走り、砕けて飛び散る
## → 飛び散る途中で時が止まる → 止まった時の中、かけらの奥に給仕長が一礼して現れる（砕けるまで体は出さない）
## → 時が動き出す（色が戻る・かけらが落ちる）→ 構え・題字。
## 本体は Codex のキーポーズをそのまま使う（借りた絵＝全体の1枚目の一礼 → 立ち姿）。カメラは寄らない（揺れだけ）。
## 音は1本（assets_bossmaker/audio/clock/intro.wav。演出の0秒＝音の0秒）。
const FxIntro = preload("res://src/bossmaker/visuals/clock/rbm_clock_fx_intro.gd")
const SOUNDS := ["game:clock/intro"]
const EXTRA_PATHS := [
	"res://assets_bossmaker/battle/clock/motion/pre_all/01.png", "res://assets_bossmaker/battle/clock/motion/awaken/01.png",
	"res://src/bossmaker/visuals/clock/shaders/clockface.gdshader",
	"res://src/bossmaker/visuals/hero_boss/shaders/actor.gdshader", "res://src/bossmaker/visuals/hero_boss/shaders/post.gdshader",
]
const LEAD := 0.36
## 構えた後、題字を読めるだけ待つ
const HOLD := 0.45

var _textures := {}

func make_fx() -> RBMHeroFxBase:
	var fx := FxIntro.new()
	fx.seq = "intro"
	var extra: Dictionary = fx.extra_poses()
	for key in extra:
		_textures[int(key)] = load(RBMClockMotion.pose_path(str(extra[key][0]), int(extra[key][1])))
	_textures[0] = load(RBMClockMotion.stance_path("pre"))
	return fx

func track() -> Array:
	return ["game:clock/intro", LEAD, 1.0]

func fx_time(t: float) -> float:
	return _fx.warp(maxf(0.0, t - LEAD))

func advance_fx(te: float) -> void:
	_fx.advance_pose(te)

func apply_pose(info: Dictionary) -> void:
	_body.texture = _textures.get(int(info.get("pose", 0)), _textures[0])
	_body.position = home_foot() + Vector2(info.get("off", Vector2.ZERO)) - RBMClockMotion.ORIGIN

func duration() -> float:
	return LEAD + (float(_fx.unwarp(float(FxIntro.T.end))) if _fx != null else float(FxIntro.T.end)) + HOLD

func title_at() -> float:
	return LEAD + 4.0

func accent() -> Color:
	return Color(0.66, 0.94, 0.94)
