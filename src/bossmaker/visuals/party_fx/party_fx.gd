extends RefCounted
## 味方の大技のエフェクトの振り分け（2026-11-30〜12-02 試作 → 2026-12-02 採用。表示専用。戦闘の状態・乱数には触れない）。
## ACTION_FX: 技の id → エフェクト（今の技の体の動きの時刻 t で進める）
## FINISH_FX: 決め技（ステージが進める最後の演出）→ エフェクト（決め技の経過時間で進める）
## ハンマー使いの渾身の一撃はここでは扱わない（自分の演出 rbm_tank_hammer_finish.gd のまま。2026-12-02 ユーザー「既存の状態に戻して」。命中の白い画面だけは 2027-01-02 に無くした）。
const HOST := preload("res://src/bossmaker/visuals/party_fx/party_fx_host.gd")
## エフェクトが使うシェーダー。味方の技の warm_paths() が宣言し、事前読み込みが読んで GPU の準備まで済ませる
## （QA-06。初めて使う時に読み込み・シェーダーの準備で止まらないように）
const SHADER_PATHS: Array[String] = [
	"res://src/bossmaker/visuals/hero_boss/shaders/ribbon.gdshader",
	"res://src/bossmaker/visuals/hero_boss/shaders/blast.gdshader",
	"res://src/bossmaker/visuals/hero_boss/shaders/ring.gdshader",
	"res://src/bossmaker/visuals/hero_boss/shaders/post.gdshader",
	"res://src/bossmaker/visuals/dragon/shaders/dragon_breath.gdshader",
	"res://src/bossmaker/visuals/party_fx/party_fx_flame.gdshader",
	"res://src/bossmaker/visuals/party_fx/party_fx_saint.gdshader",
	"res://src/bossmaker/visuals/party_fx/party_fx_saint_glow.gdshader",
]
const ACTION_FX := {
	"hero_blaze_all": preload("res://src/bossmaker/visuals/party_fx/party_fx_hero_sweep.gd"),
	"hero_burst_slash": preload("res://src/bossmaker/visuals/party_fx/party_fx_hero_burst.gd"),
	"butler_ice_storm": preload("res://src/bossmaker/visuals/party_fx/party_fx_butler_storm.gd"),
	"healer_sp_all": preload("res://src/bossmaker/visuals/party_fx/party_fx_healer_sp.gd"),
	"healer_heal_all": preload("res://src/bossmaker/visuals/party_fx/party_fx_healer_saint.gd"),
	"samurai_slash_all": preload("res://src/bossmaker/visuals/party_fx/party_fx_samurai_all.gd"),
	"tank_iron_wall": preload("res://src/bossmaker/visuals/party_fx/party_fx_tank_wall.gd"),
}
const FINISH_FX := {
	"healer": preload("res://src/bossmaker/visuals/party_fx/party_fx_healer_shock.gd"),
	"butler": preload("res://src/bossmaker/visuals/party_fx/party_fx_butler_grand.gd"),
	"samurai": preload("res://src/bossmaker/visuals/party_fx/party_fx_samurai_counter.gd"),
}

## 今の技（stage._entry の技の id）にエフェクトがあれば、ステージに付けて返す（無ければ null）
static func attach_action(stage: Control) -> Node2D:
	var skill_id := str(stage._entry.get("skill_id", ""))
	if not ACTION_FX.has(skill_id):
		return null
	return _attach(stage, ACTION_FX[skill_id], skill_id)

## 決め技（"healer"・"butler"・"samurai"）のエフェクトを付けて返す（無ければ null）
static func attach_finish(stage: Control, which: String) -> Node2D:
	if not FINISH_FX.has(which):
		return null
	return _attach(stage, FINISH_FX[which], which)

static func has_action(skill_id: String) -> bool:
	return ACTION_FX.has(skill_id)

static func _attach(stage: Control, script: Script, tag: String) -> Node2D:
	var host: Node2D = HOST.new()
	host.name = "PartyFx_" + tag
	stage.add_child(host)
	var attr := str(stage._skill.get("attribute", stage._entry.get("attribute", "NEUTRAL")))
	host.setup(stage, script, attr)
	return host
