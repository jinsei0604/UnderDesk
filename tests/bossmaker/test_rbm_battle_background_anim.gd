extends GutTest

## 戦闘背景の小さな動き（RBMBattleBackgroundAnim、2026-12-05 採用）。表示専用。
## - ボスの専用背景（backgrounds/<boss_id>/background.png）にだけ付き、上書きの背景・昼/夜の標準背景は止まった絵のまま。
## - 全15体の台本と絵（印・前もって作った光の筋・霧）が揃い、大きさが背景に合っている。
## - TEST BATTLE・クリアチェック・挑戦の3つの戦闘画面で付き、ボスを替えると付け替わる（2つ以上残らない）。
## - 戦闘の状態・乱数を変えない。時間は実時間（2倍速で速くならない）で、画面に出ていない間は進まない。
## 見た目そのものは tools/verify_battle_background_anim_gpu.gd の録画で確かめる。

const Anim := preload("res://src/bossmaker/visuals/battle_background/rbm_battle_background_anim.gd")
const Specs := preload("res://src/bossmaker/visuals/battle_background/rbm_battle_background_anim_specs.gd")
const Backgrounds := preload("res://src/bossmaker/visuals/rbm_battle_backgrounds.gd")
const STAND_IN := "res://assets_bossmaker/art/creator_top_background.png"
const DESIGN := "res://assets_bossmaker/battle/%s/design.png"
const NOWHERE := "res://assets_bossmaker/battle/backgrounds/%s/__no_background_for_tests__.png"
const DAY := "res://assets_bossmaker/art/battle_courtyard_day.png"
const NIGHT := "res://assets_bossmaker/art/battle_courtyard_night.png"
const NONE := {}

func after_each() -> void:
	Engine.time_scale = 1.0
	Anim.enabled = true

func _fill(draft: RBMCreatorDraft, appearance_id: String) -> RBMCreatorDraft:
	draft.appearance_id = appearance_id
	draft.boss_name = "Background anim QA"
	draft.hp = 3000
	draft.atk = 40
	draft.spd = 1
	for id in ["hero", "butler", "healer", "samurai"]:
		draft.add_party_character(id)
	var id := draft.add_skill({"name": "Background anim QA skill", "type": "attack", "target": "single", "attribute": "FIRE", "atk_multiplier": 1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[id] = 100.0
	return draft

## 本物の TEST BATTLE / クリアチェック / 挑戦 の画面を開く（test_rbm_battle_backgrounds.gd と同じ開き方）。
func _open(mode: String, appearance_id: String, table: Dictionary = NONE, convention := Backgrounds.CONVENTION, time_of_day := "night") -> Control:
	var view: Control
	match mode:
		"test": view = RBMCreatorTestBattleView.new()
		"clear_check": view = RBMCreatorClearCheckView.new()
		_: view = RBMChallengeBattleView.new()
	add_child_autofree(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if mode != "challenge":
		view.setup(null)
	view._world_battle.boss_backgrounds = table
	view._world_battle.background_convention = convention
	view.battle_background = time_of_day
	await _start(view, mode, appearance_id)
	return view

func _start(view: Control, mode: String, appearance_id: String) -> void:
	view.set_boss_appearance(appearance_id)
	var definition := _fill(RBMCreatorDraft.new(), appearance_id).to_definition()
	if mode == "test":
		view.start(definition, 5)
	elif mode == "clear_check":
		view.start_battle(definition, 5)
	else:
		view.start_battle(definition, RBMBattleUiKit.ALL_VISIBLE, appearance_id)
	await _frames()

func _frames(count := 4) -> void:
	for i in range(count):
		await get_tree().process_frame

func _bg(view: Control) -> TextureRect:
	return view._world_battle.background

func _anims(bg: TextureRect) -> Array:
	return bg.get_children().filter(func(c): return c is RBMBattleBackgroundAnim)

func _bare_background(boss: String) -> TextureRect:
	var bg := TextureRect.new()
	bg.texture = load(Backgrounds.convention_path(boss))
	bg.size = Vector2(1280, 720)
	add_child_autofree(bg)
	return bg

# ---------------------------------------------------------------------------
# 台本と絵
# ---------------------------------------------------------------------------

func test_every_boss_background_has_a_complete_animation_matching_its_size() -> void:
	assert_eq(Specs.BOSSES.size(), 15, "all 15 bosses")
	for boss in Specs.BOSSES:
		var path := Backgrounds.convention_path(boss)
		assert_true(ResourceLoader.exists(path, "Texture2D"), "%s has its own background" % boss)
		assert_true(Anim.available(boss, path), "%s: script and pictures are complete" % boss)
		var size: Vector2 = (load(path) as Texture2D).get_size()
		var spec := Specs.spec(boss)
		for kind in Anim.required_assets(boss):
			var tex := load(Anim.asset_dir(boss) + kind + ".png") as Texture2D
			assert_not_null(tex, "%s/%s" % [boss, kind])
			if tex == null:
				continue
			match kind:
				"light", "motion", "sky", "rig", "rigbase":
					assert_eq(tex.get_size(), size, "%s/%s is one dot per background dot" % [boss, kind])
				"cloud":
					assert_eq(tex.get_height(), int(size.y), "%s/cloud height" % boss)
					assert_true(tex.get_width() >= int(size.x), "%s/cloud is at least the screen wide (with the off-screen part)" % boss)
				_:
					var f: Dictionary = spec.fx[int(kind.get_slice("_", 1))]
					if kind.begins_with("beam_"):
						assert_eq(str(f.type), "beam", "%s/%s" % [boss, kind])
						assert_eq(tex.get_size(), Anim.beam_layout(f).size, "%s/%s fits its beam" % [boss, kind])
					else:
						assert_eq(str(f.type), "fog", "%s/%s" % [boss, kind])
						var r: Array = f.rect
						assert_eq(tex.get_size(), Vector2(r[2] - r[0], r[3] - r[1]), "%s/%s fits its band" % [boss, kind])

func test_the_script_has_no_mask_rules_or_shaking_of_the_painting() -> void:
	# 印の作り方は試作の側。2026-12-05 のユーザーの判断で、元の絵をずらす動き（sway・billow・haze）は使わない
	for boss in Specs.BOSSES:
		var spec := Specs.spec(boss)
		assert_false(spec.has("masks"), boss)
		for key in spec.get("shader", {}).keys():
			assert_true(str(key).begins_with("flow_"), "%s: only the flowing light band, not %s" % [boss, key])
	assert_eq(Specs.spec("not_a_boss"), {})

# ---------------------------------------------------------------------------
# 付く背景・付かない背景
# ---------------------------------------------------------------------------

func test_only_the_boss_own_background_moves() -> void:
	assert_true(Anim.available("ghost", Backgrounds.convention_path("ghost")))
	assert_true(Anim.available("ghost_awakened", Backgrounds.convention_path("ghost")), "awakened: the same background keeps moving")
	assert_false(Anim.available("ghost", Backgrounds.convention_path("slime")), "another boss's background")
	assert_false(Anim.available("ghost", NIGHT), "standard night")
	assert_false(Anim.available("ghost", DAY), "standard day")
	assert_false(Anim.available("ghost", STAND_IN), "an override picture")
	assert_false(Anim.available("ghost", DESIGN % "ghost"), "another picture of the same boss")
	assert_false(Anim.available("", NIGHT))
	assert_false(Anim.available("not_a_boss", Backgrounds.convention_path("not_a_boss")))

func test_refresh_attaches_replaces_and_removes_the_animation() -> void:
	var bg := _bare_background("ghost")
	var anim := Anim.refresh(bg, "ghost", Backgrounds.convention_path("ghost"))
	assert_not_null(anim)
	assert_eq(_anims(bg).size(), 1)
	assert_eq(Anim.current(bg), anim)
	assert_true(bg.material is ShaderMaterial, "the painting is drawn by the animation shader")
	bg.texture = load(Backgrounds.convention_path("slime"))
	var slime := Anim.refresh(bg, "slime_awakened", Backgrounds.convention_path("slime"))
	assert_eq(_anims(bg).size(), 1, "replaced, not added")
	assert_eq(slime.boss, "slime", "the awakened boss uses its base animation")
	assert_ne(slime.get_instance_id(), anim.get_instance_id())
	bg.texture = load(NIGHT)
	assert_null(Anim.refresh(bg, "slime", NIGHT))
	assert_eq(_anims(bg).size(), 0, "a standard background stays still")
	assert_null(bg.material, "the plain painting again")
	assert_null(Anim.current(bg))
	# 他の誰かが付けた material は外さない
	var other := CanvasItemMaterial.new()
	bg.material = other
	Anim.refresh(bg, "slime", NIGHT)
	assert_eq(bg.material, other)
	# 外した動きは次のコマで消える（残らない）
	await get_tree().process_frame
	assert_false(is_instance_valid(anim))
	assert_false(is_instance_valid(slime))

func test_the_switch_turns_the_animation_off_for_the_next_background() -> void:
	var bg := _bare_background("ghost")
	Anim.enabled = false
	assert_null(Anim.refresh(bg, "ghost", Backgrounds.convention_path("ghost")), "off: a still painting")
	assert_eq(_anims(bg).size(), 0)
	assert_null(bg.material)
	Anim.enabled = true
	assert_not_null(Anim.refresh(bg, "ghost", Backgrounds.convention_path("ghost")), "on again")

func test_every_battle_screen_moves_the_boss_background() -> void:
	for mode in ["test", "clear_check", "challenge"]:
		var view := await _open(mode, "appearance_ghost")
		var anim := Anim.current(_bg(view))
		assert_not_null(anim, mode)
		if anim != null:
			assert_eq(anim.boss, "ghost", mode)
		assert_eq(_anims(_bg(view)).size(), 1, mode)

func test_standard_and_override_backgrounds_stay_still_in_battle() -> void:
	for time_of_day in ["day", "night"]:
		var view := await _open("challenge", "appearance_ghost", NONE, NOWHERE, time_of_day)
		assert_eq(_bg(view).texture, load(DAY if time_of_day == "day" else NIGHT))
		assert_null(Anim.current(_bg(view)), time_of_day)
		assert_null(_bg(view).material, time_of_day)
	var overridden := await _open("challenge", "appearance_ghost", {"ghost": STAND_IN})
	assert_eq(_bg(overridden).texture, load(STAND_IN))
	assert_null(Anim.current(_bg(overridden)), "an override picture has no masks")

func test_switching_boss_switches_the_animation() -> void:
	var view := await _open("challenge", "appearance_ghost")
	assert_eq(Anim.current(_bg(view)).boss, "ghost")
	await _start(view, "challenge", "appearance_clock")
	assert_eq(_anims(_bg(view)).size(), 1)
	assert_eq(Anim.current(_bg(view)).boss, "clock")
	view.battle_background = "day"
	view._world_battle.background_convention = NOWHERE
	await _start(view, "challenge", "appearance_lava")
	assert_eq(_anims(_bg(view)).size(), 0, "back to a still standard background")
	assert_null(_bg(view).material)

# ---------------------------------------------------------------------------
# 戦闘に触れない・時間
# ---------------------------------------------------------------------------

func test_the_animation_does_not_touch_the_battle() -> void:
	var view := await _open("challenge", "appearance_golem")
	var battle = view.session.battle
	var before: Dictionary = battle.snapshot().duplicate(true)
	var anim := Anim.current(_bg(view))
	assert_not_null(anim)
	for i in 600:
		anim.advance(1.0 / 30.0)
	await _frames(30)
	assert_eq(battle.snapshot(), before, "20 seconds of moving background leaves the battle as it was")

func test_time_is_real_time_and_stops_while_hidden() -> void:
	var bg := _bare_background("lava")
	var anim := Anim.refresh(bg, "lava", Backgrounds.convention_path("lava"))
	anim._process(0.05)
	assert_almost_eq(anim.t, 0.05, 0.0001)
	Engine.time_scale = 2.0
	anim._process(0.1)
	assert_almost_eq(anim.t, 0.10, 0.0001, "the 2x battle speed does not speed the background up")
	Engine.time_scale = 1.0
	anim._process(3.0)
	assert_almost_eq(anim.t, 0.10 + Anim.MAX_STEP, 0.0001, "a long hitch moves it by one short step only")
	bg.visible = false
	anim._process(0.05)
	assert_almost_eq(anim.t, 0.10 + Anim.MAX_STEP, 0.0001, "not shown: not advanced")

func test_the_same_boss_always_starts_the_same_way() -> void:
	# 自分の乱数（ボスの名前から）だけを使うので、毎回同じ始まり方になる（戦闘の乱数は使わない）
	var a := Anim.refresh(_bare_background("wolf"), "wolf", Backgrounds.convention_path("wolf"))
	var b := Anim.refresh(_bare_background("wolf"), "wolf", Backgrounds.convention_path("wolf"))
	for i in 90:
		a.advance(1.0 / 30.0)
		b.advance(1.0 / 30.0)
	assert_eq(var_to_str(a.items), var_to_str(b.items))
