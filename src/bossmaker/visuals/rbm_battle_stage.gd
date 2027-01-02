class_name RBMBattleStage
extends Control

## Visual playback of already resolved combat entries. This node never advances
## RBMBattle, changes a unit, selects a target, or reads/consumes battle RNG.
signal impact(entry: Dictionary)
## 侍のカウンターで impact が反撃の瞬間まで遅れる時、ボスの攻撃が仲間に当たった瞬間に1回(_strike())。
## presenter が、当たった仲間の HP・左下の文字をダメージの数字と同じ瞬間に表示するのに使う(表示だけ)。
signal hits_landed(entry: Dictionary)
## 何回も当たる攻撃（2026-10-23）の、最後の一撃（impact）より前の当たり。landed: {相手のキー: ここまでに当たった分の合計}。
## presenter が、その分だけ HP を減らした表示を出すのに使う(表示だけ。戦闘の計算・記録は impact のまま)。
signal partial_hits(entry: Dictionary, landed: Dictionary)
signal finished
signal ally_clicked(unit_id: int)
signal boss_clicked

const Sound = preload("res://src/bossmaker/rbm_audio.gd")
var _sound: Node

const Assets = preload("res://src/bossmaker/visuals/rbm_visual_assets.gd")
const Motions = preload("res://src/bossmaker/visuals/rbm_motion_catalog.gd")
const ACTOR_SCRIPT := "res://src/bossmaker/visuals/rbm_character_visual.gd"
const HeroFire = preload("res://src/bossmaker/visuals/rbm_hero_fire_finish.gd")
const HeroSword = preload("res://src/bossmaker/visuals/rbm_hero_sword.gd")
const ButlerIce = preload("res://src/bossmaker/visuals/rbm_butler_ice_finish.gd")
const HealerLightning = preload("res://src/bossmaker/visuals/rbm_healer_lightning_finish.gd")
const SamuraiWind = preload("res://src/bossmaker/visuals/rbm_samurai_wind_finish.gd")
const SamuraiWindBlock = preload("res://src/bossmaker/visuals/rbm_samurai_wind_block.gd")
const TankHammer = preload("res://src/bossmaker/visuals/rbm_tank_hammer_finish.gd")
const TankHammerImpactFrame = preload("res://src/bossmaker/visuals/rbm_tank_hammer_impact_frame.gd")
const TankHammerMotion = preload("res://src/bossmaker/visuals/rbm_tank_hammer_motion.gd")
const BattlefieldCamera = preload("res://src/bossmaker/visuals/rbm_battlefield_camera.gd")
const AwakeningTransform = preload("res://src/bossmaker/visuals/rbm_boss_awakening_transform.gd")
const GentlemanAwakening = preload("res://src/bossmaker/visuals/rbm_gentleman_awakening.gd")
const GentlemanAura = preload("res://src/bossmaker/visuals/rbm_gentleman_aura.gd")
var _gentleman_aura: Node2D
const GentlemanImpacts = preload("res://src/bossmaker/visuals/rbm_gentleman_impact_sheets.gd")
## 異形紳士の着弾画像をこの戦闘の間だけ保持する(ボスが決まった時点で裏で読み込む)。表示専用。
var _gentleman_impacts: Node
const DamageNumbers = preload("res://src/bossmaker/visuals/rbm_damage_numbers.gd")
## 命中した相手の上に出るダメージ・回復の数字(impact を受けて出す。表示専用)。false で出さない(ホームのモニターの見本の戦闘)。
var show_damage_numbers := true
var _damage_numbers: Node2D
var _damage_numbers_shown := false
var _damage_hits_shown := false
## 何回も当たる攻撃の、相手ごとの当たり（begin_multi_hit()）。{キー: {times, parts, next, landed, amount}}。
var _multi: Dictionary = {}
const PresentationWarmup = preload("res://src/bossmaker/visuals/rbm_presentation_warmup.gd")
## 演出が再生中に読む素材を、ボスと味方が決まった時点で裏で読み込んでおく(各演出の warm_paths() が宣言)。表示専用。
var _presentation_warmup: Node
## 素材を読み終えるまで開始を待っている専用の演出(_start_dedicated())。
var _waiting_script: Script
var _waiting_asset := ""
var _waiting_kind := ""
var _waiting_seen_ready := false
## 味方の覚醒（2026-10-24）: 発動の演出（Codex の発動シーンのつなぎ）と、覚醒している間の常時オーラ。表示専用。
const AllyAwakening = preload("res://src/bossmaker/visuals/rbm_ally_awakening_presentation.gd")
const AllyAwakeningAuras = preload("res://src/bossmaker/visuals/rbm_ally_awakening_auras.gd")
var _ally_auras: Node
const AstronautAwakening = preload("res://src/bossmaker/visuals/rbm_astronaut_awakening.gd")
const AstronautAura = preload("res://src/bossmaker/visuals/rbm_astronaut_aura.gd")
var _astronaut_aura: Node2D
const DragonAwakening = preload("res://src/bossmaker/visuals/rbm_dragon_awakening.gd")
const DragonAura = preload("res://src/bossmaker/visuals/rbm_dragon_aura.gd")
var _dragon_aura: Node2D
const MushaAwakening = preload("res://src/bossmaker/visuals/rbm_musha_ink_awakening.gd")
const MushaAura = preload("res://src/bossmaker/visuals/rbm_musha_aura.gd")
const MushaInk = preload("res://src/bossmaker/visuals/rbm_musha_ink_director.gd")
const MushaIdleBody = preload("res://src/bossmaker/visuals/rbm_musha_idle_body.gd")
## 朽ちた機械武者の墨の層と待機中の本体(武者のときだけ。_refresh_musha_ink()が作り直す)。表示専用。
var _musha_ink: Node
var _musha_idle: Node2D
## 覚醒後の朽ちた機械武者を包み続ける持続オーラ(覚醒状態に追従する独立部品)。
var _musha_aura: Node2D
## ボスごとの専用の覚醒演出(無いボスは rbm_boss_awakening_transform.gd)。
const BOSS_AWAKENING_PRESENTATIONS = {"lion": preload("res://src/bossmaker/visuals/lion/rbm_lion_awakening.gd"), "flower": preload("res://src/bossmaker/visuals/flower/rbm_flower_awakening.gd"), "lava": preload("res://src/bossmaker/visuals/lava/rbm_lava_awakening.gd"), "clock": preload("res://src/bossmaker/visuals/clock/rbm_clock_awakening.gd"), "hero_boss": preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_awakening.gd"), "plush": preload("res://src/bossmaker/visuals/plush/rbm_plush_awakening.gd"), "gentleman": GentlemanAwakening, "astronaut": AstronautAwakening, "dragon": DragonAwakening, "musha": MushaAwakening}
## Skill-owned timelines. Add dedicated scripts here, not long stage branches.
const ATTACK_PRESENTATIONS = {
	"tank": preload("res://src/bossmaker/visuals/rbm_tank_normal.gd"),
	"samurai": preload("res://src/bossmaker/visuals/rbm_samurai_normal.gd"),
	"healer": preload("res://src/bossmaker/visuals/rbm_healer_normal.gd"),
	"butler": preload("res://src/bossmaker/visuals/rbm_butler_normal.gd"),
	"hero": preload("res://src/bossmaker/visuals/rbm_hero_normal.gd"),
}
const SKILL_PRESENTATIONS = {
	"tank_smash": {"actor": "tank", "kind": "hammer", "script": preload("res://src/bossmaker/visuals/rbm_tank_smash.gd")},
	"tank_guard_swap": {"actor": "tank", "kind": "protect", "script": preload("res://src/bossmaker/visuals/rbm_tank_cover.gd")},
	"tank_guard_boost": {"actor": "tank", "kind": "guard_boost", "script": preload("res://src/bossmaker/visuals/rbm_tank_boost.gd")},
	"tank_iron_wall": {"actor": "tank", "kind": "iron_wall", "script": preload("res://src/bossmaker/visuals/rbm_tank_wall.gd")},
	"samurai_slash": {"actor": "samurai", "kind": "wind_slash", "script": preload("res://src/bossmaker/visuals/rbm_samurai_single.gd")},
	"samurai_slash_all": {"actor": "samurai", "kind": "wind_sweep", "script": preload("res://src/bossmaker/visuals/rbm_samurai_all.gd")},
	"samurai_iai": {"actor": "samurai", "kind": "iai", "script": preload("res://src/bossmaker/visuals/rbm_samurai_iai.gd")},
	"samurai_counter": {"actor": "samurai", "kind": "counter_stance", "script": preload("res://src/bossmaker/visuals/rbm_samurai_counter.gd")},
	"healer_heal_single": {"actor": "healer", "kind": "heal_single", "script": preload("res://src/bossmaker/visuals/rbm_healer_heal.gd")},
	"healer_sp_all": {"actor": "healer", "kind": "sp_all", "allow_empty_targets": true, "script": preload("res://src/bossmaker/visuals/rbm_healer_sp.gd")},
	"butler_ice_bolt": {"actor": "butler", "kind": "ice_bolt", "script": preload("res://src/bossmaker/visuals/rbm_butler_bolt.gd")},
	"butler_ice_storm": {"actor": "butler", "kind": "ice_storm", "script": preload("res://src/bossmaker/visuals/rbm_butler_storm.gd")},
	"butler_sp_gift": {"actor": "butler", "kind": "sp_single", "script": preload("res://src/bossmaker/visuals/rbm_butler_gift.gd")},
	"hero_burst_slash": {"actor": "hero", "kind": "fire_burst", "script": preload("res://src/bossmaker/visuals/rbm_hero_burst.gd")},
	"hero_slash": {"actor": "hero", "kind": "fire_slash", "script": preload("res://src/bossmaker/visuals/rbm_hero_slash.gd")},
	"hero_blaze_all": {"actor": "hero", "kind": "fire_sweep", "script": preload("res://src/bossmaker/visuals/rbm_hero_sweep.gd")},
	"hero_flame_wrap": {"actor": "hero", "kind": "fire_buff", "script": preload("res://src/bossmaker/visuals/rbm_hero_wrap.gd")},
	"healer_heal_all": {"actor": "healer", "kind": "heal_all", "script": preload("res://src/bossmaker/visuals/rbm_healer_saint_finish.gd")},
}
var _skill_presentation: Node2D
## 味方の決め技のエフェクト（2026-12-02 採用。party_fx/party_fx.gd）: 老執事・少女・侍の決め技に重ね、決め技の経過時間で進める。
## 古い決め技の層は隠す（ハンマー使いの大地割り・勇者は決め技の層を使わない）。表示専用。
const PartyFx = preload("res://src/bossmaker/visuals/party_fx/party_fx.gd")
const ButlerGrandFx = preload("res://src/bossmaker/visuals/party_fx/party_fx_butler_grand.gd")
var _party_fin: Node2D
func _party_finish_step(which: String, elapsed: float, old_node: CanvasItem) -> void:
	if not is_instance_valid(_party_fin):
		_party_fin = PartyFx.attach_finish(self, which)
		if is_instance_valid(_party_fin) and which == "samurai" and not _counters.is_empty():
			var key := str(_counters[0])
			_party_fin._fx.actor_key = key
			_party_fin._fx.actor_home = _foot(key) * 0.5
			_party_fin._fx.home = _party_fin._fx.actor_home
	if is_instance_valid(_party_fin):
		if is_instance_valid(old_node): old_node.visible = false
		_party_fin.advance(elapsed)
func _party_finish_clear() -> void:
	if is_instance_valid(_party_fin): _party_fin.stop()
	_party_fin = null
const BOSS_SINGLE_PRESENTATIONS={"clock": preload("res://src/bossmaker/visuals/clock/rbm_clock_single.gd"), "clock_awakened": preload("res://src/bossmaker/visuals/clock/rbm_clock_single.gd"), "lion": preload("res://src/bossmaker/visuals/lion/rbm_lion_single.gd"), "lion_awakened": preload("res://src/bossmaker/visuals/lion/rbm_lion_single.gd"), "flower": preload("res://src/bossmaker/visuals/flower/rbm_flower_single.gd"), "flower_awakened": preload("res://src/bossmaker/visuals/flower/rbm_flower_single.gd"), "lava": preload("res://src/bossmaker/visuals/lava/rbm_lava_single.gd"), "lava_awakened": preload("res://src/bossmaker/visuals/lava/rbm_lava_single.gd"), "hero_boss": preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_single.gd"), "hero_boss_awakened": preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_single.gd"), "plush": preload("res://src/bossmaker/visuals/plush/rbm_plush_single.gd"), "plush_awakened": preload("res://src/bossmaker/visuals/plush/rbm_plush_single.gd"), "gentleman":preload("res://src/bossmaker/visuals/rbm_gentleman_single.gd"),"gentleman_awakened":preload("res://src/bossmaker/visuals/rbm_gentleman_single.gd"),"astronaut":preload("res://src/bossmaker/visuals/rbm_astronaut_single.gd"),"astronaut_awakened":preload("res://src/bossmaker/visuals/rbm_astronaut_single.gd"),"golem":preload("res://src/bossmaker/visuals/rbm_golem_single_punch.gd"),"wolf":preload("res://src/bossmaker/visuals/rbm_wolf_single_bite.gd"),"knight":preload("res://src/bossmaker/visuals/rbm_knight_single_slash.gd"),"slime":preload("res://src/bossmaker/visuals/rbm_slime_single_punch.gd"),"dragon":preload("res://src/bossmaker/visuals/rbm_dragon_single.gd"),"dragon_awakened":preload("res://src/bossmaker/visuals/rbm_dragon_awakened_single.gd"),"ghost":preload("res://src/bossmaker/visuals/rbm_ghost_single.gd"),"musha":preload("res://src/bossmaker/visuals/rbm_musha_single.gd"),"musha_awakened":preload("res://src/bossmaker/visuals/rbm_musha_awakened_single.gd")}
const BOSS_ALL_PRESENTATIONS={"clock": preload("res://src/bossmaker/visuals/clock/rbm_clock_all.gd"), "clock_awakened": preload("res://src/bossmaker/visuals/clock/rbm_clock_all.gd"), "lion": preload("res://src/bossmaker/visuals/lion/rbm_lion_all.gd"), "lion_awakened": preload("res://src/bossmaker/visuals/lion/rbm_lion_all.gd"), "flower": preload("res://src/bossmaker/visuals/flower/rbm_flower_all.gd"), "flower_awakened": preload("res://src/bossmaker/visuals/flower/rbm_flower_all.gd"), "lava": preload("res://src/bossmaker/visuals/lava/rbm_lava_all.gd"), "lava_awakened": preload("res://src/bossmaker/visuals/lava/rbm_lava_all.gd"), "hero_boss": preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_all.gd"), "hero_boss_awakened": preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_all.gd"), "plush": preload("res://src/bossmaker/visuals/plush/rbm_plush_all.gd"), "plush_awakened": preload("res://src/bossmaker/visuals/plush/rbm_plush_all.gd"), "gentleman":preload("res://src/bossmaker/visuals/rbm_gentleman_all.gd"),"gentleman_awakened":preload("res://src/bossmaker/visuals/rbm_gentleman_all.gd"),"astronaut":preload("res://src/bossmaker/visuals/rbm_astronaut_all.gd"),"astronaut_awakened":preload("res://src/bossmaker/visuals/rbm_astronaut_all.gd"),"golem":preload("res://src/bossmaker/visuals/rbm_golem_ground_slam.gd"),"wolf":preload("res://src/bossmaker/visuals/rbm_wolf_pack_rush.gd"),"knight":preload("res://src/bossmaker/visuals/rbm_knight_wide_slash.gd"),"slime":preload("res://src/bossmaker/visuals/rbm_slime_splash.gd"),"dragon":preload("res://src/bossmaker/visuals/rbm_dragon_all.gd"),"dragon_awakened":preload("res://src/bossmaker/visuals/rbm_dragon_all.gd"),"ghost":preload("res://src/bossmaker/visuals/rbm_ghost_all.gd"),"musha":preload("res://src/bossmaker/visuals/rbm_musha_all.gd"),"musha_awakened":preload("res://src/bossmaker/visuals/rbm_musha_awakened_all.gd")}
const BOSS_SUPPORT_PRESENTATIONS={"hero_boss": preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_support.gd"), "hero_boss_awakened": preload("res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_support.gd"), "clock": preload("res://src/bossmaker/visuals/clock/rbm_clock_support.gd"), "clock_awakened": preload("res://src/bossmaker/visuals/clock/rbm_clock_support.gd"), "lion": preload("res://src/bossmaker/visuals/lion/rbm_lion_support.gd"), "lion_awakened": preload("res://src/bossmaker/visuals/lion/rbm_lion_support.gd"), "flower": preload("res://src/bossmaker/visuals/flower/rbm_flower_support.gd"), "flower_awakened": preload("res://src/bossmaker/visuals/flower/rbm_flower_support.gd"), "lava": preload("res://src/bossmaker/visuals/lava/rbm_lava_support.gd"), "lava_awakened": preload("res://src/bossmaker/visuals/lava/rbm_lava_support.gd"), "plush": preload("res://src/bossmaker/visuals/plush/rbm_plush_support.gd"), "plush_awakened": preload("res://src/bossmaker/visuals/plush/rbm_plush_support.gd"), "gentleman":preload("res://src/bossmaker/visuals/rbm_gentleman_support.gd"),"gentleman_awakened":preload("res://src/bossmaker/visuals/rbm_gentleman_support.gd"),"astronaut":preload("res://src/bossmaker/visuals/rbm_astronaut_support.gd"),"astronaut_awakened":preload("res://src/bossmaker/visuals/rbm_astronaut_support.gd"),"golem":preload("res://src/bossmaker/visuals/rbm_golem_support.gd"),"wolf":preload("res://src/bossmaker/visuals/rbm_wolf_support.gd"),"knight":preload("res://src/bossmaker/visuals/rbm_knight_support.gd"),"slime":preload("res://src/bossmaker/visuals/rbm_slime_support.gd"),"dragon":preload("res://src/bossmaker/visuals/rbm_dragon_support.gd"),"dragon_awakened":preload("res://src/bossmaker/visuals/rbm_dragon_support.gd"),"ghost":preload("res://src/bossmaker/visuals/rbm_ghost_support.gd"),"musha":preload("res://src/bossmaker/visuals/rbm_musha_support.gd"),"musha_awakened":preload("res://src/bossmaker/visuals/rbm_musha_support.gd")}
var _hero_fire: Node2D
var _hero_finish := false
var _hero_elapsed := -1.0
var _hero_shake := Vector2.ZERO
var _butler_ice: Node2D
var _butler_finish := false
var _butler_elapsed := -1.0
var _butler_shake := Vector2.ZERO
var _healer_lightning: Node2D
var _healer_finish := false
var _healer_elapsed := -1.0
var _healer_shake := Vector2.ZERO
## Samurai-only pose and IAI wind; reads the presentation state.
var _samurai_stance: Node2D
var _samurai_wind: Node2D
var _samurai_wind_block: Node2D
var _samurai_finish := false
var _samurai_elapsed := -1.0
var _samurai_shake := Vector2.ZERO
const SAMURAI_WIND_BLOCK_DURATION := 0.35
const SAMURAI_WIND_PAUSE := 0.13
const SAMURAI_WIND_START_DELAY := SAMURAI_WIND_BLOCK_DURATION + SAMURAI_WIND_PAUSE
const SAMURAI_AFTERMATH_CUE_FRACS := [0.0, 0.32, 0.62, 0.85]
const SAMURAI_AFTERMATH_CUE_GAINS := [-6.0, -11.0, -16.0, -22.0]
## Tank support indicators read resolved presentation state only.
var _tank_state: Node2D
var _tank_hammer: Node2D
var _tank_impact_frame: Node2D
var _tank_finish := false
var _tank_elapsed := -1.0
var _tank_shake := Vector2.ZERO
## 当たった瞬間に止める長さ(秒)。この間 TankHammer.age は IMPACT_MOMENT のまま。tank専用の分岐でのみ使う——他の必殺技には影響しない。
const TANK_HITSTOP_DURATION := 0.12
## 止まっている間に、割れ目の出だしがのびきるまで
const TANK_OPENING := 0.05
## 当たった時に戦場ごと沈んで戻る動き（最初のずれ px と、おさまるまでの秒）と、爆発の揺れの強さ（px）
const TANK_JOLT := 10.0
const TANK_JOLT_TIME := 0.30
const TANK_TREMBLE := 6.0
var _tank_camera: RefCounted
## ハンマーが地面に当たった後か・止めた長さ
var _tank_struck := false
var _tank_held := 0.0
## 止まっている間の、ボスの小さな震え
var _tank_rattle := Vector2.ZERO
## ほかの列の地面へ歩いて行った味方の、地面の縦のずれ（足元の影が、元の列に残らないように。跳んだ高さは入れない）
var ground_shift := {}

## 覚醒(Awakening)の再生専用状態。演出内容そのものはボス固有(コード設計方針参照)。
## 覚醒対応の4体(竜・朽ちた機械武者・宇宙飛行士・異形紳士)は _play_awakening_entry() で
## それぞれ専用の覚醒演出へ振り分ける。専用演出を持たないボスの覚醒が再生された場合だけ、
## rbm_boss_awakening_transform.gd(仮の最小限表現、同ファイル冒頭のコメント参照)を使う。
var _awakening_transform: Node2D
var _awakened_appearance_applied := false

var _battle: Variant
var _appearance_id := ""
var _visuals: Dictionary = {}
var _homes: Dictionary = {}
var _poses: Dictionary = {}
var _asset_ids: Dictionary = {}
var _party_keys: Array[String] = []
var _state: Dictionary = {}
var _entry: Dictionary = {}
var _skill: Dictionary = {}
var _profile: Dictionary = {}
var _actor := ""
var _targets: Array[String] = []
var _counters: Array[String] = []
var _guards: Array[String] = []
var _playing := false
var _phase := "idle"
var _progress := 0.0
var _tween: Tween
var _layout_pending := false
var _effects: Control
var _canvas: CanvasItem
var _motion_offset := Vector2.ZERO
var _guard_offsets: Dictionary = {}
var _counter_offsets: Dictionary = {}

func _init() -> void:
	custom_minimum_size = Vector2(420, 230)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true

func _ready() -> void:
	_sound = Sound.for_owner(self)
	_effects = Control.new()
	_effects.name = "MotionEffects"
	_effects.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effects.z_index = 10
	add_child(_effects)
	_effects.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_effects.draw.connect(_draw_effects)
	_hero_fire = HeroFire.new()
	_hero_fire.z_index = 80
	_hero_fire.visible = false
	add_child(_hero_fire)
	_butler_ice = ButlerIce.new()
	_butler_ice.z_index = 80
	_butler_ice.visible = false
	add_child(_butler_ice)
	_healer_lightning = HealerLightning.new()
	_healer_lightning.z_index = 80
	_healer_lightning.visible = false
	add_child(_healer_lightning)
	_samurai_stance = preload("res://src/bossmaker/visuals/rbm_samurai_stance.gd").new()
	_samurai_stance.stage = self
	add_child(_samurai_stance)
	_samurai_wind = SamuraiWind.new()
	_samurai_wind.z_index = 80
	_samurai_wind.visible = false
	add_child(_samurai_wind)
	_samurai_wind_block = SamuraiWindBlock.new()
	_samurai_wind_block.z_index = 80
	_samurai_wind_block.visible = false
	add_child(_samurai_wind_block)
	_tank_state = preload("res://src/bossmaker/visuals/rbm_tank_state.gd").new()
	_tank_state.stage = self
	add_child(_tank_state)
	_tank_hammer = TankHammer.new()
	_tank_hammer.z_index = 80
	_tank_hammer.visible = false
	add_child(_tank_hammer)
	_tank_impact_frame = TankHammerImpactFrame.new()
	# 床の土ぼこりなので、キャラの手前・HUD の後ろ
	_tank_impact_frame.z_index = 12
	_tank_impact_frame.visible = false
	add_child(_tank_impact_frame)
	_awakening_transform = AwakeningTransform.new()
	_awakening_transform.z_index = 90
	_awakening_transform.visible = false
	add_child(_awakening_transform)
	_dragon_aura = DragonAura.new()
	add_child(_dragon_aura)
	_dragon_aura.configure(self)
	_musha_aura = MushaAura.new()
	add_child(_musha_aura)
	_musha_aura.configure(self)
	_astronaut_aura = AstronautAura.new()
	add_child(_astronaut_aura)
	_astronaut_aura.configure(self)
	_gentleman_aura = GentlemanAura.new()
	add_child(_gentleman_aura)
	_gentleman_aura.configure(self)
	_gentleman_impacts = GentlemanImpacts.new()
	add_child(_gentleman_impacts)
	_gentleman_impacts.configure(self)
	_presentation_warmup = PresentationWarmup.new()
	add_child(_presentation_warmup)
	_presentation_warmup.configure(self)
	_ally_auras = AllyAwakeningAuras.new()
	_ally_auras.name = "AllyAwakeningAuras"
	add_child(_ally_auras)
	_ally_auras.configure(self)
	_damage_numbers = DamageNumbers.new()
	_damage_numbers.name = "DamageNumbers"
	_damage_numbers.stage = self
	add_child(_damage_numbers)
	impact.connect(_show_damage_numbers)
	visibility_changed.connect(func(): if not is_visible_in_tree(): _damage_numbers.clear())
	set_process(_waiting_script != null)
	resized.connect(_layout_actors)
	_layout_actors()

func configure(battle: Variant, appearance_id: String = "") -> void:
	if battle == null:
		cancel()
		if is_instance_valid(_damage_numbers): _damage_numbers.clear()
		if is_instance_valid(_ally_auras): _ally_auras.clear()
		return
	if is_instance_valid(_samurai_stance): _samurai_stance.resume()
	if is_instance_valid(_tank_state): _tank_state.resume()
	var keys: Array[String] = []
	for unit in battle.party:
		if keys.size() < 4:
			keys.append(str(unit.id))
	if _battle == battle and _appearance_id == appearance_id and keys == _party_keys and not _visuals.is_empty():
		return
	cancel()
	if is_instance_valid(_damage_numbers): _damage_numbers.clear()
	if is_instance_valid(_ally_auras): _ally_auras.clear()
	for visual in _visuals.values():
		if is_instance_valid(visual):
			remove_child(visual)
			visual.queue_free()
	_visuals.clear()
	_homes.clear()
	_poses.clear()
	_asset_ids.clear()
	_battle = battle
	_appearance_id = appearance_id
	_party_keys = keys
	for unit in battle.party:
		if not _party_keys.has(str(unit.id)):
			continue
		_add_actor(str(unit.id), str(unit.character_id))
	_add_actor("boss", Assets.boss_asset(appearance_id))
	_layout_actors()
	_refresh_musha_ink()
	if is_instance_valid(_tank_state): _tank_state.refresh()
	if is_instance_valid(_samurai_stance): _samurai_stance.refresh()
	_queue_visual_redraw()

## 戦闘を始める前の画面(Creator の最終確認・クリアチェックの確認・挑戦のボスの確認)から呼ぶ(QA-06)。
## この戦闘の演出の素材を、戦闘画面を開く前から裏で読み込み始める(rbm_presentation_warmup.gd)。
## 武者のオーラの背景の写しも、ここで用意する(rbm_musha_aura.gd。覚醒の始まりで GPU から読み出さないため)。
func prepare_presentations(definition: Dictionary, appearance_id: String, time_of_day: String = "night") -> void:
	if is_instance_valid(_presentation_warmup):
		_presentation_warmup.prepare(definition, appearance_id)
	if is_instance_valid(_musha_aura):
		_musha_aura.prepare_background(definition, appearance_id, time_of_day)

## 戦闘を出る時・確認画面を離れる時に呼ぶ。事前読み込みで持っていた素材を手放す。
func release_presentations() -> void:
	if is_instance_valid(_damage_numbers): _damage_numbers.clear()
	if is_instance_valid(_tank_state): _tank_state.release()
	if is_instance_valid(_samurai_stance): _samurai_stance.release()
	if is_instance_valid(_presentation_warmup):
		_presentation_warmup.release()
	if is_instance_valid(_musha_aura):
		_musha_aura.release_background()

## 朽ちた機械武者のときだけ、墨の層(常時オーラ・技の墨)と待機中の本体(コマ描画の静止姿)を置く。
## 別のボスへ替わったら片付ける。武者の演出(rbm_musha_*_presentation / awakening)は musha_ink_director() で受け取る。
func _refresh_musha_ink() -> void:
	var boss_visual: Control = _visuals.get("boss")
	if Assets.boss_asset(_appearance_id) != "musha" or not is_instance_valid(boss_visual):
		_dispose_musha_ink()
		return
	if is_instance_valid(_musha_ink) and is_instance_valid(_musha_idle) and _musha_idle.get("_boss") == boss_visual:
		return
	_dispose_musha_ink()
	_musha_ink = MushaInk.new()
	_musha_ink.setup(self, Color.WHITE)
	_musha_idle = MushaIdleBody.new()
	_musha_idle.setup(self, _musha_ink)

func _dispose_musha_ink() -> void:
	if is_instance_valid(_musha_idle):
		_musha_idle.dispose()
	if is_instance_valid(_musha_ink):
		_musha_ink.dispose()
	_musha_idle = null
	_musha_ink = null

func musha_ink_director() -> Node:
	return _musha_ink if is_instance_valid(_musha_ink) else null

func _add_actor(key: String, asset_id: String) -> void:
	var visual: Control
	if ResourceLoader.exists(ACTOR_SCRIPT):
		var script_path := ACTOR_SCRIPT
		if asset_id in ["plush", "plush_awakened"]:
			script_path = "res://src/bossmaker/visuals/plush/rbm_plush_visual.gd"
		elif asset_id in ["hero_boss", "hero_boss_awakened"]:
			script_path = "res://src/bossmaker/visuals/hero_boss/rbm_hero_boss_visual.gd"
		elif asset_id in ["lion", "lion_awakened"]:
			script_path = "res://src/bossmaker/visuals/lion/rbm_lion_visual.gd"
		elif asset_id in ["flower", "flower_awakened"]:
			script_path = "res://src/bossmaker/visuals/flower/rbm_flower_visual.gd"
		elif asset_id in ["lava", "lava_awakened"]:
			script_path = "res://src/bossmaker/visuals/lava/rbm_lava_visual.gd"
		elif asset_id in ["clock", "clock_awakened"]:
			script_path = "res://src/bossmaker/visuals/clock/rbm_clock_visual.gd"
		var script: Script = load(script_path)
		visual = script.new() as Control
	else:
		visual = Control.new()
	visual.name = "Actor_" + key
	visual.z_index = 1 if key == "boss" else 2
	visual.mouse_filter = Control.MOUSE_FILTER_STOP
	visual.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	visual.gui_input.connect(func(event: InputEvent):
		if _playing:
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if key == "boss": boss_clicked.emit()
			else: ally_clicked.emit(int(key))
	)
	add_child(visual)
	_visuals[key] = visual
	_asset_ids[key] = asset_id
	_poses[key] = 0
	if visual.has_method("setup"):
		visual.call("setup", asset_id, Assets.display_height(asset_id) if not asset_id.is_empty() else 150.0)
		if asset_id == "hero":
			var sword := HeroSword.new()
			sword.scale = Vector2.ONE * float(visual.get("_pixel_scale"))
			sword.z_index = 1
			visual.add_child(sword)
			var aura := preload("res://src/bossmaker/visuals/rbm_hero_sword_aura.gd").new()
			visual.add_child(aura)
			aura.setup(self,key)

func _layout_actors() -> void:
	if _playing:
		_layout_pending = true
		return
	_layout_pending = false
	if has_meta("fullscreen_formation"):
		var positions := [Vector2(430,525),Vector2(275,490),Vector2(430,405),Vector2(275,370)]
		for index in range(_party_keys.size()):
			_place_foot(_party_keys[index],positions[index])
		_place_foot("boss",Vector2(780,474))
		_queue_visual_redraw()
		return
	var safe_size := Vector2(maxf(size.x, 420.0), maxf(size.y, 230.0))
	var spacing := minf(78.0, safe_size.x * 0.135)
	var row_width := spacing * maxf(float(_party_keys.size() - 1), 0.0)
	var first_x := safe_size.x * 0.30 - row_width * 0.5
	for index in range(_party_keys.size()):
		var key := _party_keys[index]
		_place_foot(key, Vector2(first_x + spacing * index, safe_size.y - 15.0 - (index % 2) * 5.0))
	var boss_x := safe_size.x * 0.80
	var boss_visual: Control = _visuals.get("boss")
	if is_instance_valid(boss_visual) and boss_visual.has_method("all_pose_bounds"):
		var bounds: Rect2 = boss_visual.all_pose_bounds()
		var right_extent: float = bounds.end.x - boss_visual.foot_position().x
		# Preserve the sprite's size and reserve its longest pose plus hit recoil.
		boss_x = minf(boss_x, safe_size.x - right_extent - 16.0)
	_place_foot("boss", Vector2(boss_x, safe_size.y - 45.0))
	_queue_visual_redraw()

func _place_foot(key: String, foot: Vector2) -> void:
	if not _visuals.has(key):
		return
	var visual: Control = _visuals[key]
	var local_foot := Vector2.ZERO
	if visual.has_method("foot_position"):
		local_foot = visual.call("foot_position")
	visual.position = (foot - local_foot).round()
	_homes[key] = visual.position

func set_state(snapshot: Dictionary) -> void:
	if _playing and is_instance_valid(_sound):
		var previous: Dictionary = _state.get("party", {})
		var incoming: Dictionary = snapshot.get("party", {})
		for key in incoming:
			if previous.has(key) and int(previous[key].get("hp", 0)) > 0 and int(incoming[key].get("hp", 0)) <= 0:
				_sound.play_sound("down", -4)
				break
	_state = snapshot.duplicate(true)
	for key in _visuals:
		var unit := _unit_state(str(key))
		var visual: Control = _visuals[key]
		visual.modulate.a = 0.38 if bool(unit.get("is_downed", false)) else 1.0
	if not _playing:
		_sync_boss_appearance()
		_reset_actors()
	if is_instance_valid(_ally_auras): _ally_auras.sync()
	_queue_visual_redraw()

## Starts playback and returns immediately; impact and finished are the only
## sequencing contract. A cancelled entry never emits either signal afterwards.
func play_entry(entry: Dictionary, skill: Dictionary = {}) -> void:
	cancel()
	_damage_numbers_shown = false
	_damage_hits_shown = false
	_multi.clear()
	_entry = entry.duplicate(true)
	# 覚醒(Awakening)は通常の攻撃/防御/支援スキルと異なり、skill_id・target・
	# kindを一切持たない独立したログentry(RBMBattle._maybe_trigger_
	# awakening()参照)——windup/travel/strikeの汎用チェーンを一切経由せず、
	# 専用の再生経路のみを使う。
	if str(_entry.get("action", "")) == "awakening":
		_play_awakening_entry()
		return
	_skill = skill.duplicate(true)
	_profile = Motions.profile(_entry, _skill)
	_actor = str(_entry.get("actor", "boss"))
	if str(_profile["kind"]) == "normal" and str(_asset_ids.get(_actor, "")) in ["butler", "healer"]:
		_profile["advance"] = 0.0
	_targets = _entry_targets()
	# 味方の覚醒（2026-10-24）: Codex の発動演出（rbm_ally_awakening_presentation.gd）。
	if _entry.get("action", "") == "skill" and (str(_skill.get("effect", "")) == RBMDataLoader.AWAKENING_EFFECT or _entry.has("awakening_multiplier")) and _visuals.has(_actor) and AllyAwakening.has_presentation(str(_asset_ids.get(_actor, ""))):
		_start_dedicated(AllyAwakening, str(_asset_ids.get(_actor, "")), "awakening_ally")
		return
	var normal = ATTACK_PRESENTATIONS.get(str(_asset_ids.get(_actor, "")))
	if normal != null and _entry.get("action", "") == "attack" and _profile["kind"] == "normal" and _targets == ["boss"]:
		_start_dedicated(normal, str(_asset_ids[_actor]), "normal")
		return
	var dedicated: Dictionary = SKILL_PRESENTATIONS.get(str(_entry.get("skill_id", "")), {})
	if not dedicated.is_empty() and _entry.get("action", "") == "skill" and str(_asset_ids.get(_actor, "")) == dedicated["actor"] and _profile["kind"] == dedicated["kind"] and (not _targets.is_empty() or bool(dedicated.get("allow_empty_targets", false))):
		_start_dedicated(dedicated["script"], str(dedicated["actor"]), str(dedicated["kind"]))
		return
	_hero_finish = str(_entry.get("skill_id", "")) == "hero_burst_slash" and str(_asset_ids.get(_actor, "")) == "hero" and str(_profile["kind"]) == "fire_burst" and _targets.has("boss")
	if _hero_finish:
		_profile["advance"] = 0.0
	_butler_finish = str(_entry.get("skill_id", "")) == "butler_grand_ice" and str(_asset_ids.get(_actor, "")) == "butler" and str(_profile["kind"]) == "ice_grand" and _targets.has("boss")
	if _butler_finish:
		_profile["advance"] = 0.0
	_healer_finish = str(_entry.get("skill_id", "")) == "healer_shock" and str(_asset_ids.get(_actor, "")) == "healer" and str(_profile["kind"]) == "lightning" and _targets.has("boss")
	if _healer_finish:
		_profile["advance"] = 0.0
	_counters = _counter_targets()
	_samurai_finish = _actor == "boss" and not _counters.is_empty() and str(_asset_ids.get(_counters[0], "")) == "samurai"
	if _samurai_finish and is_instance_valid(_samurai_stance): _samurai_stance.begin_counter(_counters[0])
	# Unlike the other finishes, the hammer smash keeps a nonzero advance:
	# the tank must physically walk into melee range using the same generic
	# windup/travel slide every melee skill already uses (see _travel_progress).
	_tank_finish = str(_entry.get("skill_id", "")) == "tank_hammer_smash" and str(_asset_ids.get(_actor, "")) == "tank" and str(_profile["kind"]) == "hammer_smash" and _targets.has("boss")
	_guards.clear()
	_guard_offsets.clear()
	_counter_offsets.clear()
	if _actor == "boss" and not _entry.has("hits"):
		for key in _targets:
			var protected_id := int(_unit_state(key).get("protecting_ally_id", -1))
			if protected_id >= 0 and str(_entry.get("visual_original_target", key)) == str(protected_id) and str(protected_id) != key:
				_guards.append(key)
	for key in _guards:
		_guard_offsets[key] = _foot(str(_unit_state(key).get("protecting_ally_id", -1))) + Vector2(44, -4) - _foot(key)
	_motion_offset = Vector2(float(_profile["advance"]) * (-1.0 if _actor == "boss" else 1.0), 0)
	if str(_profile["kind"]) == "protect" and not _targets.is_empty():
		_motion_offset = _foot(_targets[0]) + Vector2(44, -4) - _foot(_actor)
	elif float(_profile["advance"]) > 0.0 and not _is_supportive() and not _targets.is_empty():
		var target_key := _targets[0]
		var target_foot := _foot(target_key) + Vector2(_guard_offsets.get(target_key, Vector2.ZERO))
		var range_offset := Vector2(_engagement_distance(), 0) if _actor == "boss" else Vector2(-_engagement_distance(), 0)
		_motion_offset = target_foot + range_offset - _foot(_actor)
	if _tank_finish:
		_motion_offset = TankHammerMotion.landing(_foot("boss")) - _foot(_actor)
		_visuals[_actor].z_index = 4
	for key in _counters:
		_counter_offsets[key] = _foot("boss") + (_motion_offset if _actor == "boss" else Vector2.ZERO) - Vector2(maxf(95, _engagement_distance() - 20), 0) - _foot(key)
		_visuals[key].z_index = 4
	for key in _guards:
		_visuals[key].z_index = 4
	var boss_support = BOSS_SUPPORT_PRESENTATIONS.get(str(_asset_ids.get(_actor,"")))
	if boss_support != null and _actor == "boss" and _targets == ["boss"] and str(_entry.get("action","")) == "skill" and str(_skill.get("effect","")) in ["heal","self_heal","buff_atk_self","atk_self_buff"]:
		_start_dedicated(boss_support, str(_asset_ids.get(_actor,"")), "support")
		return
	var boss_all = BOSS_ALL_PRESENTATIONS.get(str(_asset_ids.get(_actor,"")))
	if boss_all != null and _actor == "boss" and not _targets.is_empty() and str(_entry.get("action","")) in ["attack","skill"] and str(_profile["kind"]) == "boss_all":
		_start_dedicated(boss_all, str(_asset_ids.get(_actor,"")), "all")
		return
	var boss_single = BOSS_SINGLE_PRESENTATIONS.get(str(_asset_ids.get(_actor,"")))
	if boss_single != null and _actor == "boss" and _targets.size() == 1 and not _entry.has("hits") and str(_entry.get("action","")) in ["attack","skill"] and str(_profile["kind"]) in ["normal","boss_single"]:
		_start_dedicated(boss_single, str(_asset_ids.get(_actor,"")), "single")
		return
	_playing = true
	_play_se("cast")
	_phase = "windup"
	_progress = 0.0
	_pose(_actor, int(_profile["windup_pose"]))
	_tween = create_tween()
	_tween.tween_method(_windup_progress, 0.0, 1.0, float(_profile["windup"]))
	_tween.tween_callback(_release)
	_tween.tween_method(_travel_progress, 0.0, 1.0, float(_profile["travel"]))
	if _butler_finish:
		# 何回も当たる攻撃（2026-12-02）: 着弾の音だけをここで鳴らし、命中（合計の数字）は氷が砕ける時（_butler_finish_progress）。
		# 閉じ込める・ひびの小さな数字はエフェクト（party_fx_butler_grand.gd の hits()）が出す
		_tween.tween_callback(_play_se.bind("impact"))
		_tween.tween_method(_butler_finish_progress, 0.0, 2.4, 2.4)
		_tween.tween_callback(_finish)
		return
	if _tank_finish:
		# Keep the presenter on this entry until every finish layer has ended.
		# The leap and the swing end together at the contact (_tank_hitstop_begin:
		# the damage number, the boss' hit pose and the sounds all belong to it);
		# then everything holds still for a moment except the blow itself, and the
		# explosion runs to the end.
		_tween.tween_method(_tank_finish_progress, 0.0, TankHammer.IMPACT_MOMENT, TankHammer.IMPACT_MOMENT)
		_tween.tween_callback(_tank_hitstop_begin)
		_tween.tween_method(_tank_hitstop_progress, 0.0, TANK_HITSTOP_DURATION, TANK_HITSTOP_DURATION)
		_tween.tween_callback(_tank_hitstop_end)
		_tween.tween_method(_tank_finish_progress, TankHammer.IMPACT_MOMENT, TankHammer.TOTAL_DURATION, TankHammer.TOTAL_DURATION - TankHammer.IMPACT_MOMENT)
		_tween.tween_callback(_finish)
		return
	_tween.tween_callback(_strike)
	if _hero_finish:
		# Keep the presenter on this entry until every finish layer has ended.
		_tween.tween_method(_hero_finish_progress, 0.0, 2.1, 2.1)
		_tween.tween_callback(_finish)
		return
	if _healer_finish:
		# Keep the presenter on this entry until every finish layer has ended.
		_tween.tween_method(_healer_finish_progress, 0.0, 0.85, 0.85)
		_tween.tween_callback(_finish)
		return
	if _samurai_finish:
		# Keep the presenter on this entry until every finish layer has ended.
		var samurai_total: float = SAMURAI_WIND_START_DELAY + SamuraiWind.AFTERMATH_START + SamuraiWind.AFTERMATH_DURATION + 0.05
		_tween.tween_method(_samurai_finish_progress, 0.0, samurai_total, samurai_total)
		_tween.tween_callback(_finish)
		return
	_tween.tween_interval(0.10)
	if not _counters.is_empty():
		_tween.tween_method(_counter_progress, 0.0, 1.0, 0.20)
		_tween.tween_callback(_counter_impact)
		_tween.tween_interval(0.10)
	_tween.tween_method(_recovery_progress, 0.0, 1.0, float(_profile["recovery"]))
	_tween.tween_callback(_finish)

## QA-06: 専用の演出を始める境界。その演出が宣言した素材(warm_paths())を読み終えていれば、すぐに始める。
## 読み終えていなければ、ここで待つ(固定の時間ではなく、読み終えるまで)。待つ間もこの行動は再生中のままなので、
## presenter はこの行動の impact/finished を待ち、HP の表示・次の行動・ターンの終わり・覚醒の後の処理・別の
## 演出は先へ進まない(映像だけが遅れて追いかける形にしない)。読み込みは裏のスレッドで、足りない素材を事前
## 読み込みの順の先頭へ回して行う(メインスレッドを止めない)。武者の覚醒は、オーラの背景の写しも条件にする。
func _start_dedicated(script: Script, asset_id: String, kind: String) -> void:
	if _dedicated_ready(script, asset_id, kind):
		_begin_dedicated(script)
		return
	_waiting_script = script
	_waiting_asset = asset_id
	_waiting_kind = kind
	_waiting_seen_ready = false
	_playing = true
	_phase = "waiting"
	set_process(true)

func _begin_dedicated(script: Script) -> void:
	_skill_presentation = script.new()
	add_child(_skill_presentation)
	# 共通の効果の絵（待っている間に描いた物）を消す。専用の演出の間は _draw_effects が何も描かない（2026-11-19）
	if is_instance_valid(_effects):
		_effects.queue_redraw()
	_tween = _skill_presentation.play(self)

func _dedicated_ready(script: Script, asset_id: String, kind: String) -> bool:
	var ready := true
	if is_instance_valid(_presentation_warmup) and not _presentation_warmup.ensure(script, asset_id, kind).is_empty():
		ready = false
	if kind == "awakening" and is_instance_valid(_musha_aura) and not _musha_aura.background_ready():
		ready = false
	return ready

## 待っている演出の素材を毎フレーム確かめる(待っている間だけ動く)。
func _process(_delta: float) -> void:
	if _waiting_script == null:
		set_process(false)
		return
	if not _dedicated_ready(_waiting_script, _waiting_asset, _waiting_kind):
		_waiting_seen_ready = false
		return
	# 揃ったのを見たフレームでは始めない(読み終えた画像の GPU への転送を、演出の最初のフレームに重ねない)。
	if not _waiting_seen_ready:
		_waiting_seen_ready = true
		return
	var script := _waiting_script
	_clear_waiting()
	_begin_dedicated(script)

func _clear_waiting() -> void:
	_waiting_script = null
	_waiting_asset = ""
	_waiting_kind = ""
	_waiting_seen_ready = false
	set_process(false)

func cancel() -> void:
	_clear_waiting()
	_clear_skill_presentation()
	_clear_hero_finish()
	_clear_butler_finish()
	_clear_healer_finish()
	_clear_samurai_finish()
	_clear_tank_finish()
	_clear_awakening_transform()
	if is_instance_valid(_sound): _sound.stop_all()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_playing = false
	_phase = "idle"
	_progress = 0.0
	_entry = {}
	_skill = {}
	_profile = {}
	_multi.clear()
	_targets.clear()
	_counters.clear()
	_guards.clear()
	_sync_boss_appearance()
	_reset_actors()
	_queue_visual_redraw()

func is_playing() -> bool:
	return _playing

## 今の行動の動きの速さ（表示専用。勝利演出のとどめのスローが使う）。今の行動の Tween にだけ掛け、ゲーム全体の
## 時間（Engine.time_scale）・戦闘の状態・次の行動には触れない。1.0 で元の速さ。
func set_motion_speed(scale: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.set_speed_scale(maxf(0.01, scale))
	if is_instance_valid(_damage_numbers):
		_damage_numbers.time_scale = maxf(0.01, scale)

## impact(命中の確定)で、その出来事の数字を1回だけ出す(同じ行動で impact が重ねて来ても1回)。
## カウンターの前に仲間の数字を出していれば、ここではボスへの反撃の数字だけを出す。
func _show_damage_numbers(entry: Dictionary) -> void:
	if _damage_numbers_shown or not show_damage_numbers or not is_instance_valid(_damage_numbers):
		return
	_damage_numbers_shown = true
	_damage_numbers.show_entry(entry, _skill, _battle, "reflected" if _damage_hits_shown else "all", {} if _damage_hits_shown else _multi_rest())

## カウンターがある時、ボスの攻撃が仲間に当たった瞬間(_strike())に、防いでいない仲間の数字だけを出す。
func _show_damage_numbers_before_counter() -> void:
	if _damage_hits_shown or _damage_numbers_shown or not show_damage_numbers or not is_instance_valid(_damage_numbers):
		return
	_damage_hits_shown = true
	_damage_numbers.show_entry(_entry, _skill, _battle, "hits", _multi_rest())

## 何回も当たる攻撃（2026-10-23 ユーザーの決定）: 1回の行動で決まったダメージを、演出の当たりの回数に分けて見せる
## （表示だけ。戦闘の計算・記録・次の行動は変えない）。演出は play() で、最後の一撃（_strike()）より前の当たりの
## 演出の時刻を相手ごとに渡し、_advance(t) で advance_multi_hit(t) を呼ぶ。当たるたびに、その回の分を小さな数字で出し、
## その分だけ HP を減らした表示を出す（partial_hits）。最後の一撃で、残りの分の小さな数字と合計の数字を出す。
## hits: {相手のキー: [演出の時刻, ...]}。final_share: 最後の一撃が受け持つ割合（残りを途中の当たりで同じだけ分ける）。
## ダメージの無い相手（防いだ・回復など）は対象にしない。
func begin_multi_hit(hits: Dictionary, final_share := 0.4) -> void:
	_multi.clear()
	var amounts := _damage_amounts()
	for key in hits:
		var times: Array = (hits[key] as Array).duplicate()
		times.sort()
		var amount := int(amounts.get(str(key), 0))
		if times.is_empty() or amount <= 0:
			continue
		_multi[str(key)] = {"times": times, "parts": split_amount(amount, times.size(), final_share), "next": 0, "landed": 0, "amount": amount}

## 演出の時刻 t までの途中の当たりを順に出す（毎フレーム呼ぶ。時刻を飛ばしても1回ずつ出る）。最後の一撃の後は何もしない。
func advance_multi_hit(t: float) -> void:
	if _multi.is_empty() or _damage_numbers_shown or _damage_hits_shown:
		return
	var changed := false
	for key in _multi:
		var m: Dictionary = _multi[key]
		var times: Array = m["times"]
		while int(m["next"]) < times.size() and t >= float(times[int(m["next"])]):
			var part: int = (m["parts"] as Array)[int(m["next"])]
			m["next"] = int(m["next"]) + 1
			if part <= 0:
				continue
			m["landed"] = int(m["landed"]) + part
			changed = true
			if show_damage_numbers and is_instance_valid(_damage_numbers):
				_damage_numbers.show_part(key, part, _damage_numbers.hit_kind(key, _skill, _battle))
	if changed:
		var landed := {}
		for key in _multi:
			if int(_multi[key]["landed"]) > 0:
				landed[key] = int(_multi[key]["landed"])
		partial_hits.emit(_entry, landed)

## ダメージ amount を、途中の当たり small_hits 回と最後の一撃に分ける。途中は同じ重み、最後は final_share。
## 端数は累積で切り捨てるので、全部を足すといつも amount になる（最後の分が端数を受け持つ）。
static func split_amount(amount: int, small_hits: int, final_share: float) -> Array[int]:
	var out: Array[int] = []
	var given := 0
	var share := clampf(final_share, 0.0, 1.0)
	for i in range(small_hits):
		var upto := int(floor(float(amount) * (1.0 - share) * float(i + 1) / float(maxi(1, small_hits))))
		out.append(upto - given)
		given = upto
	out.append(amount - given)
	return out

## 最後の一撃でまだ出していない分 {キー: 残り}（何回も当たる攻撃でない時は空）。
func _multi_rest() -> Dictionary:
	var rest := {}
	for key in _multi:
		rest[key] = int(_multi[key]["amount"]) - int(_multi[key]["landed"])
	return rest

## この行動で相手が受けるダメージ {キー: 量}（防いだ相手・回復・SP 回復は入れない）。
func _damage_amounts() -> Dictionary:
	var out := {}
	if bool(_entry.get("failed", false)) or not str(_entry.get("action", "")) in ["attack", "skill"]:
		return out
	if _entry.has("hits"):
		var hits: Dictionary = _entry["hits"]
		for uid in hits:
			var hit: Dictionary = hits[uid] if hits[uid] is Dictionary else {"target": uid, "amount": hits[uid]}
			if not bool(hit.get("blocked", false)):
				out[str(hit.get("target", uid))] = int(hit.get("amount", 0))
	elif _entry.has("amount") and _entry.has("target") and not bool(_entry.get("blocked", false)):
		var label := "ダメージ" if str(_entry.get("action", "")) == "attack" else str(RBMBattleUiKit.AMOUNT_UNIT_BY_EFFECT.get(str(_skill.get("effect", "")), "ダメージ"))
		if label == "ダメージ":
			out[str(_entry["target"])] = int(_entry["amount"])
	return out

func _queue_visual_redraw() -> void:
	queue_redraw()
	if is_instance_valid(_effects):
		_effects.queue_redraw()

func _windup_progress(value: float) -> void:
	_progress = value
	if _visuals.has(_actor):
		var visual: Control = _visuals[_actor]
		var direction := -1.0 if _actor == "boss" else 1.0
		visual.position = (Vector2(_homes[_actor]) + Vector2(-direction * 3.0 * sin(value * PI), 0)).round()
	_queue_visual_redraw()

func _release() -> void:
	# 強化の輪が出始める瞬間に、上向きの印ものぼり始める（2027-01-01）
	if str(_profile.get("kind", "")) == "boss_buff" and is_instance_valid(_damage_numbers) and show_damage_numbers:
		_damage_numbers.show_boost(_actor, float(_skill.get("buff_multiplier", 1.0)) >= 1.0)
	_play_se("release")
	if not _guards.is_empty(): _sound.play_sound("cover_move", -5)
	_phase = "travel"
	_progress = 0.0
	# 渾身の一撃は、振りかぶったまま跳んで、当たる時に振り下ろす（_tank_move が姿勢を決める）
	if not _tank_finish:
		_pose(_actor, int(_profile["impact_pose"]))
	for key in _guards:
		_pose(key, Motions.Pose.GUARD)

func _travel_progress(value: float) -> void:
	_progress = value
	if _tank_finish:
		_tank_move(value * TankHammerMotion.TRAVEL)
	elif _visuals.has(_actor):
		var visual: Control = _visuals[_actor]
		visual.position = (Vector2(_homes[_actor]) + _motion_offset * value).round()
	for key in _guards:
		var guard_visual: Control = _visuals[key]
		guard_visual.position = (Vector2(_homes[key]) + Vector2(_guard_offsets.get(key, Vector2.ZERO)) * value).round()
	_queue_visual_redraw()
	if _hero_finish and is_instance_valid(_hero_fire):
		_hero_fire.visible = true
		_hero_fire.canvas_size = size
		_hero_fire.flight = value
		_hero_fire.launch_point = _foot(_actor) + Vector2(38, -42)
		_hero_fire.target_point = _foot("boss") + Vector2(0, -90)
		_hero_fire.queue_redraw()

func _hero_finish_progress(elapsed: float) -> void:
	_clear_hero_shake()
	_hero_fire.visible = true
	_hero_fire.age = elapsed
	_hero_fire.flight = -1.0
	_hero_fire.floor_point = _foot("boss")
	_hero_fire.canvas_size = size
	if elapsed >= 0.1 and elapsed < 0.35:
		_recovery_progress((elapsed - 0.1) / 0.25)
	elif elapsed >= 0.35:
		_pose(_actor, Motions.Pose.IDLE)
	_phase = "hero_finish"
	if elapsed < 1.42 or bool(_unit_state("boss").get("is_downed", false)):
		_pose("boss", Motions.Pose.HIT)
	else:
		_pose("boss", Motions.Pose.IDLE)
	if _hero_elapsed < 0.11 and elapsed >= 0.11: _sound.play_sound("fire_move", -4)
	if _hero_elapsed < 0.62 and elapsed >= 0.62: _sound.play_sound("fire_burst", 1)
	_hero_elapsed = elapsed
	if elapsed >= 0.74 and elapsed < 1.0:
		var force := 14.0 * (1.0 - (elapsed - 0.74) / 0.26)
		_hero_shake = (Vector2(sin(elapsed * 144), cos(elapsed * 186)) * force).snapped(Vector2(2, 2))
		for visual in _visuals.values(): visual.position += _hero_shake
		_hero_fire.position = _hero_shake
	_hero_fire.queue_redraw()

func _clear_hero_shake() -> void:
	if _hero_shake != Vector2.ZERO:
		for visual in _visuals.values():
			if is_instance_valid(visual): visual.position -= _hero_shake
	_hero_shake = Vector2.ZERO
	if is_instance_valid(_hero_fire): _hero_fire.position = Vector2.ZERO

func _clear_hero_finish() -> void:
	_clear_hero_shake()
	_hero_finish = false
	_hero_elapsed = -1.0
	if is_instance_valid(_hero_fire):
		_hero_fire.visible = false
		_hero_fire.age = -1.0
		_hero_fire.flight = -1.0

func _butler_finish_progress(elapsed: float) -> void:
	_clear_butler_shake()
	_butler_ice.visible = true
	_butler_ice.age = elapsed
	_butler_ice.floor_point = _foot("boss")
	_butler_ice.canvas_size = size
	if elapsed >= 0.1 and elapsed < 0.35:
		_recovery_progress((elapsed - 0.1) / 0.25)
	elif elapsed >= 0.35:
		_pose(_actor, Motions.Pose.IDLE)
	_phase = "butler_finish"
	if _butler_elapsed < ButlerGrandFx.SHATTER and elapsed >= ButlerGrandFx.SHATTER: _finish_strike()
	if elapsed < ButlerGrandFx.SHATTER + 0.25 or bool(_unit_state("boss").get("is_downed", false)):
		_pose("boss", Motions.Pose.HIT)
	else:
		_pose("boss", Motions.Pose.IDLE)
	if _butler_elapsed < 0.72 and elapsed >= 0.72: _sound.play_sound("ice_burst", 1)
	_butler_elapsed = elapsed
	if elapsed >= 0.72 and elapsed < 0.98:
		var force := 16.0 * (1.0 - (elapsed - 0.72) / 0.26)
		_butler_shake = (Vector2(sin(elapsed * 144), cos(elapsed * 186)) * force).snapped(Vector2(2, 2))
		for visual in _visuals.values(): visual.position += _butler_shake
		_butler_ice.position = _butler_shake
	_butler_ice.queue_redraw()
	_party_finish_step("butler", elapsed, _butler_ice)

## 決め技の途中で出す命中（_strike() と同じ。音は決め技が自分の時刻で鳴らすので、ここでは鳴らさない）
func _finish_strike() -> void:
	_phase = "impact"
	_progress = 0.0
	var supportive := _is_supportive()
	for key in _targets:
		if not supportive and str(_profile["kind"]) != "failed":
			_pose(key, Motions.Pose.HIT)
			_flash(key)
	impact.emit(_entry)
	_queue_visual_redraw()

func _clear_butler_shake() -> void:
	if _butler_shake != Vector2.ZERO:
		for visual in _visuals.values():
			if is_instance_valid(visual): visual.position -= _butler_shake
	_butler_shake = Vector2.ZERO
	if is_instance_valid(_butler_ice): _butler_ice.position = Vector2.ZERO

func _clear_butler_finish() -> void:
	_party_finish_clear()
	_clear_butler_shake()
	_butler_finish = false
	_butler_elapsed = -1.0
	if is_instance_valid(_butler_ice):
		_butler_ice.visible = false
		_butler_ice.age = -1.0

func _healer_finish_progress(elapsed: float) -> void:
	_clear_healer_shake()
	_healer_lightning.visible = true
	_healer_lightning.age = elapsed
	_healer_lightning.floor_point = _foot("boss")
	_healer_lightning.canvas_size = size
	if elapsed >= 0.1 and elapsed < 0.35:
		_recovery_progress((elapsed - 0.1) / 0.25)
	elif elapsed >= 0.35:
		_pose(_actor, Motions.Pose.IDLE)
	_phase = "healer_finish"
	if elapsed < 0.55 or bool(_unit_state("boss").get("is_downed", false)):
		_pose("boss", Motions.Pose.HIT)
	else:
		_pose("boss", Motions.Pose.IDLE)
	if _healer_elapsed < 0.25 and elapsed >= 0.25: _sound.play_sound("lightning_burst", 1)
	_healer_elapsed = elapsed
	if elapsed >= 0.25 and elapsed < 0.40:
		var force := 8.0 * (1.0 - (elapsed - 0.25) / 0.15)
		_healer_shake = (Vector2(sin(elapsed * 144), cos(elapsed * 186)) * force).snapped(Vector2(2, 2))
		for visual in _visuals.values(): visual.position += _healer_shake
		_healer_lightning.position = _healer_shake
	_healer_lightning.queue_redraw()
	_party_finish_step("healer", elapsed, _healer_lightning)

func _clear_healer_shake() -> void:
	if _healer_shake != Vector2.ZERO:
		for visual in _visuals.values():
			if is_instance_valid(visual): visual.position -= _healer_shake
	_healer_shake = Vector2.ZERO
	if is_instance_valid(_healer_lightning): _healer_lightning.position = Vector2.ZERO

func _clear_healer_finish() -> void:
	_party_finish_clear()
	_clear_healer_shake()
	_healer_finish = false
	_healer_elapsed = -1.0
	if is_instance_valid(_healer_lightning):
		_healer_lightning.visible = false
		_healer_lightning.age = -1.0

## The boss's own punch already landed via _strike() (which poses the
## counterer GUARD and sets _phase="counter" without emitting impact, since
## _counters is non-empty). This callback replaces the generic counter/
## recovery/interval sequence entirely: it plays the short "counter
## established" contact flash at the samurai, slides the boss back home
## (mirroring what _recovery_progress does for the other finishes' own
## attacker), then drives the long wind finish, emitting impact/HIT/flash on
## the boss at the moment the big explosion actually lands the reflected hit.
func _samurai_finish_progress(elapsed: float) -> void:
	_clear_samurai_shake()
	var counter_key := str(_counters[0]) if not _counters.is_empty() else ""
	var s_chest := _chest(counter_key) + Vector2(0, 14)
	var s_foot := _foot(counter_key)
	var b_chest := _chest("boss")
	_samurai_wind.canvas_size = size
	_samurai_wind_block.canvas_size = size
	if elapsed < SAMURAI_WIND_BLOCK_DURATION:
		_samurai_wind_block.visible = true
		_samurai_wind_block.age = elapsed
		_samurai_wind_block.origin = s_chest
		_samurai_wind_block.contact_point = s_chest + (b_chest - s_chest).normalized() * 28.0
		_samurai_wind_block.queue_redraw()
	elif _samurai_wind_block.visible:
		_samurai_wind_block.visible = false
	if elapsed >= 0.18 and _samurai_elapsed < 0.18 and counter_key != "":
		_pose(counter_key, Motions.Pose.ULTIMATE_CHARGE)
	if elapsed >= 0.05 and elapsed < 0.30:
		_recovery_progress((elapsed - 0.05) / 0.25)
	elif elapsed >= 0.30 and _visuals.has(_actor):
		_visuals[_actor].position = Vector2(_homes[_actor])
	var wind_age := elapsed - SAMURAI_WIND_START_DELAY
	var prev_wind_age := _samurai_elapsed - SAMURAI_WIND_START_DELAY
	if wind_age >= 0.0:
		_samurai_wind.visible = true
		_samurai_wind.age = wind_age
		_samurai_wind.origin = s_chest
		_samurai_wind.target = b_chest
		_samurai_wind.floor_point = s_foot
		if wind_age >= 0.25 and prev_wind_age < 0.25 and counter_key != "":
			_pose(counter_key, Motions.Pose.ULTIMATE_RELEASE)
		var idle_threshold: float = SamuraiWind.EXPLOSION_START + 0.42
		if wind_age >= idle_threshold and prev_wind_age < idle_threshold and counter_key != "":
			_pose(counter_key, Motions.Pose.IDLE)
		_phase = "samurai_finish"
		if wind_age < SamuraiWind.EXPLOSION_START + 0.6 or bool(_unit_state("boss").get("is_downed", false)):
			_pose("boss", Motions.Pose.HIT)
		else:
			_pose("boss", Motions.Pose.IDLE)
		if is_instance_valid(_sound):
			if prev_wind_age < 0.25 and wind_age >= 0.25: _sound.play_sound("wind_swing", 0)
			if prev_wind_age < 0.28 and wind_age >= 0.28: _sound.play_sound("wind_move", 0)
			if prev_wind_age < SamuraiWind.IMPACT_START and wind_age >= SamuraiWind.IMPACT_START: _sound.play_sound("wind_impact_light", 0)
			if prev_wind_age < SamuraiWind.EXPLOSION_START and wind_age >= SamuraiWind.EXPLOSION_START:
				_sound.play_sound("wind_burst", 1)
				_pose("boss", Motions.Pose.HIT)
				_flash("boss")
				impact.emit(_entry)
			for i in range(SAMURAI_AFTERMATH_CUE_FRACS.size()):
				var cue_time: float = SamuraiWind.AFTERMATH_START + SAMURAI_AFTERMATH_CUE_FRACS[i] * SamuraiWind.AFTERMATH_DURATION
				if prev_wind_age < cue_time and wind_age >= cue_time:
					_sound.play_sound("wind_end", SAMURAI_AFTERMATH_CUE_GAINS[i])
		if wind_age >= SamuraiWind.EXPLOSION_START and wind_age < SamuraiWind.EXPLOSION_START + 0.26:
			var force := 16.0 * (1.0 - (wind_age - SamuraiWind.EXPLOSION_START) / 0.26)
			_samurai_shake = (Vector2(sin(elapsed * 144), cos(elapsed * 186)) * force).snapped(Vector2(2, 2))
			for visual in _visuals.values(): visual.position += _samurai_shake
			_samurai_wind.position = _samurai_shake
		_samurai_wind.queue_redraw()
		_samurai_dash_motion(counter_key, wind_age)
	elif is_instance_valid(_sound) and _samurai_elapsed < 0.0 and elapsed >= 0.0:
		_sound.play_sound("wind_impact_light", 0)
	_samurai_elapsed = elapsed
	_party_finish_step("samurai", elapsed, _samurai_wind)
	# 受け止めの古い風は、エフェクトの「当たった攻撃を風で吸収する」演出に置き換える
	if is_instance_valid(_party_fin) and is_instance_valid(_samurai_wind_block): _samurai_wind_block.visible = false

## 侍のカウンターの動き（2026-12-02 採用。ユーザー「霹靂一閃のように一直線に通り抜けて」）。位置と姿勢だけを変える（戦闘の状態には触れない）。
## 居合の構えで溜める → 一瞬で出発点からボスの足元を通る直線の先へ通り抜け、背を向けて止まる → 納刀 → 跳んで戻る
var _sam_dash_key := ""
var _sam_home_pos := Vector2.ZERO
var _sam_home_foot := Vector2.ZERO
var _sam_ghosts: Array = []
var _sam_hist: Array = []

func _samurai_dash_motion(key: String, w: float) -> void:
	if key == "" or not _visuals.has(key):
		return
	var v: Control = _visuals[key]
	if _sam_dash_key != key:
		_sam_dash_key = key
		_sam_home_pos = Vector2(_homes[key])
		v.position = _sam_home_pos
		_sam_home_foot = _foot(key)
		# 残像: 絵の部品を複製すると落ちるので、同じ姿勢の画像を普通の画像表示に入れる
		for i in range(3):
			var g := TextureRect.new()
			g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			g.stretch_mode = TextureRect.STRETCH_SCALE
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g.size = v.size
			g.z_index = 3
			g.visible = false
			add_child(g)
			_sam_ghosts.append(g)
	v.z_index = 4
	var boss_foot := _foot("boss") - _samurai_shake
	# 一直線に通り抜けた先（出発点からボスの足元を通る線を、ボスの向こうへ伸ばした所）
	var far := boss_foot + (boss_foot - _sam_home_foot).normalized() * 104.0
	var foot := _sam_home_foot
	var pose := Motions.Pose.IDLE
	if w < 0.25:
		# 居合の構え（攻撃を吸収して力を溜める）
		pose = Motions.Pose.SUPPORT
	elif w < 0.29:
		# 一瞬で一直線に通り抜ける
		var u := (w - 0.25) / 0.04
		foot = _sam_home_foot.lerp(far, u)
		pose = Motions.Pose.ULTIMATE_RELEASE
	elif w < 0.38:
		# 勢いで少し滑って止まる（刀は振り抜いたまま）
		foot = far + (far - _sam_home_foot).normalized() * 12.0 * smoothstep(0.29, 0.38, w)
		pose = Motions.Pose.ULTIMATE_RELEASE
	elif w < 0.86:
		foot = far + (far - _sam_home_foot).normalized() * 12.0
		pose = Motions.Pose.ULTIMATE_RELEASE
	elif w < 1.45:
		# 背を向けたまま納刀（納めた瞬間、背後で解き放たれる）
		foot = far + (far - _sam_home_foot).normalized() * 12.0
		pose = Motions.Pose.FOCUS
	elif w < 1.7:
		var u := (w - 1.45) / 0.25
		var stop := far + (far - _sam_home_foot).normalized() * 12.0
		foot = stop.lerp(_sam_home_foot, smoothstep(0.0, 1.0, u))
		foot.y -= sin(u * PI) * 30.0
		pose = Motions.Pose.FOCUS
	else:
		foot = _sam_home_foot
		pose = Motions.Pose.IDLE
	_pose(key, pose)
	v.position = (_sam_home_pos + (foot - _sam_home_foot)).round() + _samurai_shake
	if is_instance_valid(_party_fin):
		_party_fin._fx.set("hero", foot * 0.5)
	# 残像（駆け抜ける間と戻る間）
	var fast := (w >= 0.25 and w < 0.33) or (w >= 1.45 and w < 1.72)
	if fast:
		_sam_hist.append([v.position, pose, w])
	while not _sam_hist.is_empty() and w - float(_sam_hist[0][2]) > 0.12:
		_sam_hist.pop_front()
	for i in range(_sam_ghosts.size()):
		var g: TextureRect = _sam_ghosts[i]
		var idx := _sam_hist.size() - 1 - (i + 1) * 2
		if idx < 0 or not fast:
			g.visible = false
			continue
		var h: Array = _sam_hist[idx]
		g.visible = true
		g.position = Vector2(h[0])
		g.texture = Assets.texture(str(v.get("asset_id")), int(h[1]))
		g.modulate = Color(0.55, 1.0, 0.85, 0.45 - 0.12 * float(i))

func _samurai_dash_clear() -> void:
	for g in _sam_ghosts:
		if is_instance_valid(g):
			g.queue_free()
	_sam_ghosts.clear()
	_sam_hist.clear()
	if _sam_dash_key != "" and _visuals.has(_sam_dash_key):
		_visuals[_sam_dash_key].position = _sam_home_pos
		_visuals[_sam_dash_key].z_index = 2
	_sam_dash_key = ""

func _clear_samurai_shake() -> void:
	if _samurai_shake != Vector2.ZERO:
		for visual in _visuals.values():
			if is_instance_valid(visual): visual.position -= _samurai_shake
	_samurai_shake = Vector2.ZERO
	if is_instance_valid(_samurai_wind): _samurai_wind.position = Vector2.ZERO

func _clear_samurai_finish() -> void:
	_samurai_dash_clear()
	_party_finish_clear()
	_clear_samurai_shake()
	_samurai_finish = false
	_samurai_elapsed = -1.0
	if is_instance_valid(_samurai_wind):
		_samurai_wind.visible = false
		_samurai_wind.age = -1.0
	if is_instance_valid(_samurai_wind_block):
		_samurai_wind_block.visible = false
		_samurai_wind_block.age = -1.0

## 渾身の一撃の体の動き（rbm_tank_hammer_motion.gd）。t = 放してからの秒
func _tank_move(t: float) -> void:
	if not _visuals.has(_actor):
		return
	var visual: Control = _visuals[_actor]
	var stand: Vector2 = visual.call("foot_position") if visual.has_method("foot_position") else Vector2.ZERO
	var home := Vector2(_homes[_actor]) + stand
	var land := home + _motion_offset
	visual.position = (TankHammerMotion.foot(t, home, land) - stand).round()
	ground_shift[_actor] = TankHammerMotion.ground(t, home, land).y - home.y
	_pose(_actor, TankHammerMotion.pose(t))
	_tank_hammer.trail = TankHammerMotion.trail(t + maxf(_tank_held, 0.0), home, land)
	_queue_visual_redraw()

## Drives rbm_tank_hammer_finish.gd's own age across two tween_method
## segments (before and after the hitstop interval in play_entry()); both
## segments share this one callback since age only ever increases.
func _tank_finish_progress(age: float) -> void:
	_tank_hammer.visible = true
	_tank_hammer.age = age
	_tank_hammer.impact_point = _foot("boss")
	_tank_hammer.canvas_size = size
	_phase = "tank_finish"
	var it := age - TankHammer.IMPACT_MOMENT
	_tank_move(TankHammerMotion.CONTACT + it)
	if it >= 0.0:
		var hurt := age < TankHammer.AFTERMATH_START + 0.3 or bool(_unit_state("boss").get("is_downed", false))
		_pose("boss", Motions.Pose.HIT if hurt else Motions.Pose.IDLE)
	if is_instance_valid(_sound):
		if _tank_elapsed < 0.02 and age >= 0.02: _sound.play_sound("hammer_swing", -5)
		var second_cue: float = TankHammer.IMPACT_MOMENT + TankHammer.SECOND_IMPACT_DELAY
		if _tank_elapsed < second_cue and age >= second_cue: _sound.play_sound("hammer_burst_second", -6)
	_tank_elapsed = age
	if it < 0.0 or not _tank_struck:
		if _tank_camera == null:
			_tank_camera = BattlefieldCamera.new()
			_tank_camera.attach(self)
	else:
		_tank_blow(TANK_HITSTOP_DURATION + it)
	_tank_hammer.queue_redraw()

## ハンマーが地面に当たった瞬間: 数字・ボスののけぞりと光・音・割れる床が、ここでそろって始まる
func _tank_hitstop_begin() -> void:
	_tank_struck = true
	_tank_move(TankHammerMotion.CONTACT)
	_play_se("impact")
	if is_instance_valid(_sound): _sound.play_sound("hammer_impact", 0)
	_tank_impact_frame.begin(self, _foot("boss"))
	_tank_blow(0.0)
	_finish_strike()
	_phase = "tank_finish"

## 止まっている間: 割れ目の出だしがのび、床がめくれ上がり、ボスだけが小さく震える
func _tank_hitstop_progress(held: float) -> void:
	_clear_tank_rattle()
	_tank_hammer.opening = clampf(held / TANK_OPENING, 0.0, 1.0)
	# ハンマーが通った跡だけは、止まっている間も後ろが追いついて消える
	_tank_held = held
	_tank_move(TankHammerMotion.CONTACT)
	_tank_hammer.queue_redraw()
	_tank_rattle = Vector2((4.0 if int(held * 30.0) % 2 == 0 else -4.0) * _shake_strength(), 0)
	_visuals["boss"].position += _tank_rattle
	_tank_blow(held)

## 当たってから held 秒の、割れた床と、戦場ごとの沈み込み・揺れ（HUD は揺らさない。COMBAT_PRESENTATION §4.2）
func _tank_blow(held: float) -> void:
	var blast := held - TANK_HITSTOP_DURATION
	var second := blast - TankHammer.SECOND_IMPACT_DELAY
	var force := 0.0
	if blast >= 0.0: force = maxf(0.0, 1.0 - blast / 0.28)
	if second >= 0.0: force = maxf(force, 0.6 * maxf(0.0, 1.0 - second / 0.20))
	_tank_impact_frame.show_at(held, 0.34 * force)
	# 戦場は1回だけ沈んで戻る。大きく何度も往復させると、明るい背景では画面がちらついて見える（ACCESSIBILITY §5 の数え方で確かめた）
	var u := clampf(held / TANK_JOLT_TIME, 0.0, 1.0)
	var sink := cos(PI * 1.5 * u) * (1.0 - u) * (1.0 - u) * TANK_JOLT
	var pattern: Vector2 = BattlefieldCamera.PATTERN[int(maxf(blast, 0.0) * 30.0) % BattlefieldCamera.PATTERN.size()]
	_tank_shake = ((Vector2(0, sink) + pattern * TANK_TREMBLE * force * force) * _shake_strength()).snapped(Vector2(2, 2))
	if _tank_camera != null:
		_tank_camera._offset = _tank_shake
		_tank_camera.apply()

func _shake_strength() -> float:
	return clampf(float(get_meta("presentation_shake_strength", 1.0)), 0.0, 1.0)

## Fires when the hold is over: starts the explosion beat (the following
## tween_method resumes TankHammer.age here).
func _tank_hitstop_end() -> void:
	_clear_tank_rattle()
	_tank_held = TANK_HITSTOP_DURATION
	_tank_hammer.opening = 1.0
	# hammer_burst starts 120ms after hammer_impact while hammer_impact.wav is
	# still ~140ms from finishing (both were mastered like every other cue --
	# see the measurement in the completion report), so the two waveforms
	# genuinely overlap. Gain -1 (down from the isolated-burst convention's
	# +1 that fire_burst/ice_burst/wind_burst use) keeps hammer_burst the
	# second-loudest beat without the overlap pushing the combined peak past
	# what the other finishes ever reach.
	if is_instance_valid(_sound): _sound.play_sound("hammer_burst", -1)

func _clear_tank_rattle() -> void:
	if _tank_rattle != Vector2.ZERO and is_instance_valid(_visuals.get("boss")):
		_visuals["boss"].position -= _tank_rattle
	_tank_rattle = Vector2.ZERO

func _clear_tank_finish() -> void:
	_clear_tank_rattle()
	_tank_finish = false
	_tank_struck = false
	_tank_held = 0.0
	_tank_elapsed = -1.0
	_tank_shake = Vector2.ZERO
	ground_shift.clear()
	if is_instance_valid(_tank_hammer):
		_tank_hammer.visible = false
		_tank_hammer.age = -1.0
		_tank_hammer.opening = 1.0
		_tank_hammer.trail.clear()
	if is_instance_valid(_tank_impact_frame):
		_tank_impact_frame.stop()
	if _tank_camera != null:
		_tank_camera.reset()
	_tank_camera = null

## 覚醒(Awakening)専用の再生経路——windup/travel/strikeの汎用チェーンを
## 一切経由しない、独立したTween(_play_awakening_entry()自身が新しい
## Tweenを作る、play_entry()冒頭のcancel()が前のTweenを既に片付けている)。
## entry["visual_state"]（RBMBattle._log_entry()が発動直後のHP等を含めて
## 記録済み）は、他の全entryと同じくimpact.emit(_entry)がpresenter側で
## HUDへ反映する——覚醒自体は"impact"らしい対象・ダメージを持たないが、
## 同じ二値シグナル契約(impact/finished)に揃えるためにそのまま踏襲する。
func _play_awakening_entry() -> void:
	var dedicated = BOSS_AWAKENING_PRESENTATIONS.get(Assets.boss_asset(_appearance_id))
	if dedicated != null:
		_start_dedicated(dedicated, Assets.boss_asset(_appearance_id), "awakening")
		return
	_playing = true
	_phase = "awakening"
	_awakening_transform.visible = true
	_awakening_transform.canvas_size = size
	_awakening_transform.age = 0.0
	_awakened_appearance_applied = false
	_tween = create_tween()
	_tween.tween_method(_awakening_transform_progress, 0.0, AwakeningTransform.DURATION, AwakeningTransform.DURATION)
	_tween.tween_callback(_finish_awakening_entry)

func _awakening_transform_progress(age: float) -> void:
	_awakening_transform.age = age
	# 演出のピーク付近で外見を切り替える——専用の覚醒後アセットが
	# 用意されていない間はhas_awakened_design()が常にfalseを返すため、
	# この呼び出しは何もせず通常の外見のまま(is_awakened自体の内部状態には
	# 影響しない)。
	if not _awakened_appearance_applied and age >= AwakeningTransform.DURATION * 0.5:
		_awakened_appearance_applied = true
		_apply_awakened_appearance()
	_awakening_transform.queue_redraw()

## Synchronize restored/rewound snapshots without replaying the transformation.
func _sync_boss_appearance() -> void:
	var base_id := Assets.boss_asset(_appearance_id)
	if not base_id in ["dragon", "musha", "astronaut", "gentleman", "plush", "hero_boss", "lion", "flower", "lava", "clock"]:
		return
	var desired := base_id
	if bool(_state.get("is_awakened", false)) and Assets.has_awakened_design(base_id):
		desired = Assets.awakened_asset_id(base_id)
	_set_boss_appearance(desired)

func _apply_awakened_appearance() -> void:
	var asset_id := str(_asset_ids.get("boss", ""))
	if asset_id.is_empty() or not Assets.has_awakened_design(asset_id):
		return
	_set_boss_appearance(Assets.awakened_asset_id(asset_id))

func _set_boss_appearance(asset_id: String) -> void:
	if str(_asset_ids.get("boss", "")) == asset_id:
		if is_instance_valid(_dragon_aura):
			_dragon_aura.refresh()
		if is_instance_valid(_musha_aura):
			_musha_aura.refresh()
		if is_instance_valid(_astronaut_aura):
			_astronaut_aura.refresh()
		if is_instance_valid(_gentleman_aura):
			_gentleman_aura.refresh()
		return
	var boss_visual: Control = _visuals.get("boss")
	if not is_instance_valid(boss_visual) or not boss_visual.has_method("setup"):
		return
	var foot := _foot("boss")
	_asset_ids["boss"] = asset_id
	boss_visual.call("setup", asset_id, Assets.display_height(asset_id))
	if boss_visual.has_method("set_pose"):
		boss_visual.call("set_pose", int(_poses.get("boss", 0)))
	_place_foot("boss", foot)
	_layout_actors()
	if is_instance_valid(_dragon_aura):
		_dragon_aura.refresh()
	if is_instance_valid(_musha_aura):
		_musha_aura.refresh()
	if is_instance_valid(_astronaut_aura):
		_astronaut_aura.refresh()
	if is_instance_valid(_gentleman_aura):
		_gentleman_aura.refresh()
	_queue_visual_redraw()

func _finish_awakening_entry() -> void:
	_clear_skill_presentation()
	_clear_awakening_transform()
	_playing = false
	_phase = "idle"
	_reset_actors()
	if _layout_pending:
		_layout_actors()
	_queue_visual_redraw()
	impact.emit(_entry)
	finished.emit()

func _clear_awakening_transform() -> void:
	if is_instance_valid(_awakening_transform):
		_awakening_transform.visible = false
		_awakening_transform.age = -1.0

func _strike() -> void:
	_play_se("impact")
	if not _guards.is_empty(): _sound.play_sound("guard_hit", -5)
	_phase = "impact"
	_progress = 0.0
	var supportive := _is_supportive()
	for key in _targets:
		if _counters.has(key):
			_pose(key, Motions.Pose.GUARD)
		elif not supportive and str(_profile["kind"]) != "failed":
			_pose(key, Motions.Pose.HIT)
			_flash(key)
	if _counters.is_empty():
		impact.emit(_entry)
	else:
		_phase = "counter"
		# impact は侍の反撃が当たるまで来ないので、攻撃が当たった仲間の数字と HP の表示だけを今出す(防いだ侍には出さない)。
		_show_damage_numbers_before_counter()
		hits_landed.emit(_entry)
	_queue_visual_redraw()

func _counter_progress(value: float) -> void:
	_progress = value
	if value > 0.38:
		for key in _counters:
			_pose(key, Motions.Pose.ULTIMATE_RELEASE)
			if _visuals.has(key):
				var counter_visual: Control = _visuals[key]
				counter_visual.position = (Vector2(_homes[key]) + Vector2(_counter_offsets.get(key, Vector2.ZERO)) * (value - 0.38) / 0.62).round()
	_queue_visual_redraw()

func _counter_impact() -> void:
	if not _counters.is_empty(): _sound.play_sound("wind_impact_heavy")
	_phase = "impact"
	_progress = 0.0
	_pose("boss", Motions.Pose.HIT)
	_flash("boss")
	impact.emit(_entry)
	_queue_visual_redraw()

func _recovery_progress(value: float) -> void:
	_phase = "recovery"
	_progress = value
	if _visuals.has(_actor):
		var visual: Control = _visuals[_actor]
		visual.position = (Vector2(_homes[_actor]) + _motion_offset * (1.0 - value)).round()
		if _counters.is_empty() or _actor != "boss":
			_pose(_actor, int(_profile["recover_pose"]))
	for key in _guards:
		var guard_visual: Control = _visuals[key]
		guard_visual.position = (Vector2(_homes[key]) + Vector2(_guard_offsets.get(key, Vector2.ZERO)) * (1.0 - value)).round()
	for key in _counters:
		if _visuals.has(key):
			var counter_visual: Control = _visuals[key]
			counter_visual.position = (Vector2(_homes[key]) + Vector2(_counter_offsets.get(key, Vector2.ZERO)) * (1.0 - value)).round()
	_queue_visual_redraw()

func _finish() -> void:
	_clear_skill_presentation()
	_clear_hero_finish()
	_clear_butler_finish()
	_clear_healer_finish()
	_clear_samurai_finish()
	_clear_tank_finish()
	_playing = false
	_phase = "idle"
	_progress = 0.0
	_targets.clear()
	_counters.clear()
	_guards.clear()
	_reset_actors()
	if _layout_pending:
		_layout_actors()
	_queue_visual_redraw()
	finished.emit()

func _clear_skill_presentation() -> void:
	if is_instance_valid(_skill_presentation):
		_skill_presentation.stop()
		_skill_presentation.queue_free()
	_skill_presentation = null

func _reset_actors() -> void:
	for key in _visuals:
		var visual: Control = _visuals[key]
		visual.z_index = 1 if key == "boss" else 2
		if _homes.has(key):
			visual.position = _homes[key]
		var unit := _unit_state(str(key))
		var pose := Motions.Pose.IDLE
		if bool(unit.get("is_downed", false)):
			pose = Motions.Pose.HIT
		elif bool(unit.get("counter_pending", false)):
			pose = Motions.Pose.ULTIMATE_CHARGE
		elif bool(unit.get("is_defending", false)) or int(unit.get("protecting_ally_id", -1)) >= 0:
			pose = Motions.Pose.GUARD
		elif float(unit.get("next_attack_bonus_multiplier", 1.0)) > 1.0:
			pose = Motions.Pose.SUPPORT
		_pose(str(key), pose)
	if is_instance_valid(_tank_state): _tank_state.refresh()
	if is_instance_valid(_samurai_stance): _samurai_stance.refresh()

func _pose(key: String, index: int) -> void:
	if not _visuals.has(key):
		return
	_poses[key] = index
	var visual: Control = _visuals[key]
	if visual.has_method("set_pose"):
		visual.call("set_pose", index)

func _flash(key: String) -> void:
	if _visuals.has(key) and _visuals[key].has_method("impact_flash"):
		_visuals[key].call("impact_flash")

func _unit_state(key: String) -> Dictionary:
	if key == "boss":
		return _state.get("boss", {})
	var party: Dictionary = _state.get("party", {})
	return party.get(key, {})

func _entry_targets() -> Array[String]:
	var result: Array[String] = []
	for collection in ["hits", "healed", "recovered"]:
		if not _entry.has(collection):
			continue
		var values: Dictionary = _entry[collection]
		for key in values:
			var target_key := str(key)
			if collection == "hits" and values[key] is Dictionary:
				target_key = str(values[key].get("target", key))
			if _visuals.has(target_key) and not result.has(target_key):
				result.append(target_key)
		return result
	if _entry.has("target") or _entry.has("protecting"):
		var key := str(_entry.get("target", _entry.get("protecting", "")))
		if _visuals.has(key):
			result.append(key)
	elif str(_profile.get("kind", "")) in ["guard_boost", "iron_wall"]:
		for key in _party_keys:
			if not bool(_unit_state(key).get("is_downed", false)):
				result.append(key)
	elif _visuals.has(_actor):
		result.append(_actor)
	return result

func _counter_targets() -> Array[String]:
	var result: Array[String] = []
	if bool(_entry.get("counter", false)):
		result.append(str(_entry.get("target", "")))
	var hits: Dictionary = _entry.get("hits", {})
	for key in hits:
		var hit: Dictionary = hits[key]
		if bool(hit.get("counter", false)):
			result.append(str(hit.get("target", key)))
	return result

func _is_supportive() -> bool:
	return str(_profile.get("kind", "")) in ["fire_buff", "sp_single", "sp_all", "heal_single", "heal_all",
		"iai", "counter_stance", "protect", "guard_boost", "iron_wall", "defend", "boss_buff", "awakening_ally"]

func _foot(key: String) -> Vector2:
	if not _visuals.has(key):
		return size * 0.5
	var visual: Control = _visuals[key]
	var foot := Vector2.ZERO
	if visual.has_method("foot_position"):
		foot = visual.call("foot_position")
	return (visual.position + foot).round()

func _chest(key: String) -> Vector2:
	return _foot(key) - Vector2(0, Assets.display_height(str(_asset_ids.get(key, ""))) * 0.57)

func _engagement_distance() -> float:
	if _visuals.has("boss") and _visuals["boss"].has_method("visible_rect"):
		var bounds: Rect2 = _visuals["boss"].call("visible_rect")
		var pivot: Vector2 = _visuals["boss"].call("foot_position")
		return clampf(pivot.x - bounds.position.x + 45.0, 115.0, 210.0)
	return 115.0

## Read-only hooks for capture/regression tooling; not exposed in player UI.
func get_visual_audit() -> Dictionary:
	var actors: Dictionary = {}
	for key in _visuals:
		var visual: Control = _visuals[key]
		actors[key] = {"home": _homes.get(key, Vector2.ZERO), "position": visual.position,
			"scale": visual.scale, "feet": _foot(str(key)), "pose": int(_poses.get(key, 0))}
		if visual.has_method("visible_rect"):
			var bounds: Rect2 = visual.call("visible_rect")
			bounds.position += visual.position
			actors[key]["visible_rect"] = bounds
	return {"actors": actors, "effects_count": _targets.size() if _playing else 0,
		"playing": _playing, "phase": _phase, "stage_size": size}

func _draw() -> void:
	_canvas = self
	_draw_ground()
	_draw_state_marks()

func _draw_effects() -> void:
	if is_instance_valid(_skill_presentation): return
	# 専用の演出の素材を待っている間は、共通の効果を描かない（待った後に専用の演出の上へ残っていた。2026-11-19）
	if _phase == "waiting": return
	_canvas = _effects
	if not _playing or _profile.is_empty():
		return
	if (_hero_finish or _butler_finish or _healer_finish or _tank_finish) and _phase != "windup":
		return
	var color := Motions.color_for(str(_profile["attribute"]))
	var kind := str(_profile["kind"])
	if kind == "failed":
		return
	var origin := _chest(_actor)
	if _phase == "travel":
		for key in _guards:
			var guard_point := _chest(key)
			_draw_shield(guard_point + Vector2(14, 0), Motions.color_for("GUARD"), 20.0)
			var protected_key := str(_unit_state(key).get("protecting_ally_id", -1))
			_canvas.draw_line(guard_point, _chest(protected_key), Color(0.8, 0.72, 0.48, 0.35), 2.0, false)
	if _phase == "windup":
		if float(_profile["advance"]) == 0.0 or int(_profile["windup_pose"]) >= 6:
			_draw_charge(origin, color, _progress, kind)
		return
	if _phase == "counter":
		for key in _counters:
			var source := _chest(key)
			_draw_shield(source, Motions.color_for("WIND"), 16.0)
			if _progress > 0.38:
				_draw_slash(source.lerp(_chest("boss"), (_progress - 0.38) / 0.62), Motions.color_for("WIND"), 20.0, 1.0)
		return
	for key in _targets:
		var target := _chest(key)
		var fade := 1.0 - _progress if _phase == "recovery" else 1.0
		var fx_color := Color(color, color.a * fade)
		if _is_supportive():
			_draw_support(origin, target, fx_color, kind)
		elif _phase == "travel":
			_draw_attack_travel(origin, target, fx_color, kind)
		else:
			_draw_hit(target, fx_color, kind)

func _draw_ground() -> void:
	var w := size.x
	var h := size.y
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color("11171e"))
	_canvas.draw_rect(Rect2(0, h * 0.58, w, h * 0.42), Color("1a2025"))
	_canvas.draw_line(Vector2(0, h * 0.58), Vector2(w, h * 0.58), Color("2b3237"), 2.0, false)
	for index in range(9):
		var x := 16.0 + float(index) * (w / 9.0)
		var y := h - 22.0 - float(index % 3) * 16.0
		_canvas.draw_rect(Rect2(Vector2(x, y).round(), Vector2(18 + (index % 2) * 9, 2)), Color("303738"))
	for key in _visuals:
		var foot := _foot(str(key))
		_canvas.draw_rect(Rect2(foot - Vector2(22, 2), Vector2(44, 5)), Color(0.04, 0.06, 0.07, 0.68))
		if str(_asset_ids.get(key, "")).is_empty():
			# An unknown fixture appearance stays visibly unspecified.
			var center := foot - Vector2(0, 65)
			_canvas.draw_rect(Rect2(center - Vector2(30, 36), Vector2(60, 72)), Color("333b45"), false, 2.0)
			_canvas.draw_string(ThemeDB.fallback_font, center + Vector2(-16, 6), "?", HORIZONTAL_ALIGNMENT_CENTER, 32, 24, Color("879098"))

func _draw_state_marks() -> void:
	for key in _visuals:
		var unit := _unit_state(str(key))
		if bool(unit.get("is_downed", false)):
			continue
		var point := _foot(str(key)) + Vector2(0, -4)
		if bool(unit.get("is_defending", false)):
			_draw_shield(point, Color("ccb779"), 6.0)
		elif bool(unit.get("counter_pending", false)):
			_draw_diamond(point, Color("aac68e"), 5.0)
		elif float(unit.get("next_attack_bonus_multiplier", 1.0)) > 1.0:
			_canvas.draw_line(point + Vector2(-10, 0), point + Vector2(10, 0), Color("aac68e"), 2.0, false)

func _draw_charge(center: Vector2, color: Color, progress: float, kind: String) -> void:
	var radius := lerpf(24.0, 9.0, progress)
	var count := 6 if kind in ["fire_burst", "ice_grand", "sp_all", "iron_wall"] else 4
	for index in range(count):
		var angle := float(index) * TAU / float(count)
		var point := (center + Vector2(cos(angle), sin(angle)) * radius).round()
		_canvas.draw_rect(Rect2(point - Vector2(2, 2), Vector2(4, 4)), Color(color, 0.55 + progress * 0.45))
	if progress > 0.65:
		_draw_diamond(center, color, 4.0)

func _draw_attack_travel(origin: Vector2, target: Vector2, color: Color, kind: String) -> void:
	var point := origin.lerp(target, _progress).round()
	match kind:
		"ice_bolt":
			_draw_diamond(point, color, 10.0)
			_canvas.draw_line(point + Vector2(-18, 3), point, Color(color, 0.45), 3.0, false)
		"ice_storm", "ice_grand":
			var count := 5 if kind == "ice_grand" else 3
			for index in range(count):
				var offset := Vector2((index - (count - 1) * 0.5) * 16, -65.0 * (1.0 - _progress))
				_draw_diamond((target + offset).round(), color, 13.0 if kind == "ice_grand" else 8.0)
		"fire_sweep", "wind_sweep":
			_draw_slash(point, color, 32.0, 1.0)
			_draw_slash(point + Vector2(-14, 12), Color(color, 0.5), 25.0, 1.0)
		"fire_burst":
			_draw_slash(point, color, 36.0, -1.0)
			_draw_diamond(point, Color("f5d590"), 10.0)
		"hammer":
			_draw_diamond(point, color, 8.0)
		"boss_all":
			_draw_attribute_projectile(origin.lerp(target, _progress), color, str(_profile["attribute"]), 16.0)
		"boss_single":
			_draw_attribute_projectile(point, color, str(_profile["attribute"]), 11.0)
		_:
			_draw_slash(point, color, 21.0 if kind == "wind_slash" else 17.0, -1.0)

func _draw_attribute_projectile(point: Vector2, color: Color, attribute: String, radius: float) -> void:
	match attribute:
		"ICE": _draw_diamond(point, color, radius)
		"LIGHTNING":
			_canvas.draw_polyline(PackedVector2Array([point + Vector2(-radius, -radius), point + Vector2(4, -3), point + Vector2(-3, 4), point + Vector2(radius, radius)]), color, 3.0, false)
		"WIND": _draw_slash(point, color, radius * 1.5, 1.0)
		"FIRE":
			_draw_diamond(point, color, radius)
			_draw_diamond(point + Vector2(0, -radius * 0.55), Color("f0c77f"), radius * 0.45)
		_:
			_draw_slash(point + Vector2(-4, 0), color, radius, -1.0)
			_draw_slash(point + Vector2(4, 0), color, radius, -1.0)

func _draw_hit(target: Vector2, color: Color, kind: String) -> void:
	var radius := (32.0 if kind in ["fire_burst", "ice_grand", "hammer"] else 20.0) * (0.8 + _progress * 0.5)
	if kind == "hammer":
		_draw_octagon(target + Vector2(0, 20), color, radius)
		for index in range(4):
			var delta := Vector2(-24 + index * 16, -18 - (index % 2) * 9) * _progress
			_canvas.draw_rect(Rect2((target + delta).round(), Vector2(5, 5)), color)
	elif kind in ["ice_bolt", "ice_storm", "ice_grand"]:
		for index in range(4):
			var angle := float(index) * PI * 0.5
			_draw_diamond(target + Vector2(cos(angle), sin(angle)) * radius, color, 5.0)
	else:
		_draw_slash(target, color, radius, -1.0)
		_draw_slash(target, Color(color, color.a * 0.65), radius * 0.7, 1.0)

func _draw_support(origin: Vector2, target: Vector2, color: Color, kind: String) -> void:
	var progress := _progress
	if _phase == "travel" and kind in ["sp_single", "sp_all"]:
		var point := origin.lerp(target, progress) + Vector2(0, -sin(progress * PI) * 22.0)
		_draw_diamond(point.round(), color, 7.0)
		return
	match kind:
		"heal_single", "heal_all":
			for index in range(3):
				var point := target + Vector2(-14 + index * 14, 16.0 - progress * 29.0 - (index % 2) * 8.0)
				_draw_cross(point.round(), color, 5.0)
		"sp_single", "sp_all":
			_draw_diamond(target + Vector2(0, -progress * 16), color, 13.0)
			_draw_octagon(target, Color(color, color.a * 0.5), 23.0)
		"protect":
			_draw_shield(target, color, 22.0)
			_canvas.draw_line(origin, target, Color(color, color.a * 0.45), 2.0, false)
		"defend":
			_draw_shield(target, color, 19.0)
		"guard_boost":
			_canvas.draw_line(target + Vector2(-22, 28), target + Vector2(22, 28), color, 4.0, false)
			for side in [-1, 1]:
				_canvas.draw_line(target + Vector2(side * 22, 28), target + Vector2(side * 22, 12), color, 4.0, false)
			_draw_shield(target, color, 13.0)
		"iron_wall":
			for column in range(3):
				var block := Rect2(target + Vector2(-28 + column * 20, -25), Vector2(17, 54))
				_canvas.draw_rect(block, Color(color, color.a * 0.12))
				_canvas.draw_rect(block, color, false, 2.0)
		"iai", "counter_stance":
			_draw_slash(target + Vector2(0, 8), color, 20.0, 0.0)
			_draw_diamond(target + Vector2(17, 8), color, 4.0)
		"fire_buff":
			for index in range(4):
				_draw_diamond(target + Vector2(-21 + index * 14, 21 - progress * 30 - (index % 2) * 10), color, 6.0)
		_:
			_draw_octagon(target, color, 21.0)
			_draw_diamond(target + Vector2(0, -26), color, 6.0)

func _draw_cross(point: Vector2, color: Color, radius: float) -> void:
	_canvas.draw_rect(Rect2(point - Vector2(radius, 2), Vector2(radius * 2, 4)), color)
	_canvas.draw_rect(Rect2(point - Vector2(2, radius), Vector2(4, radius * 2)), color)

func _draw_diamond(point: Vector2, color: Color, radius: float) -> void:
	var p := point.round()
	_canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -radius), p + Vector2(radius, 0), p + Vector2(0, radius), p + Vector2(-radius, 0)]), color)

func _draw_slash(point: Vector2, color: Color, radius: float, slope: float) -> void:
	var p := point.round()
	var points := PackedVector2Array([p + Vector2(-radius, -radius * slope * 0.6), p + Vector2(-radius * 0.5, -radius * slope * 0.4), p, p + Vector2(radius * 0.5, radius * slope * 0.4), p + Vector2(radius, radius * slope * 0.6)])
	_canvas.draw_polyline(points, color, 4.0, false)

func _draw_octagon(point: Vector2, color: Color, radius: float) -> void:
	var points := PackedVector2Array()
	for index in range(9):
		var angle := float(index) * TAU / 8.0
		points.append((point + Vector2(cos(angle), sin(angle)) * radius).round())
	_canvas.draw_polyline(points, color, 2.0, false)

func _draw_shield(point: Vector2, color: Color, radius: float) -> void:
	var p := point.round()
	var points := PackedVector2Array([p + Vector2(-radius * 0.65, -radius), p + Vector2(radius * 0.65, -radius), p + Vector2(radius * 0.65, radius * 0.25), p + Vector2(0, radius), p + Vector2(-radius * 0.65, radius * 0.25), p + Vector2(-radius * 0.65, -radius)])
	_canvas.draw_polyline(points, color, 3.0, false)

func _play_se(phase: String) -> void:
	if not is_instance_valid(_sound): return
	if is_instance_valid(_skill_presentation) and _skill_presentation.has_method("play_sound_phase"):
		if _skill_presentation.play_sound_phase(phase): return
	var key: String = Sound.event_key(_entry, _profile, str(_asset_ids.get(_actor, "")), phase)
	if not key.is_empty(): _sound.play_sound(key, -4 if phase == "cast" else 0)
