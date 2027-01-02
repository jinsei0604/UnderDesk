extends "res://src/bossmaker/rbm_world_ui.gd"
## Common display layout for TEST, Clear Check and CHALLENGE.
## Existing controls keep their signals and session ownership.
## 見た目は案C（2026-10-23 ユーザーが採用。ダークネイビー＋水色、行動順は案Aの形＝右上に顔と名前の縦の並び、
## 行動順の下に LOG とやめる）。色・枠・ボタンは rbm_battle_hud_style.gd。既存の部品（名前・文字・シグナル）は変えず、
## 置き場所と見た目だけを変える。試作: prototypes/battle_ui_designs_2026-10-23。
## 2026-12-14 ユーザーが採用した改善（デスクトップの 戦闘画面UI改善案_2026-12-11）:
##   01C ターン数はボスの欄の右上の札「TURN n」。やり直す・やめる・REWIND は右上の「メニュー」1つにまとめる。
##   02C 最新の行動の欄をやめ、戦場の上に技の名前の帯を出す（動きは「属性が走る」。rbm_battle_skill_banner.gd）。
##   03B 味方のカードは短い名前（勇者）と属性の色の印。
##   04C 戦闘ログはターンの帯と、名前・行動の列（rbm_battle_log_view.gd）。
##   05B 行動順は上の中央に顔を横に並べる（今の番が大きい）。
## 2026-12-16 ユーザーが採用した「C ドット絵の窓」（rbm_battle_hud_pixel.gd）: 挑戦の戦闘は、昔の RPG の
## 青い窓とドットの字（作った自分のゲームの中に入る）。テストバトルとクリアチェックは作っている途中なので今の見た目のまま（pixel = false。
## クリアチェックも同じ日にユーザーが「既存のままのほうがまだ作っている感がある」と決めた）。
## 並び（上にボス・行動順・右の列、下に味方・コマンド）と部品の名前・文字・シグナルは同じで、見た目と細かい位置だけが違う。
var view: Control
var canvas: Control
var stage: Control
var command_scroll: ScrollContainer
var command_backdrop: Panel
var background: TextureRect
var current_background := ""
## 今の背景画像のパス(戦っているボスの専用背景。無ければ昼/夜の標準背景)。
var current_background_path := ""
## ボスごとの背景の任意の上書き(rbm_battle_backgrounds.gd)。表示専用で、戦闘・保存には関わらない。
var boss_backgrounds: Dictionary = RBMBattleBackgrounds.BOSS_BACKGROUNDS
## ボスごとの背景の命名規則(backgrounds/<boss_id>/background.png)。
var background_convention: String = RBMBattleBackgrounds.CONVENTION
var built := false
const BossHpBar = preload("res://src/bossmaker/rbm_boss_hp_bar.gd")
const BossBoostBadge = preload("res://src/bossmaker/rbm_boss_boost_badge.gd")
const HudStyle = preload("res://src/bossmaker/rbm_battle_hud_style.gd")
const SkillBanner = preload("res://src/bossmaker/rbm_battle_skill_banner.gd")
const BattlefieldBleed = preload("res://src/bossmaker/visuals/rbm_battlefield_bleed.gd")
const Pixel = preload("res://src/bossmaker/rbm_battle_hud_pixel.gd")
## 見た目「C ドット絵の窓」にするか（setup で画面の種類から決める。挑戦は true、クリアチェック・テストバトルは false）。
var pixel := false
var boss_hp_bar: BossHpBar
## 戦闘の速さ（1倍／2倍、2026-12-03）
var battle_speed: RBMBattleSpeed

## 配置（1280×720 の論理座標）。
const BOSS_PANEL := Rect2(16, 12, 640, 70)
const BOSS_BAR := Rect2(32, 18, 608, 58)
const BOSS_NAME := Rect2(32, 34, 440, 30)
## ボスの欄の右上の「TURN n」の札。
const TURN_CHIP := Rect2(564, 18, 76, 18)
## 戦場（ステージの絵が動く範囲。上の欄と味方の欄の間）。
const BATTLEFIELD := Rect2(16, 212, 1248, 340)
## 行動順（ボスの欄の右。顔を横に並べる。今の番は大きく）。
const ORDER_STRIP := Rect2(668, 12, 328, 70)
const ORDER_FACES := Rect2(682, 28, 300, 46)
const FACE_CURRENT := 40.0
const FACE_WAITING := 30.0
const FACE_GAP := 16
## 右上: 戦闘の速さ（列の幅いっぱい）、その下に LOG とメニュー。3つでボスの欄・行動順と同じ高さ（70px）にそろえる。
const SIDE_X := 1008.0
const SIDE_W := 256.0
const SPEED_BUTTON := Rect2(1008, 12, 256, 33)
const SIDE_BUTTONS_Y := 49.0
const SIDE_BUTTON_H := 33.0
## メニューを開いた時の欄（ボタンの下、右にそろえる）
const MENU_W := 200.0
const MENU_PAD := 10.0
const MENU_BUTTON_H := 42.0
const MENU_REWIND_ROW := 38.0
const MENU_REWIND_ROWS := 5
const PARTY_PANEL := Rect2(16, 560, 888, 146)
const PARTY_ROWS := Rect2(28, 572, 864, 122)
## 味方のカードの名前の大きさと、前に付ける属性の色の印。
const NAME_SIZE := 16
const NAME_TWO_LINES_SIZE := 13  # 2行にしても、顔の高さ（カードの上の段）に入る大きさ
const NAME_MARK_SIZE := 10
const NAME_MARK_GAP := 6
const COMMAND_X := 916.0
const COMMAND_W := 348.0
const COMMAND_BOTTOM := 706.0
## コマンドの欄の上端（コマンドを選ぶ時／技の一覧・対象を選ぶ時）。
const COMMAND_TOP := 450.0
const COMMAND_TOP_SELECTING := 256.0
## ドット絵の窓の時の位置（見本 skins.gd の C を、1ドット = 2px で写した物。どれも2pxの倍数）。
const PX_BOSS_FACE := Rect2(24, 20, 54, 54)
## 名前（字の上端を y=20 に。24px の字は 22px 上がベースライン）
const PX_BOSS_NAME := Rect2(88, 20, 440, 28)
## HP の数値とバー（バーは 70 個の塊 = 558px、右の端に数値の右をそろえる）
const PX_BOSS_BAR := Rect2(88, 34, 558, 36)
const PX_TURN_CHIP_RIGHT := 648.0
const PX_TURN_CHIP_Y := 4.0
const PX_ORDER_CAPTION := Vector2(678, 20)
const PX_ORDER_FACES := Rect2(684, 36, 300, 44)
## 行動順の顔の絵の大きさ（額は +8px）と、額の間（間に小さな ▶）
const PX_FACE_CURRENT := 36.0
const PX_FACE_WAITING := 28.0
const PX_FACE_GAP := 12
## 右の列（戦闘の速さ・LOG・メニュー）。ボスの欄（12〜82）と上下をそろえる。
const PX_SPEED_BUTTON := Rect2(1008, 12, 256, 32)
const PX_SIDE_Y := 50.0
const PX_SIDE_H := 32.0
## 味方の欄の1人分（カードの中の位置）: 顔（額ごと）、右の列（名前・HP・SP）、下の行（ACTIVE・覚醒の札）。
const PX_CARD_GAP := 12
const PX_CARD_FACE := Rect2(2, 0, 64, 64)
const PX_CARD_COLUMN_X := 72.0
const PX_CARD_NAME_Y := -4.0
const PX_CARD_HP_Y := 32.0
const PX_CARD_HP_BAR_Y := 50.0
const PX_CARD_SP_Y := 64.0
const PX_CARD_SP_BAR_Y := 82.0
const PX_CARD_CHIPS_Y := 98.0
## コマンドの欄（名前・点線・行）
const PX_COMMAND_ROW_H := 52.0
const PX_ROW_INSET := 20.0

var banner: SkillBanner
var _turn_chip: Label
var _menu_button: Button
var _menu: Control
var _menu_panel: Panel
var _menu_rewind_caption: Label
## 帯を出している戦闘（やり直しで別の戦闘になったら、前の戦闘の帯を消す）
var _banner_battle := 0
var _command_caption: Label
var _command_actor: Label
var _active_marker: Control
var _shadows: Control
## 行動中の味方（ACTIVE の札・頭の上の印・COMMAND の横の名前）。演出の再生中は、今動いている味方（ボスの行動中はなし）。
var _active_unit := -1
## 戦場の上の印（味方の足元の影・頭の上の印）を出すか。ホーム画面のモニターの見本の戦闘は出さない（承認済みの見た目のまま）。
var battlefield_marks := true
var _boss_face: PanelContainer
var _command_dots: Control

func setup(target: Control) -> void:
	view = target
	pixel = view is RBMChallengeBattleView
	view.visibility_changed.connect(update.call_deferred)
	view._skill_list_panel.visibility_changed.connect(update.call_deferred)
	view._target_picker.visibility_changed.connect(update.call_deferred)
	if view is RBMCreatorClearCheckView:
		view._confirm_panel.visibility_changed.connect(update.call_deferred)
	update.call_deferred()

func place(c: Control, parent: Control, rect: Rect2) -> void:
	if c.get_parent() != parent: c.reparent(parent)
	c.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	c.position = rect.position
	c.size = rect.size

## 描く順（z_index）。戦闘の上に開く物（メニュー・確認・結果・詳細・ログ）は、大技の演出（80〜96）とダメージの数字（120、
## rbm_damage_numbers.gd）より手前に出す。行動のすぐ後に開くと、数字が窓の字の上に重なっていた（2026-12-24）。
const Z_HUD := 20
const Z_WINDOW := 130

func modal(content: Control, hud: Control, rect: Rect2, node_name: String) -> void:
	var overlay := Control.new()
	overlay.name = node_name
	hud.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = Z_WINDOW - Z_HUD
	var shade := ColorRect.new()
	shade.color = Color(0.02,0.03,0.05,0.78)
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel(overlay,rect,"DialogPanel",true)
	place(content,overlay,Rect2(rect.position+Vector2(20,20),rect.size-Vector2(40,40)))
	content.add_theme_constant_override("separation",16)
	if content is HBoxContainer:
		for child in content.get_children():
			if child is Button:
				child.custom_minimum_size = Vector2(150,44)
				child.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			elif child is Label:
				child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.visibility_changed.connect(func(): overlay.visible = content.visible)
	overlay.visible = content.visible
	RBMDesktop.guard_focus(overlay,view) # 開いている間は、後ろのボタンをキーボードで押せない（2027-01-02）

## 結果の画面（rbm_battle_result_panel.gd、画面全体）を戦闘画面の一番上に重ねる。名前（OutcomeDialog）は勝利演出が探して
## 薄くから出すのに使う。見た目は結果の画面が自分で持つ（金への再配色を受けない）。
func result_screen(content: Control, hud: Control) -> void:
	var overlay := Control.new()
	overlay.name = "OutcomeDialog"
	overlay.set_meta("world_skip", true)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = Z_WINDOW - Z_HUD
	if content.get_parent() != overlay: content.reparent(overlay)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.visibility_changed.connect(func(): overlay.visible = content.visible)
	overlay.visible = content.visible
	RBMDesktop.guard_focus(overlay,view)

func build() -> void:
	built = true
	canvas = Control.new()
	canvas.name = "FullScreenBattleCanvas"
	view.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage = view._battlefield_ally_row.get_meta("visual_stage")
	place(stage,canvas,Rect2(0,0,1280,720))
	stage.set_meta("fullscreen_formation",true)
	stage._layout_actors()
	background = TextureRect.new()
	background.name = "FullScreenBattleBackground"
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	BattlefieldBleed.attach(background)
	stage.add_child(background)
	stage.move_child(background,0)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 味方の足元の影（背景のすぐ上、キャラクターの下）と、行動を選んでいる味方の頭の上の印（案C）
	var shadows := GroundShadows.new()
	shadows.name = "AllyGroundShadows"
	shadows.stage = stage
	_shadows = shadows
	_shadows.visible = battlefield_marks
	stage.add_child(_shadows)
	stage.move_child(_shadows,1)
	_shadows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_active_marker = ActiveMarker.new()
	_active_marker.pixel = pixel
	_active_marker.name = "ActiveAllyMarker"
	_active_marker.visible = false
	stage.add_child(_active_marker)
	var hud := Control.new()
	hud.name = "BattleHUD"
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.z_index = Z_HUD
	# 表示専用: ステージの演出がUI欄の位置を知るため(朽ちた機械武者の全体攻撃で画面が沈む墨の黒を、その間だけUI欄の上にも重ねる)
	stage.set_meta("battle_hud", hud)
	# 左上: ボス（「BOSS」・覚醒の札・名前・HP の数値とバー）
	_panel(hud,BOSS_PANEL,"BossPanel")
	if pixel:
		# 左にボスの顔（見本どおり。行動順と同じ顔の範囲）
		_boss_face = PanelContainer.new()
		_boss_face.name = "BossFace"
		_boss_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_boss_face.set_meta("world_skip",true)
		_boss_face.add_theme_stylebox_override("panel",Pixel.face_box(Pixel.WHITE,Color("5a1620")))
		hud.add_child(_boss_face)
		place(_boss_face,hud,PX_BOSS_FACE)
	place(view._boss_label,hud,PX_BOSS_NAME if pixel else BOSS_NAME)
	view._boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	view._boss_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP if pixel else VERTICAL_ALIGNMENT_CENTER
	view._boss_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	view._boss_label.clip_text = true
	# ボスの HP バー（独立した部品。値は RBMBattlePresenter.apply_status_snapshot() が入れる）
	boss_hp_bar = BossHpBar.new()
	boss_hp_bar.name = "BossHpBar"
	boss_hp_bar.pixel = pixel
	hud.add_child(boss_hp_bar)
	place(boss_hp_bar,hud,PX_BOSS_BAR if pixel else BOSS_BAR)
	if pixel:
		var boost: Control = BossBoostBadge.new()
		boost.set_meta("world_skip",true)
		hud.add_child(boost)
		hud.move_child(boost,0)
		boost.position = Vector2(20,84)
	# ボスの欄の右上: ターン数の札（値は RBMBattlePresenter.apply_turn_chip() が入れる）
	_turn_chip = Label.new()
	_turn_chip.name = "BossTurnChip"
	_turn_chip.set_meta("world_skip",true)
	_turn_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_chip.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_turn_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if pixel:
		# 小さな窓に黄色のドットの字。ボスの欄の上の縁にかかる（見本どおり）。字の幅に合わせて右端をそろえる。
		Pixel.label(_turn_chip,Pixel.digits(),Pixel.DIGIT_SIZE,Pixel.YELLOW)
		_turn_chip.add_theme_stylebox_override("normal",Pixel.window_box(Vector4(8,4,6,2)))
		_turn_chip.set_meta(Pixel.EDGE_META,Pixel.U)
		hud.add_child(_turn_chip)
		_turn_chip.minimum_size_changed.connect(_place_turn_chip)
		_turn_chip.set_meta("refit",_place_turn_chip)
		_place_turn_chip()
	else:
		HudStyle.label(_turn_chip,HudStyle.CAPTION_SIZE,HudStyle.CYAN,HudStyle.number_font())
		_turn_chip.add_theme_stylebox_override("normal",HudStyle.pill(Color(HudStyle.CYAN,0.10),Color(HudStyle.CYAN,0.55)))
		hud.add_child(_turn_chip)
		_turn_chip.position = TURN_CHIP.position
		_turn_chip.size = TURN_CHIP.size
	# 戦場の上: 技の名前の帯（行動が始まった時に走り込み、命中の前に抜ける）。前の「最新の行動と結果」の欄（_log_label）は
	# 出さない（文字は今までどおり入る。隠した Column の中に残る）。結果は数字と戦闘ログで読む。
	banner = SkillBanner.new()
	banner.set_pixel(pixel)
	hud.add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 上の中央: 行動順（顔の横の並び）
	_panel(hud,ORDER_STRIP,"TurnOrderBackdrop")
	_caption(hud,"TURN ORDER",PX_ORDER_CAPTION if pixel else Vector2(ORDER_STRIP.position.x+12,13),"TurnOrderCaption")
	# 右上: 戦闘の速さ（1倍／2倍、2026-12-03。rbm_battle_speed.gd）
	var speed_button := Button.new()
	speed_button.name = "BattleSpeedButton"
	speed_button.set_meta("world_skip",true)
	speed_button.focus_mode = Control.FOCUS_ALL
	hud.add_child(speed_button)
	speed_button.position = PX_SPEED_BUTTON.position if pixel else SPEED_BUTTON.position
	speed_button.size = PX_SPEED_BUTTON.size if pixel else SPEED_BUTTON.size
	if pixel:
		Pixel.button(speed_button,"window",Pixel.digits(),Pixel.DIGIT_SIZE,Vector4(8,2,8,2))
	else:
		HudStyle.button(speed_button,16,Vector4(8,2,8,2))
	battle_speed = RBMBattleSpeed.new()
	hud.add_child(battle_speed)
	battle_speed.setup(view,speed_button)
	var faces_rect := PX_ORDER_FACES if pixel else ORDER_FACES
	place(view._turn_order_panel,hud,faces_rect)
	view._turn_order_panel.get_node("TurnOrderTitleLabel").visible = false
	(view._turn_order_panel.get_node("TurnOrderList") as BoxContainer).add_theme_constant_override("separation",PX_FACE_GAP if pixel else FACE_GAP)
	(view._turn_order_panel.get_node("TurnOrderList") as Control).custom_minimum_size.y = faces_rect.size.y
	view._turn_order_panel.set_meta("world_skip",true)
	view._turn_order_panel.set_meta("row_decorator",_decorate_turn_row)
	for row in view._turn_order_panel.get_node("TurnOrderList").get_children():
		if row.has_meta("turn_order_entry"): _decorate_turn_row(row,row.get_meta("turn_order_entry"))
	# 下: 味方のカード
	_panel(hud,PARTY_PANEL,"PartyPanel")
	place(view._party_rows,hud,PARTY_ROWS)
	view._party_rows.add_theme_constant_override("separation",PX_CARD_GAP if pixel else 10)
	view._party_rows.set_meta("world_skip",true)
	# The legacy Battlefield container is emptied above (its boss label and visual
	# stage are both already relocated onto the fullscreen canvas), so it no longer
	# has anything to draw. It stays hidden, but still needs a real rect describing
	# the on-screen area the stage/sprites actually occupy -- verify_battle_ui_gpu.gd
	# reads the size of this area.
	place(view._battlefield,hud,BATTLEFIELD)
	view._battlefield.visible = false
	# 右下: コマンド
	command_backdrop = _panel(hud,Rect2(COMMAND_X,COMMAND_TOP,COMMAND_W,COMMAND_BOTTOM-COMMAND_TOP),"CommandBackdrop")
	_command_caption = _caption(hud,"COMMAND",Vector2(COMMAND_X+18,COMMAND_TOP+14),"CommandCaption")
	_command_actor = Label.new()
	_command_actor.name = "CommandActorName"
	_command_actor.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_command_actor.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_command_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pixel:
		# 見本どおり: 窓の上に行動する味方の名前（左寄せ・大きめ）、その下に点線。COMMAND の見出しは出さない。
		_command_caption.visible = false
		_command_actor.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		Pixel.label(_command_actor,Pixel.jp(),Pixel.JP_SIZE,Pixel.WHITE)
		_command_dots = Control.new()
		_command_dots.name = "CommandDots"
		_command_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_command_dots.draw.connect(func(): Pixel.draw_dots(_command_dots,Vector2.ZERO,_command_dots.size.x))
		hud.add_child(_command_dots)
	else:
		HudStyle.label(_command_actor,14,HudStyle.MUTED)
	hud.add_child(_command_actor)
	command_scroll = ScrollContainer.new()
	command_scroll.name = "BattleCommandScroll"
	command_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hud.add_child(command_scroll)
	place(view._command_area,command_scroll,Rect2(0,0,COMMAND_W-28,236))
	view._command_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view._main_command_row.add_theme_constant_override("separation",10)
	view._skill_list_panel.add_theme_constant_override("separation",6)
	view._target_picker.add_theme_constant_override("separation",8)
	# 右上: LOG とメニュー（やり直す・REWIND・やめる）
	place(view.find_child("LogButton",true,false),hud,Rect2(SIDE_X,PX_SIDE_Y,120,PX_SIDE_H) if pixel else Rect2(SIDE_X,SIDE_BUTTONS_Y,120,SIDE_BUTTON_H))
	_build_menu(hud)
	if view is RBMCreatorClearCheckView or view is RBMChallengeBattleView:
		modal(view._restart_confirm,hud,Rect2(190,260,900,180),"RestartDialog")
	if view is RBMCreatorTestBattleView or view is RBMChallengeBattleView:
		modal(view._quit_confirm,hud,Rect2(190,260,900,180),"QuitDialog")
	result_screen(view._outcome_area,hud)
	# Clear Check still owns its confirm/battle visibility state. Keep those nodes.
	if view is RBMCreatorClearCheckView:
		for child in view._battle_panel.get_children():
			if child is Control: child.hide()
	else:
		view.get_node("Column").hide()
	for detail in [view._ally_detail_overlay,view._boss_detail_overlay,view._log_window_overlay]:
		var detail_overlay: Control = detail["overlay"]
		detail_overlay.z_index = Z_WINDOW
		# These overlays are meant to behave like full-screen modal popups (see
		# build_detail_overlay's own doc comment), but they are plain children of
		# `view`, nested alongside the fullscreen HUD tree rather than as an actual
		# top-level popup. Without top_level, pointer clicks on their inner buttons
		# (e.g. the "close" button) were not reaching those buttons once the rest of
		# the screen was rebuilt into this absolute-positioned HUD -- only clicks
		# that fell through to the overlay's own catch-all "click anywhere closes"
		# handler worked. top_level=true fixes hit-testing without changing the
		# overlay's on-screen position (its anchors still resolve against `view`'s
		# own full-viewport rect).
		detail_overlay.top_level = true

func update() -> void:
	if not is_instance_valid(view) or not view.is_inside_tree(): return
	if not built: build()
	canvas.visible = not view._confirm_panel.visible if view is RBMCreatorClearCheckView else true
	var value: String = view.battle_background
	if view is RBMCreatorTestBattleView or view is RBMCreatorClearCheckView:
		if is_instance_valid(view.main) and view.main.get("draft") is RBMCreatorDraft:
			value = view.main.draft.battle_background
	current_background = value
	# 戦っているボスの専用背景(backgrounds/<boss_id>/background.png)。無いときは昼/夜の標準背景(rbm_battle_backgrounds.gd)。
	var boss_asset := RBMVisualAssets.boss_asset(view._boss_appearance_id)
	var path := RBMBattleBackgrounds.path_for(boss_asset, value, boss_backgrounds, background_convention)
	if path != current_background_path:
		current_background_path = path
		background.texture = load(path)
		# ボスの専用背景なら、小さな動き（雲・光・鳥など。表示専用、2026-12-05 採用）を付ける。それ以外の背景は止まった絵のまま。
		RBMBattleBackgroundAnim.refresh(background, boss_asset, path)
	# 画面を離れた・やり直しで別の戦闘になった時は、前の帯を残さない
	var battle_id: int = view.session.battle.get_instance_id() if view.session != null and view.session.battle != null else 0
	if battle_id != _banner_battle or not view.is_visible_in_tree():
		_banner_battle = battle_id
		banner.cancel()
	if view._outcome_area.visible or not view.is_visible_in_tree(): close_menu()
	_layout_menu()
	var selecting: bool = view._skill_list_panel.visible or view._target_picker.visible
	var top := COMMAND_TOP_SELECTING if selecting else COMMAND_TOP
	command_backdrop.position.y = top
	command_backdrop.size.y = COMMAND_BOTTOM-top
	_command_caption.position.y = top+14
	if pixel:
		_command_actor.position = Vector2(COMMAND_X+16,top+8)
		_command_actor.size = Vector2(COMMAND_W-32,28)
		_command_dots.position = Vector2(COMMAND_X+12,top+42)
		_command_dots.size = Vector2(COMMAND_W-24,2)
		command_scroll.position = Vector2(COMMAND_X+8,top+54)
		command_scroll.size = Vector2(COMMAND_W-24,COMMAND_BOTTOM-10-(top+54))
	else:
		_command_actor.position = Vector2(COMMAND_X+110,top+10)
		_command_actor.size = Vector2(COMMAND_W-128,20)
		command_scroll.position = Vector2(COMMAND_X+14,top+38)
		command_scroll.size = Vector2(COMMAND_W-28,COMMAND_BOTTOM-12-(top+38))
	# Content has natural minimum height; the viewport, exit and return controls stay fixed.
	view._command_area.custom_minimum_size.y = 0
	# ボスの HP バー: 演出の再生中は presenter が命中の瞬間に入れる（先のダメージを見せない）。それ以外（戦闘の開始・REWIND・
	# やり直し・演出の後）は今の戦闘の状態をすぐ入れる。
	if is_instance_valid(boss_hp_bar) and view.session != null and view.session.battle != null and not view._is_presenting():
		RBMBattlePresenter.apply_boss_bar(view, view.session.battle.presentation_state())
		RBMBattlePresenter.apply_turn_chip(view, view.session.battle.current_turn)
	# ボスの名前は右の数値の手前まで（長い名前は「…」で切る。全部の名前はボスの詳細で読める）
	if pixel:
		view._boss_label.size.x = maxf(80.0,PX_BOSS_BAR.position.x+boss_hp_bar.text_left()-16-PX_BOSS_NAME.position.x)
		_refresh_boss_face()
	else:
		view._boss_label.size.x = maxf(80.0,BOSS_BAR.position.x+boss_hp_bar.text_left()-14-BOSS_NAME.position.x)
	walk(view)
	_watch_presenter()
	if not view._is_presenting():
		_active_unit = _waiting_ally()
	_apply_style()
	# 技の一覧を開いた時（枠の大きさが決まった後）に、説明が枠に収まるかを確かめ直す（「戻る」を隠さない、2026-10-18）
	if view._skill_list_panel.visible and view.get("_skill_detail_label") != null:
		RBMBattleUiKit.fit_skill_detail.call_deferred(view._skill_detail_label)

## 行動を選んでいる味方（いなければ -1）。
func _waiting_ally() -> int:
	if view.session == null or view.session.battle == null or view.session.battle.battle_over:
		return -1
	if not view.session.is_waiting_for_ally_action():
		return -1
	return int(view.session.pending_ally_id())

## 演出の再生中は、行動を始めた味方を「行動中」にする（ボスの行動中は誰も行動中にしない）。
func _watch_presenter() -> void:
	var presenter = view.get("_presenter")
	if is_instance_valid(presenter) and not presenter.entry_started.is_connected(_on_entry_started):
		presenter.entry_started.connect(_on_entry_started)
		presenter.entry_impact.connect(func(_entry: Dictionary): banner.on_impact())
		presenter.finished.connect(banner.leave)
	# 登場の演出が終わって操作できるようになった時（味方が先に動く戦闘では、ここで画面の更新が起きない）
	var encounter = view.get("_encounter")
	if is_instance_valid(encounter) and not encounter.intro_finished.is_connected(update):
		encounter.intro_finished.connect(update,CONNECT_DEFERRED)

func _on_entry_started(entry: Dictionary) -> void:
	var actor = entry.get("actor", "boss")
	_active_unit = -1 if str(actor) == "boss" or not str(actor).is_valid_int() else int(actor)
	if built:
		_apply_active()
		if view.session != null: banner.show_entry(entry,view.session.battle)

## 案Cの見た目を付ける（walk() の金への再配色の後に毎回。同じ値なら作り直さない）。
func _apply_style() -> void:
	if pixel:
		_apply_pixel_style()
		return
	HudStyle.label(view._boss_label,20,HudStyle.TEXT)
	for b in [view.find_child("LogButton",true,false),_menu_button]:
		if b is Button:
			HudStyle.button(b,15)
			# 置いた時は共通テーマの大きい余白で高さが広がっているので、見た目を付けた後に決めた高さへ戻す
			b.size.y = SIDE_BUTTON_H
	for b in _menu_buttons(): HudStyle.button(b,14,Vector4(10,4,10,4))
	for b in view._main_command_row.get_children():
		if b is Button: _command_button(b)
	for c in view._skill_list_panel.get_children():
		if c is Button:
			# 右に SP の文字がある技の行は、その幅だけ右の余白を空ける（長い名前は SP に重ならずに折り返す。2026-12-11 案C）
			HudStyle.button(c,15,Vector4(14,6,72 if c.has_node(RBMBattleUiKit.SKILL_SP_LABEL) else 12,6))
			c.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if str(c.name) == "SkillListBackButton": _back_button(c)
		elif c is Label and not c.has_meta("hud_c"):
			c.set_meta("hud_c",true)
			HudStyle.label(c,14,HudStyle.TEXT)
			c.add_theme_stylebox_override("normal",HudStyle.inner())
	for c in view._target_picker.get_children():
		if c is Button:
			HudStyle.button(c,16,Vector4(14,6,12,6))
			c.custom_minimum_size.y = 44
			c.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if str(c.name) == "TargetPickerBackButton": _back_button(c)
	for confirm in [view.get("_restart_confirm"),view.get("_quit_confirm")]:
		if confirm is Container:
			for c in confirm.get_children():
				if c is Button: HudStyle.button(c,16)
				elif c is Label: HudStyle.label(c,18,HudStyle.TEXT)
	for detail in [view._ally_detail_overlay,view._boss_detail_overlay,view._log_window_overlay]:
		var window := detail["panel"] as Control
		if not window.has_meta("hud_c"):
			window.set_meta("hud_c",true)
			window.add_theme_stylebox_override("panel",HudStyle.window())
		HudStyle.label(detail["title_label"],20,HudStyle.TEXT)
		HudStyle.button(detail["close_button"],15)
	for card in view._party_rows.get_children():
		if card is PanelContainer and not card.has_meta("hud_c"): _build_card(card)
	_apply_active()

## 行動中の味方: カードの光・ACTIVE の札、COMMAND の横の名前、頭の上の印。コマンドの欄は選べる時だけ光らせる。
## 名前は長い時（英語・ハンマー使い・戦闘不能）にカードの幅へ収まる大きさまで小さくする（16〜12px。12px は補足の文字の下限、UI_UX §2。
## 全部の名前は COMMAND の横に14pxで出る。それでも長ければ「…」）。
func _apply_active() -> void:
	if pixel:
		_apply_pixel_active()
		return
	_fit_names()
	for card in view._party_rows.get_children():
		if not card.has_meta("hud_c"): continue
		var active := int(card.get_meta("unit_id")) == _active_unit
		if card.has_meta("hud_active") and bool(card.get_meta("hud_active")) == active: continue
		card.set_meta("hud_active",active)
		card.add_theme_stylebox_override("panel",HudStyle.card(active))
		_fit_active_chip(card)
		(card.get_meta("face_frame") as Control).add_theme_stylebox_override("panel",HudStyle.face_frame(Color(HudStyle.CYAN,0.6 if active else 0.25)))
		card.queue_redraw()
	_apply_command_state()

func _fit_names() -> void:
	if pixel: return
	for card in view._party_rows.get_children():
		if card.has_meta("hud_c"):
			_fit_name(card.find_child("PartyRowName_%d" % int(card.get_meta("unit_id")),true,false) as Label)

## 名前の字の大きさをカードの幅に合わせる。文字を入れ直した時（命中の瞬間に「（戦闘不能）」が付く時など）は
## RBMBattlePresenter.apply_status_snapshot() が同じコマで呼ぶ（2027-01-02。それまで次の行動が始まるまで「…」で切れていた）。
## ドット絵の窓は名前を自分で描くので使わない。
## 一番小さい字でも1行に入らない時（4人の時の「ハンマー使い（戦闘不能）」）は、「（戦闘不能）」を下の行へ送って全部見せる。
func _fit_name(l: Label) -> void:
	if l == null: return
	# 幅はカードの幅からの計算だけで決める（2026-12-11）。前は今のラベルの幅との小さい方で、並べ直しの途中の狭い幅で
	# 一度縮むと戻らず、行動の後だけ名前が約13pxになっていた（技の一覧を開くと15pxに戻る）。
	var width := _name_width()
	var down := tr("（戦闘不能）")
	var too_long := l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x > width
	if too_long and l.text.ends_with(down) and not l.text.contains("\n"):
		l.text = l.text.trim_suffix(down)+"\n"+down.strip_edges()
	var two_lines := l.text.contains("\n")
	_fit_text(l,width,NAME_TWO_LINES_SIZE if two_lines else NAME_SIZE,12)
	var mark := l.get_parent().get_child(0) as Control  # 属性の印は、2行の時も1行目の横
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if two_lines else Control.SIZE_FILL
	mark.custom_minimum_size.y = l.get_theme_font("font").get_height(l.get_theme_font_size("font_size")) if two_lines else float(NAME_MARK_SIZE)

## カードの中で名前に使える幅（カードの幅から、余白・顔・属性の印を引く）。
func _name_width() -> float:
	return _beside_face_width()-4.0-NAME_MARK_SIZE-NAME_MARK_GAP

## カードの中で、顔の横に使える幅（カードは全部同じ幅。余白16・顔46・間8を引く）。
func _beside_face_width() -> float:
	var count := maxi(1,view._party_rows.get_child_count())
	return (PARTY_ROWS.size.x-10.0*(count-1))/count-16.0-46.0-8.0

## 行動中の仲間が覚醒もしていて、2つの札が顔の横に入らない時（英語の「Awakened 2 left」・味方4人）は、ACTIVE を省く（行動中は
## カードの光・頭の上の印・COMMAND の名前でも分かる。挑戦の画面の _fit_card_chips と同じ）。入らないまま出すとそのカードだけ
## 広がり、ほかのカードが狭くなって「Samurai (Down)」が切れていた（2027-01-02）。
func _fit_active_chip(card: Control) -> void:
	var chip := card.get_meta("active_chip") as Control
	var awakening := card.find_child("PartyRowAwakening_%d" % int(card.get_meta("unit_id")),true,false) as Control
	var both := chip.get_combined_minimum_size().x+4.0+awakening.get_combined_minimum_size().x
	chip.visible = bool(card.get_meta("hud_active",false)) and not (awakening.visible and both > _beside_face_width())

## 行動中の味方の名前（コマンドの欄）・コマンドの欄を光らせるか・頭の上の印（どちらの見た目でも同じ）。
func _apply_command_state() -> void:
	var unit: RBMUnit = null
	if _active_unit >= 0 and view.session != null and view.session.battle != null:
		unit = RBMBattleUiKit.unit_by_id(view.session.battle,_active_unit)
	_command_actor.text = tr(unit.display_name) if unit != null else ""
	var presenting: bool = view._is_presenting()
	var encounter = view.get("_encounter")
	var choosing: bool = not presenting and _active_unit >= 0 and not (is_instance_valid(encounter) and encounter.is_playing())
	command_backdrop.set("accent",choosing)
	_shadows.visible = battlefield_marks
	_place_marker(choosing and battlefield_marks)

func _fit_text(l: Label, width: float, largest: int, smallest: int) -> void:
	var font := l.get_theme_font("font")
	var font_size := largest
	while font_size > smallest and _widest_line(font,l.text,font_size) > width:
		font_size -= 1
	if l.get_theme_font_size("font_size") != font_size:
		l.add_theme_font_size_override("font_size",font_size)

static func _widest_line(font: Font, text: String, font_size: int) -> float:
	var widest := 0.0
	for line in text.split("\n"):
		widest = maxf(widest,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	return widest

func _place_marker(show: bool) -> void:
	var key := str(_active_unit)
	var visual: Control = stage._visuals.get(key) if show and stage._visuals.has(key) else null
	if visual == null or not visual.visible or not visual.has_method("visible_rect"):
		_active_marker.visible = false
		return
	var bounds: Rect2 = visual.call("visible_rect")
	_active_marker.position = (visual.position+Vector2(bounds.get_center().x,bounds.position.y)-Vector2(0,20)).round()
	if pixel: _active_marker.position = _active_marker.position.snapped(Vector2(2,2))
	_active_marker.visible = true

func _command_button(b: Button) -> void:
	HudStyle.button(b,19,Vector4(20,6,40,6))
	b.custom_minimum_size.y = 56
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation",16)
	var kind: String = {"AttackButton":"attack","OpenSkillListButton":"skill","DefendButton":"defend"}.get(str(b.name),"")
	if not kind.is_empty(): b.icon = HudStyle.icon(kind)
	if not b.has_meta("hud_c"):
		b.set_meta("hud_c",true)
		# 乗せた時・選んでいる時は右に ▶
		b.draw.connect(func():
			if b.disabled or not (b.is_hovered() or b.has_focus()): return
			var c := Vector2(b.size.x-24,b.size.y*0.5)
			b.draw_colored_polygon(PackedVector2Array([c+Vector2(-5,-8),c+Vector2(5,0),c+Vector2(-5,8)]),HudStyle.CYAN))

func _back_button(b: Button) -> void:
	b.icon = HudStyle.icon("back")
	b.custom_minimum_size = Vector2(150,40)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation",10)

## 味方のカードを案Cの形にする（1枚につき1回）。名前・HP・SP の文字（テキスト）・名前付きの部品はそのまま。
## 顔を大きく額に入れ、名前の下に ACTIVE の札、HP・SP は左に水色の見出し・右に数値。
func _build_card(card: PanelContainer) -> void:
	var uid := int(str(card.name).trim_prefix("PartyRow_"))
	card.set_meta("hud_c",true)
	card.set_meta("unit_id",uid)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := card.get_node("PartyRowBody_%d" % uid) as BoxContainer
	body.add_theme_constant_override("separation",3)
	var header := body.get_node("PartyRowHeader_%d" % uid) as BoxContainer
	header.add_theme_constant_override("separation",8)
	var portrait := header.get_node("PartyRowPortrait_%d" % uid) as Control
	portrait.custom_minimum_size = Vector2(44,44)
	var frame := PanelContainer.new()
	frame.name = "PartyRowFace_%d" % uid
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(frame)
	header.move_child(frame,0)
	portrait.reparent(frame)
	var name_label := header.get_node("PartyRowName_%d" % uid) as Label
	var column := VBoxContainer.new()
	column.name = "PartyRowNameColumn_%d" % uid
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",4)
	header.add_child(column)
	# 属性の色の印と短い名前を同じ行に並べる（03B）。印は技の一覧と同じ物（RBMBattleUiKit.skill_attribute_mark）。
	var name_row := HBoxContainer.new()
	name_row.name = "PartyRowNameLine_%d" % uid
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_theme_constant_override("separation",NAME_MARK_GAP)
	column.add_child(name_row)
	var mark := TextureRect.new()
	mark.name = "PartyRowAttribute_%d" % uid
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.custom_minimum_size = Vector2(NAME_MARK_SIZE,NAME_MARK_SIZE)
	name_row.add_child(mark)
	name_label.reparent(name_row)
	HudStyle.label(name_label,NAME_SIZE,HudStyle.TEXT)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.set_meta("refit",_fit_name.bind(name_label))
	var chip := PanelContainer.new()
	chip.name = "PartyRowActive_%d" % uid
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.add_theme_stylebox_override("panel",HudStyle.pill(Color(HudStyle.CYAN,0.18),HudStyle.CYAN))
	var chip_text := Label.new()
	chip_text.text = "ACTIVE"
	chip_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	HudStyle.label(chip_text,HudStyle.CAPTION_SIZE,HudStyle.CYAN,HudStyle.number_font())
	chip.add_child(chip_text)
	# ACTIVE の札の横に、覚醒している間だけ「覚醒 残りN」の札（味方の覚醒、2026-10-24。色だけに頼らず文字で出す）。
	var chips := HBoxContainer.new()
	chips.name = "PartyRowChips_%d" % uid
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.add_theme_constant_override("separation",4)
	column.add_child(chips)
	chips.add_child(chip)
	var awakening := PanelContainer.new()
	awakening.name = "PartyRowAwakening_%d" % uid
	awakening.mouse_filter = Control.MOUSE_FILTER_IGNORE
	awakening.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	awakening.add_theme_stylebox_override("panel",HudStyle.pill(HudStyle.AWAKENED_FILL,HudStyle.AWAKENED_EDGE))
	var awakening_text := Label.new()
	awakening_text.name = "PartyRowAwakeningText_%d" % uid
	awakening_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	HudStyle.label(awakening_text,HudStyle.CAPTION_SIZE,HudStyle.AWAKENED_TEXT)
	awakening.add_child(awakening_text)
	chips.add_child(awakening)
	var unit: RBMUnit = null
	if view.session != null and view.session.battle != null:
		unit = RBMBattleUiKit.unit_by_id(view.session.battle,uid)
	if unit != null: mark.texture = RBMBattleUiKit.skill_attribute_mark(str(RBMConstants.Attribute.find_key(unit.attribute)))
	RBMBattlePresenter.apply_awakening_chip(card,uid,unit != null and unit.awakened and unit.hp > 0,unit.awakening_turns_left if unit != null else 0)
	card.set_meta("active_chip",chip)
	card.set_meta("face_frame",frame)
	awakening.visibility_changed.connect(_fit_active_chip.bind(card))
	awakening_text.minimum_size_changed.connect(_fit_active_chip.bind(card))
	for key in ["PartyRowHP_%d","PartyRowSP_%d"]:
		var stat := body.find_child(key % uid,true,false) as Label
		if stat == null: continue
		stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		HudStyle.label(stat,14,Color(0,0,0,0),HudStyle.number_font())
		# 文字（"HP 408 / 450"）はそのまま持ち、見出しと数値に分けて描く。同じ部品の描画なので、文字が変わった
		# フレームで描き直される（ダメージの数字と HP の数値が同じフレームで変わる、2026-10-22 の同期を崩さない）。
		stat.draw.connect(_draw_stat.bind(stat))
	for key in ["PartyRowHPBar_%d","PartyRowSPBar_%d"]:
		var bar := body.find_child(key % uid,true,false) as ProgressBar
		if bar == null: continue
		var hp: bool = str(key).begins_with("PartyRowHP")
		bar.custom_minimum_size.y = 7 if hp else 5
		bar.add_theme_stylebox_override("background",HudStyle.bar_track())
		bar.add_theme_stylebox_override("fill",HudStyle.bar_fill(HudStyle.HP_TOP if hp else HudStyle.SP_TOP,HudStyle.HP_BOTTOM if hp else HudStyle.SP_BOTTOM))
	card.draw.connect(_draw_card_glow.bind(card))

func _draw_stat(stat: Label) -> void:
	var text := stat.text
	var cut := text.find(" ")
	var head := text.substr(0,cut) if cut > 0 else text
	var value := text.substr(cut+1) if cut > 0 else ""
	var font := HudStyle.number_font()
	var baseline := roundf((stat.size.y-font.get_height(14))*0.5+font.get_ascent(14))
	stat.draw_string(font,Vector2(0,baseline),head,HORIZONTAL_ALIGNMENT_LEFT,-1,HudStyle.CAPTION_SIZE,HudStyle.CYAN)
	var w := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
	stat.draw_string(font,Vector2(stat.size.x-w,baseline),value,HORIZONTAL_ALIGNMENT_LEFT,-1,14,HudStyle.TEXT)

func _draw_card_glow(card: Control) -> void:
	if not bool(card.get_meta("hud_active",false)): return
	for k in range(1,4):
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.set_corner_radius_all(4+k)
		ring.border_color = Color(HudStyle.CYAN,0.14-k*0.035)
		ring.set_border_width_all(2)
		card.draw_style_box(ring,Rect2(Vector2.ZERO,card.size).grow(k*2))

## 行動順の1人分に、顔の写真を付ける（RBMBattleUiKit.refresh_turn_order_panel が行を作る時と、行を作り直さずに状態を
## 入れ直す時に呼ぶ）。文字（▶・名前）は行の中に持ったまま見せず、名前はマウスを乗せた時に出す。今の番は大きな顔と
## 明るい額（味方は水色、ボスは赤）、行動済み・戦闘不能は薄く、戦闘不能には × も付ける（色と薄さだけに頼らない）。
## 顔の額は1回だけ作り、状態で変わる所（額の色・大きさ・ボスの絵）は毎回入れ直す（2026-12-02。行を作り直さなくても、
## 作り直した時と同じ見た目になる）。
func _decorate_turn_row(row: Control, entry: Dictionary) -> void:
	if pixel:
		_decorate_turn_row_pixel(row, entry)
		return
	var current: bool = entry["status"] == RBMBattleUiKit.TURN_ORDER_STATUS_CURRENT
	var is_boss: bool = entry["is_boss"]
	var content := row.get_child(0) as BoxContainer
	if not row.has_meta("hud_c"):
		row.set_meta("hud_c",true)
		row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content.add_theme_constant_override("separation",0)
		(content.get_child(0) as Control).visible = false
		(content.get_child(1) as Control).visible = false
		var face := PanelContainer.new()
		face.name = "TurnOrderFace"
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(face)
		content.move_child(face,1)
		row.draw.connect(_draw_turn_row_marks.bind(row))
	row.add_theme_stylebox_override("panel",HudStyle.clear())
	row.tooltip_text = (content.get_child(content.get_child_count()-1) as Label).text
	var frame := content.get_child(1) as PanelContainer
	var edge := (HudStyle.BOSS_EDGE if is_boss else HudStyle.CYAN) if current else HudStyle.CYAN_DIM
	frame.add_theme_stylebox_override("panel",HudStyle.face_frame(edge))
	var asset := _boss_asset() if is_boss else str(entry.get("character_id",""))
	if frame.get_child_count() == 0 or str(frame.get_meta("face_asset","")) != asset:
		for old in frame.get_children():
			frame.remove_child(old)
			old.queue_free()
		frame.add_child(RBMBattleUiKit.build_face_portrait(asset,FACE_WAITING,"TurnOrderFacePortrait"))
		frame.set_meta("face_asset",asset)
	var side := FACE_CURRENT if current else FACE_WAITING
	(frame.get_child(0) as Control).custom_minimum_size = Vector2(side,side)
	row.set_meta("hud_turn_current",current)
	row.queue_redraw()

## 顔と顔の間の「›」と、戦闘不能の ×。
func _draw_turn_row_marks(row: Control) -> void:
	var middle := row.size.y*0.5
	if row.get_index() > 0:
		var tip := Vector2(-FACE_GAP*0.5+2,middle)
		row.draw_polyline(PackedVector2Array([tip+Vector2(-4,-5),tip,tip+Vector2(-4,5)]),HudStyle.MUTED,2.0)
	if bool((row.get_meta("turn_order_entry",{}) as Dictionary).get("is_downed",false)):
		var box := Rect2(Vector2.ZERO,row.size).grow(-6)
		row.draw_line(box.position,box.end,HudStyle.BOSS_EDGE,3.0)
		row.draw_line(Vector2(box.end.x,box.position.y),Vector2(box.position.x,box.end.y),HudStyle.BOSS_EDGE,3.0)

# ---------------------------------------------------------------------------
# ドット絵の窓（2026-12-16 ユーザーが採用した C。挑戦・クリアチェックの戦闘だけ。rbm_battle_hud_pixel.gd）

func _panel(parent: Control, rect: Rect2, node_name: String, accent := false) -> Panel:
	if pixel:
		return Pixel.panel(parent,rect,node_name)
	return HudStyle.panel(parent,rect,node_name,accent)

func _caption(parent: Control, text: String, at: Vector2, node_name: String) -> Label:
	if pixel:
		return Pixel.caption(parent,text,at,node_name)
	return HudStyle.caption(parent,text,at,node_name)

## ターン数の札: 字の幅に合わせ、右の端をボスの欄の右上にそろえる（ボスの欄の上の縁にかかる）。
func _place_turn_chip() -> void:
	if not is_instance_valid(_turn_chip): return
	var s := _turn_chip.get_minimum_size()
	_turn_chip.size = s
	_turn_chip.position = Vector2(PX_TURN_CHIP_RIGHT-s.x,PX_TURN_CHIP_Y).snapped(Vector2(2,2))

## ボスの欄の左の顔（今の姿。覚醒した後は覚醒後の顔）。
func _refresh_boss_face() -> void:
	var asset := _boss_asset()
	if str(_boss_face.get_meta("face_asset","")) == asset: return
	for old in _boss_face.get_children():
		_boss_face.remove_child(old)
		old.queue_free()
	_boss_face.add_child(RBMBattleUiKit.build_face_portrait(asset,PX_BOSS_FACE.size.x-8.0,"BossFacePortrait"))
	_boss_face.set_meta("face_asset",asset)

## 窓のボタン（右上の LOG・メニュー）。字はドットの字で書ければドットの字（LOG・MENU）、書けなければ PixelMplus12。
func _side_button(b: Button, rect: Rect2) -> void:
	if Pixel.can_digits(b.text):
		Pixel.button(b,"window",Pixel.digits(),Pixel.DIGIT_SIZE,Vector4(6,2,6,2))
	else:
		Pixel.button(b,"window",Pixel.jp_regular(),Pixel.JP_SIZE,Vector4(6,2,6,2))
	b.position = rect.position
	b.size = rect.size

## 行のボタン（コマンド・技・対象・メニューの中）: 乗せた・選んだ時に黄色い枠と左の ▶（スクロールの欄で切れないよう、
## ▶ はボタンの中の左の inset に描く）。
func _row_button(b: Button, font: Font, font_size: int, margin: Vector4) -> void:
	Pixel.button(b,"row",font,font_size,margin,PX_ROW_INSET)
	if not b.has_meta("px_cursor"):
		b.set_meta("px_cursor",true)
		b.draw.connect(func():
			if b.disabled or not (b.is_hovered() or b.has_focus()): return
			Pixel.draw_cursor(b,Vector2(4,b.size.y*0.5)))

func _apply_pixel_style() -> void:
	Pixel.fit(view._boss_label,view._boss_label.size.x,Pixel.WHITE)
	var log_button := view.find_child("LogButton",true,false) as Button
	if log_button != null: _side_button(log_button,Rect2(SIDE_X,PX_SIDE_Y,120,PX_SIDE_H))
	_side_button(_menu_button,Rect2(SIDE_X+128,PX_SIDE_Y,SIDE_W-128,PX_SIDE_H))
	for b in _menu_buttons():
		var rewind: bool = b.get_parent() == view.get("_rewind_list")
		_row_button(b,Pixel.small() if rewind else Pixel.jp_regular(),Pixel.SMALL_SIZE if rewind else Pixel.JP_SIZE,Vector4(PX_ROW_INSET+10,2,10,2))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# ドット絵の窓のメニューは字だけ（やり直す・やめるの字の頭をそろえる。乗せた時は左に ▶）
	if view.get("_restart_button") is Button:
		view._restart_button.icon = null
	for b in view._main_command_row.get_children():
		if b is Button: _command_button_pixel(b)
	for c in view._skill_list_panel.get_children():
		if c is Button:
			var sp := c.get_node_or_null(RBMBattleUiKit.SKILL_SP_LABEL) as Label
			# 右に SP（ドットの字）がある技の行は、その幅だけ右の余白を空ける（長い名前は SP に重ならずに折り返す）
			_row_button(c,Pixel.small(),Pixel.SMALL_SIZE,Vector4(PX_ROW_INSET+8,6,84 if sp != null else 12,6))
			c.alignment = HORIZONTAL_ALIGNMENT_LEFT
			c.add_theme_constant_override("h_separation",8)
			if sp != null:
				Pixel.label(sp,Pixel.digits(),Pixel.DIGIT_SIZE,Pixel.DIM if c.disabled else Pixel.SP_CAPTION)
				sp.offset_right = -12
				var skill_id := str(c.name).trim_prefix("SkillButton_")
				if not c.has_meta("px_mark"):
					c.set_meta("px_mark",true)
					c.icon = Pixel.attribute_mark(_skill_attribute(skill_id))
				_sp_note(c,sp)
			if str(c.name) == "SkillListBackButton": _back_button_pixel(c)
		elif c is Label and not c.has_meta("hud_c"):
			c.set_meta("hud_c",true)
			c.set_meta("px_hud",true)
			Pixel.label(c,Pixel.small(),Pixel.SMALL_SIZE,Pixel.WHITE)
			c.add_theme_stylebox_override("normal",Pixel.detail_box())
	for c in view._target_picker.get_children():
		if c is Button:
			_row_button(c,Pixel.jp(),Pixel.JP_SIZE,Vector4(PX_ROW_INSET+10,4,12,4))
			c.custom_minimum_size.y = 44
			c.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if str(c.name) == "TargetPickerBackButton": _back_button_pixel(c)
	for confirm in [view.get("_restart_confirm"),view.get("_quit_confirm")]:
		if confirm is Container:
			for c in confirm.get_children():
				if c is Button: Pixel.button(c,"window",Pixel.jp(),Pixel.JP_SIZE,Vector4(12,4,12,4))
				elif c is Label: Pixel.label(c,Pixel.jp_regular(),Pixel.JP_SIZE,Pixel.WHITE)
	for detail in [view._ally_detail_overlay,view._boss_detail_overlay,view._log_window_overlay]:
		var window := detail["panel"] as Control
		if not window.has_meta("hud_c"):
			window.set_meta("hud_c",true)
			window.add_theme_stylebox_override("panel",Pixel.window_box(Vector4(20,16,20,16),0.96))
			# 中の字（見出し・説明・スクロールの棒）はドット絵の窓のテーマ（金への再配色は受けない）
			window.set_meta("world_theme",true)
			window.theme = Pixel.theme()
			window.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var log_view := window.find_child("LogWindowRows",true,false)
			if log_view != null: log_view.set("pixel",true)
		Pixel.label(detail["title_label"],Pixel.jp(),Pixel.JP_SIZE,Pixel.WHITE)
		Pixel.button(detail["close_button"],"window",Pixel.small(),Pixel.SMALL_SIZE,Vector4(12,4,12,4))
	for card in view._party_rows.get_children():
		if card is PanelContainer and not card.has_meta("hud_c"): _build_card_pixel(card)
	_apply_pixel_active()

## SP が足りない技の行（ドット絵の窓）: 名前の後ろに「（SP不足）」まで書くと、幅の広いドットの字では2〜3行に折れて、下の説明と
## 「戻る」が窓の外へ出ていた（2026-12-26）。名前は1行のまま、注意書きは右の SP の前に「不足 SP 15」と出す。それでも入らない
## 長い名前（英語の Blazing Burst Slash）の行だけ、数字の前の「SP」の字を省く。
func _sp_note(row: Button, sp: Label) -> void:
	if not row.has_meta(RBMBattleUiKit.SKILL_PLAIN_NAME) or row.has_node("SkillNoteLabel"): return
	var shown := str(row.get_meta(RBMBattleUiKit.SKILL_PLAIN_NAME))
	row.set_meta("px_show",shown)
	row.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.clip_text = true
	var note := Label.new()
	note.name = "SkillNoteLabel"
	note.text = tr("不足")
	note.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.set_anchors_preset(Control.PRESET_FULL_RECT)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(note)
	Pixel.label(note,Pixel.small(),Pixel.SMALL_SIZE,Pixel.DIM)
	var name_end := PX_ROW_INSET+8.0+(row.icon.get_width()+8.0 if row.icon != null else 0.0)+_px_width(Pixel.small(),shown,Pixel.SMALL_SIZE)
	var note_width := _px_width(Pixel.small(),note.text,Pixel.SMALL_SIZE)
	if name_end+8.0+note_width+8.0+_px_width(Pixel.digits(),sp.text,Pixel.DIGIT_SIZE)-sp.offset_right > command_scroll.size.x:
		sp.text = sp.text.trim_prefix("SP ")
	note.offset_right = sp.offset_right-_px_width(Pixel.digits(),sp.text,Pixel.DIGIT_SIZE)-8.0

func _px_width(font: Font, text: String, font_size: int) -> float:
	return ceilf(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)

## 技の属性（印の色）。技の行の名前（SkillButton_<id>）から、行動を選んでいる味方の技を探す。
func _skill_attribute(skill_id: String) -> String:
	if view.session == null or view.session.battle == null: return ""
	var unit := RBMBattleUiKit.unit_by_id(view.session.battle,int(view.session.pending_ally_id()))
	if unit == null: return ""
	for skill in unit.skills:
		if str(skill.get("id","")) == skill_id: return str(skill.get("attribute",""))
	return ""

func _command_button_pixel(b: Button) -> void:
	_row_button(b,Pixel.jp(),Pixel.JP_SIZE,Vector4(PX_ROW_INSET+14,0,12,0))
	b.custom_minimum_size.y = PX_COMMAND_ROW_H
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation",18)
	var kind: String = {"AttackButton":"attack","OpenSkillListButton":"skill","DefendButton":"defend"}.get(str(b.name),"")
	if not kind.is_empty(): b.icon = Pixel.icon(kind)

func _back_button_pixel(b: Button) -> void:
	b.icon = Pixel.icon("back")
	b.custom_minimum_size = Vector2(150,40)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation",10)

## 味方のカード（ドット絵の窓）: 味方の欄は1つの窓で、カードの間に点線。左に顔だけの絵（2026-12-16 ユーザー「全体イラスト
## じゃなくて顔だけ」）、右に名前と属性の印・HP・SP（ドットの字と区切りのあるバー）、下に ACTIVE と覚醒の札。
## 名前・HP・SP の文字（テキスト）と名前付きの部品はそのまま（presenter が今までどおり入れる）。置き場所だけ絶対位置にする。
func _build_card_pixel(card: PanelContainer) -> void:
	var uid := int(str(card.name).trim_prefix("PartyRow_"))
	card.set_meta("hud_c",true)
	card.set_meta("unit_id",uid)
	var count := maxi(1,view._party_rows.get_child_count())
	var card_w := floorf((PARTY_ROWS.size.x-PX_CARD_GAP*(count-1))/count/2.0)*2.0
	card.size_flags_horizontal = Control.SIZE_FILL
	card.custom_minimum_size = Vector2(card_w,PARTY_ROWS.size.y)
	card.add_theme_stylebox_override("panel",Pixel.empty_box(Vector4.ZERO))
	var body := card.get_node("PartyRowBody_%d" % uid) as Control
	var layer := Control.new()
	layer.name = "PartyRowLayer_%d" % uid
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(layer)
	var unit: RBMUnit = null
	if view.session != null and view.session.battle != null:
		unit = RBMBattleUiKit.unit_by_id(view.session.battle,uid)
	var attribute := str(RBMConstants.Attribute.find_key(unit.attribute)) if unit != null else ""
	var tint: Color = RBMPartyRosterKit.attribute_color(attribute) if not attribute.is_empty() else Pixel.LIGHT
	# 絵（額ごと）。今までと同じ胸までの絵（RBMBattleUiKit.build_portrait の切り出し）をそのまま額へ移す。
	# 2026-12-16 ユーザー「顔だけじゃなくて既存の状態と同じにしてほしい」。
	var header := body.get_node("PartyRowHeader_%d" % uid) as Control
	var portrait := header.get_node_or_null("PartyRowPortrait_%d" % uid) as Control
	var frame := PanelContainer.new()
	frame.name = "PartyRowFace_%d" % uid
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_meta("tint",tint)
	layer.add_child(frame)
	frame.position = PX_CARD_FACE.position
	frame.size = PX_CARD_FACE.size
	if portrait == null:
		portrait = RBMBattleUiKit.build_portrait(str(card.get_meta("character_id","")),PX_CARD_FACE.size.x-8.0,"PartyRowPortrait_%d" % uid)
		frame.add_child(portrait)
	else:
		portrait.reparent(frame,false)
	portrait.custom_minimum_size = Vector2.ONE*(PX_CARD_FACE.size.x-8.0)
	var column_w := card_w-PX_CARD_COLUMN_X
	var bar_w := Pixel.bar_width(column_w-6.0)
	# 名前（字は自分で描く: 大きさ合わせ・属性の印・戦闘不能の札）
	var name_label := header.get_node("PartyRowName_%d" % uid) as Label
	name_label.reparent(layer)
	Pixel.label(name_label,Pixel.jp(),Pixel.JP_SIZE,Color(0,0,0,0))
	name_label.add_theme_color_override("font_shadow_color",Color(0,0,0,0))
	name_label.clip_text = false
	name_label.position = Vector2(PX_CARD_COLUMN_X,PX_CARD_NAME_Y)
	name_label.size = Vector2(column_w,32)
	name_label.draw.connect(_draw_name_pixel.bind(name_label,Pixel.attribute_mark(attribute),column_w))
	# HP・SP（文字 "HP 408 / 450" はそのまま持ち、見出しと数値に分けてドットの字で描く）とバー
	var places := {"PartyRowHP_%d":PX_CARD_HP_Y,"PartyRowSP_%d":PX_CARD_SP_Y}
	for key in places:
		var stat := body.find_child(key % uid,true,false) as Label
		if stat == null: continue
		stat.reparent(layer)
		Pixel.label(stat,Pixel.digits(),Pixel.DIGIT_SIZE,Color(0,0,0,0))
		stat.add_theme_color_override("font_shadow_color",Color(0,0,0,0))
		stat.position = Vector2(PX_CARD_COLUMN_X,places[key])
		stat.size = Vector2(bar_w,16)
		stat.draw.connect(_draw_stat_pixel.bind(stat,bar_w,column_w))
	var bars := {"PartyRowHPBar_%d":PX_CARD_HP_BAR_Y,"PartyRowSPBar_%d":PX_CARD_SP_BAR_Y}
	for key in bars:
		var bar := body.find_child(key % uid,true,false) as ProgressBar
		if bar == null: continue
		var hp: bool = str(key).begins_with("PartyRowHP")
		bar.reparent(layer)
		bar.add_theme_stylebox_override("background",Pixel.empty_box(Vector4.ZERO))
		bar.add_theme_stylebox_override("fill",Pixel.empty_box(Vector4.ZERO))
		bar.custom_minimum_size = Vector2(bar_w,6)
		bar.position = Vector2(PX_CARD_COLUMN_X,bars[key])
		bar.size = Vector2(bar_w,6)
		bar.draw.connect(func(): Pixel.draw_bar(bar,Rect2(Vector2.ZERO,bar.size),float(bar.ratio),0.0,Pixel.HP_HI if hp else Pixel.SP_HI,Pixel.HP if hp else Pixel.SP))
	body.visible = false
	# 下の行: ACTIVE（▶ とドットの字）と、覚醒している間だけ「覚醒 残りN」の札
	var chips := HBoxContainer.new()
	chips.name = "PartyRowChips_%d" % uid
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.add_theme_constant_override("separation",8)
	layer.add_child(chips)
	chips.position = Vector2(6,PX_CARD_CHIPS_Y)
	chips.size = Vector2(card_w-6,24)
	var chip := PanelContainer.new()
	chip.name = "PartyRowActive_%d" % uid
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel",Pixel.empty_box(Vector4(14,0,0,0)))
	var chip_text := Label.new()
	chip_text.text = "ACTIVE"
	chip_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	chip_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Pixel.label(chip_text,Pixel.digits(),Pixel.DIGIT_SIZE,Pixel.YELLOW)
	chip.add_child(chip_text)
	chip.draw.connect(func(): Pixel.draw_cursor(chip,Vector2(2,roundf(chip.size.y*0.25)*2.0-2.0),Pixel.YELLOW))
	chips.add_child(chip)
	var awakening := PanelContainer.new()
	awakening.name = "PartyRowAwakening_%d" % uid
	awakening.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 札は字だけ（桃色）。枠を付けると 20px の字の上下が詰まる（2026-12-16 の確認）
	awakening.add_theme_stylebox_override("panel",Pixel.empty_box(Vector4.ZERO))
	var awakening_text := Label.new()
	awakening_text.name = "PartyRowAwakeningText_%d" % uid
	awakening_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	Pixel.label(awakening_text,Pixel.small(),Pixel.SMALL_SIZE,Pixel.AWAKENED_TEXT)
	awakening_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	awakening.add_child(awakening_text)
	chips.add_child(awakening)
	RBMBattlePresenter.apply_awakening_chip(card,uid,unit != null and unit.awakened and unit.hp > 0,unit.awakening_turns_left if unit != null else 0)
	card.set_meta("active_chip",chip)
	card.set_meta("face_frame",frame)
	card.draw.connect(_draw_card_pixel.bind(card))
	var fit := _fit_card_chips.bind(card)
	chip.visibility_changed.connect(fit)
	awakening.visibility_changed.connect(fit)
	awakening_text.minimum_size_changed.connect(fit)
	_fit_card_chips(card)

## 下の行に ACTIVE と覚醒の札の両方が入らない時（英語の「Awakened 2 left」・味方4人）は、ACTIVE の字を省いて ▶ だけにする
## （行動中は額の黄色い縁・頭の上の ▼・コマンドの欄の名前でも分かる）。隣のカードへはみ出さない。
func _fit_card_chips(card: Control) -> void:
	var chip := card.get_meta("active_chip") as Control
	var awakening := card.find_child("PartyRowAwakening_%d" % int(card.get_meta("unit_id")),true,false) as Control
	if chip == null or awakening == null: return
	var text := chip.get_child(0) as Control
	# 行の部品は中身に合わせて広がるので、カードの幅で測る
	var room := card.custom_minimum_size.x-6.0
	var need := 14.0+text.get_combined_minimum_size().x+8.0+awakening.get_combined_minimum_size().x
	text.visible = not (chip.visible and awakening.visible and need > room)

## カードの間の点線（2枚目から、左の すき間 の真ん中に縦に）。
func _draw_card_pixel(card: Control) -> void:
	if card.get_index() == 0: return
	Pixel.draw_vdots(card,Vector2(-PX_CARD_GAP*0.5,0),card.size.y,Color(Pixel.LIGHT,0.8))

## 名前の後ろに付ける「（戦闘不能）」から、かっこを取った字（英語は前に空白がある " (Down)"。2027-01-02 まで "(DOWN" と出ていた）。
static func fallen_word(suffix: String) -> String:
	return suffix.strip_edges().trim_prefix("（").trim_suffix("）").trim_prefix("(").trim_suffix(")").strip_edges()

## 名前: 24px（PixelMplus12）で入らなければ 20px（PixelMplus10）、それでも入らなければ「…」。すぐ後ろに属性の印。
## 「（戦闘不能）」は名前の後ろに付けず、下の行（ACTIVE の場所。戦闘不能の味方は行動しない）に札として出す（名前を切らない）。
## 部品の幅（l.size）は、持っている文字（「（戦闘不能）」も入る）の長さまで勝手に広がるので、列の幅で測る（2026-12-26）。
func _draw_name_pixel(l: Label, mark: Texture2D, column_w: float) -> void:
	var text := l.text
	var down_suffix := tr("（戦闘不能）")
	var downed := not down_suffix.is_empty() and text.ends_with(down_suffix) and text.length() > down_suffix.length()
	if downed: text = text.substr(0,text.length()-down_suffix.length())
	var room := column_w-mark.get_width()-2.0
	var font := Pixel.jp()
	var font_size := Pixel.JP_SIZE
	if Pixel.text_width(font,text,font_size) > room:
		font = Pixel.small()
		font_size = Pixel.SMALL_SIZE
		if Pixel.text_width(font,text,font_size) > room:
			while text.length() > 1 and Pixel.text_width(font,text+"…",font_size) > room:
				text = text.substr(0,text.length()-1)
			text += "…"
	# 字の上端をカードの上（名前の部品の y=4）に。20px の字は 24px の字の真ん中にそろえる。
	var base := 26.0 if font_size == Pixel.JP_SIZE else 24.0
	Pixel.draw_text(l,font,Vector2(0,base),text,font_size,Pixel.WHITE)
	var w := ceilf(Pixel.text_width(font,text,font_size)/2.0)*2.0
	l.draw_texture(mark,Vector2(w+2.0,10.0))
	if downed:
		# 下の行の位置（カードの中の座標から、名前の位置を引く）に「戦闘不能」の札
		var word := fallen_word(down_suffix)
		var at := Vector2(6.0-PX_CARD_COLUMN_X,PX_CARD_CHIPS_Y-PX_CARD_NAME_Y)
		if Pixel.can_digits(word.to_upper()):
			Pixel.draw_text(l,Pixel.digits(),at+Vector2(0,18),word.to_upper(),Pixel.DIGIT_SIZE,Pixel.HP_HI)
		else:
			Pixel.draw_text(l,Pixel.small(),at+Vector2(0,20),word,Pixel.SMALL_SIZE,Pixel.HP_HI)

## HP・SP: 左に見出し（HP は黄色、SP は水色）、右にそろえて数値（"408/450"）。数値が長くて見出しと重なる時は見出しを省く。
func _draw_stat_pixel(stat: Label, bar_w: float, column_w: float) -> void:
	var text := stat.text
	var cut := text.find(" ")
	var head := text.substr(0,cut) if cut > 0 else text
	var value := text.substr(cut+1).replace(" ","") if cut > 0 else ""
	var digits := Pixel.digits()
	var place := pixel_stat_place(head,value,bar_w,column_w)
	if place["head"]:
		Pixel.draw_text(stat,digits,Vector2(0,14),head,Pixel.DIGIT_SIZE,Pixel.YELLOW if head == "HP" else Pixel.SP_CAPTION)
	Pixel.draw_text(stat,digits,Vector2(float(place["right"])-Pixel.text_width(digits,value,Pixel.DIGIT_SIZE)+Pixel.U,14),value,Pixel.DIGIT_SIZE,Pixel.WHITE)

## HP・SP の見出しを出すか（head）と、数値の右はし（right）。ふだんはバーの右はしにそろえる。4人の時、けたの多い HP（最大 99999）は
## バーより長い: 4けたは見出しごと列の幅いっぱい、5けたは見出しを省いて左はしから。戦闘の間に数が減っても見出しと「/最大」が
## 動かないよう、いちばん長い形（最大/最大）で決める。部品の幅（stat.size）は文字の長さまで勝手に広がるので使わない
## （2026-12-26。広がった幅の右にそろえて、数の後ろが隣のカードの顔の下に隠れていた）。
static func pixel_stat_place(head: String, value: String, bar_w: float, column_w: float) -> Dictionary:
	var top := value.get_slice("/",1) if value.contains("/") else ""
	var longest := value if top.is_empty() else top+"/"+top
	var digits := Pixel.digits()
	var value_w := Pixel.text_width(digits,longest,Pixel.DIGIT_SIZE)-Pixel.U
	var both_w := Pixel.text_width(digits,head,Pixel.DIGIT_SIZE)+4.0+value_w
	if both_w <= column_w: return {"head": true, "right": maxf(bar_w,both_w)}
	return {"head": false, "right": maxf(bar_w,value_w)}

func _apply_pixel_active() -> void:
	for card in view._party_rows.get_children():
		if not card.has_meta("hud_c"): continue
		var active := int(card.get_meta("unit_id")) == _active_unit
		if card.has_meta("hud_active") and bool(card.get_meta("hud_active")) == active: continue
		card.set_meta("hud_active",active)
		(card.get_meta("active_chip") as Control).visible = active
		var frame := card.get_meta("face_frame") as Control
		var tint: Color = frame.get_meta("tint",Pixel.LIGHT)
		frame.add_theme_stylebox_override("panel",Pixel.face_box(Pixel.YELLOW if active else Pixel.WHITE,tint.darkened(0.55),tint.darkened(0.3)))
		card.queue_redraw()
	_apply_command_state()

## 行動順の1人分（ドット絵の窓）: 顔だけの絵を額に入れ、今の番は大きく黄色い縁。顔と顔の間に小さな ▶、戦闘不能は ×。
func _decorate_turn_row_pixel(row: Control, entry: Dictionary) -> void:
	var current: bool = entry["status"] == RBMBattleUiKit.TURN_ORDER_STATUS_CURRENT
	var is_boss: bool = entry["is_boss"]
	var content := row.get_child(0) as BoxContainer
	if not row.has_meta("hud_c"):
		row.set_meta("hud_c",true)
		row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content.add_theme_constant_override("separation",0)
		(content.get_child(0) as Control).visible = false
		(content.get_child(1) as Control).visible = false
		var face := PanelContainer.new()
		face.name = "TurnOrderFace"
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(face)
		content.move_child(face,1)
		row.draw.connect(_draw_turn_row_marks_pixel.bind(row))
	row.add_theme_stylebox_override("panel",Pixel.empty_box(Vector4.ZERO))
	row.tooltip_text = (content.get_child(content.get_child_count()-1) as Label).text
	var frame := content.get_child(1) as PanelContainer
	frame.add_theme_stylebox_override("panel",Pixel.face_box(Pixel.YELLOW if current else Pixel.WHITE,Color("5a1620") if is_boss else Color("1a2050")))
	var asset := _boss_asset() if is_boss else str(entry.get("character_id",""))
	if frame.get_child_count() == 0 or str(frame.get_meta("face_asset","")) != asset:
		for old in frame.get_children():
			frame.remove_child(old)
			old.queue_free()
		# 行動順の顔は今までと同じ切り出し（ボスは顔の範囲、味方は胸までの絵）
		frame.add_child(RBMBattleUiKit.build_face_portrait(asset,PX_FACE_WAITING,"TurnOrderFacePortrait"))
		frame.set_meta("face_asset",asset)
	var side := PX_FACE_CURRENT if current else PX_FACE_WAITING
	(frame.get_child(0) as Control).custom_minimum_size = Vector2(side,side)
	row.set_meta("hud_turn_current",current)
	row.queue_redraw()

func _draw_turn_row_marks_pixel(row: Control) -> void:
	var middle := roundf(row.size.y*0.25)*2.0
	if row.get_index() > 0:
		var x := -PX_FACE_GAP*0.5-2.0
		for k in range(-2,3):
			row.draw_rect(Rect2(x,middle+k*Pixel.U,(3-absi(k))*Pixel.U,Pixel.U),Pixel.LIGHT)
	if bool((row.get_meta("turn_order_entry",{}) as Dictionary).get("is_downed",false)):
		var box := Pixel.snap(Rect2(Vector2.ZERO,row.size).grow(-6))
		var steps := int(box.size.x/Pixel.U)-1
		for pass_i in 2:
			var color := Pixel.DARK if pass_i == 0 else Pixel.HP
			var shift := Vector2(Pixel.U,Pixel.U) if pass_i == 0 else Vector2.ZERO
			for k in steps:
				row.draw_rect(Rect2(box.position+shift+Vector2(k,k)*Pixel.U,Vector2(Pixel.U*2,Pixel.U*2)),color)
				row.draw_rect(Rect2(box.position+shift+Vector2(steps-1-k,k)*Pixel.U,Vector2(Pixel.U*2,Pixel.U*2)),color)

# ---------------------------------------------------------------------------
# メニュー（やり直す・REWIND・やめる。2026-12-14 01C）

## 右上の「メニュー」と、押すと下に開く欄。中のボタンは各画面が持つ今までの物（名前・処理・確認はそのまま）を移すだけ。
func _build_menu(hud: Control) -> void:
	_menu_button = Button.new()
	_menu_button.name = "BattleMenuButton"
	_menu_button.text = "≡ "+tr("メニュー")
	_menu_button.set_meta("world_skip",true)
	hud.add_child(_menu_button)
	_menu_button.position = Vector2(SIDE_X+128,SIDE_BUTTONS_Y)
	_menu_button.size = Vector2(SIDE_W-128,SIDE_BUTTON_H)
	if pixel:
		# ドット絵の窓: ≡ はドットの小さな絵（字体に頼らない）。英語はドットの大文字（MENU）。
		var menu_text := tr("メニュー")
		_menu_button.text = menu_text.to_upper() if Pixel.can_digits(menu_text.to_upper()) else menu_text
		_menu_button.set_meta("px_icon",Pixel.icon("menu_small"))
		_menu_button.position = Vector2(SIDE_X+128,PX_SIDE_Y)
		_menu_button.size = Vector2(SIDE_W-128,PX_SIDE_H)
	_menu_button.pressed.connect(toggle_menu)
	# 欄の外を押すと閉じる（戦闘のボタンは同時に押されない）
	_menu = Control.new()
	_menu.name = "BattleMenu"
	_menu.visible = false
	_menu.z_index = Z_WINDOW - Z_HUD
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	if pixel:
		_menu.set_meta("world_skip",true)
		_menu.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hud.add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed: close_menu())
	_menu_panel = _panel(_menu,Rect2(0,0,MENU_W,100),"BattleMenuPanel",true)
	_menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if view.get("_restart_button") is Button:
		place(view._restart_button,_menu_panel,Rect2(MENU_PAD,MENU_PAD,180,MENU_BUTTON_H))
		view._restart_button.icon = null if pixel else HudStyle.icon("restart")
	if view.get("_rewind_list") != null:
		_menu_rewind_caption = _caption(_menu_panel,"REWIND",Vector2(MENU_PAD+2,MENU_PAD),"BattleMenuRewindCaption")
		var rewind_scroll: Control = view._rewind_list.get_parent()
		rewind_scroll.custom_minimum_size = Vector2.ZERO
		if rewind_scroll is ScrollContainer:
			(rewind_scroll as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			if pixel:
				Pixel.style_scrollbar((rewind_scroll as ScrollContainer).get_v_scroll_bar())
			else:
				RBMChallengeListStyle.style_scrollbar((rewind_scroll as ScrollContainer).get_v_scroll_bar())
		place(rewind_scroll,_menu_panel,Rect2(MENU_PAD,MENU_PAD,180,MENU_REWIND_ROW))
	place(view._quit_button,_menu_panel,Rect2(MENU_PAD,MENU_PAD,180,MENU_BUTTON_H))
	RBMDesktop.guard_focus(_menu,view,[_menu_button]) # メニューのボタンは、もう一度押すと閉じるので選べるまま

## メニューの中のボタン（上から順）。
func _menu_buttons() -> Array[Button]:
	var out: Array[Button] = []
	if view.get("_restart_button") is Button: out.append(view._restart_button)
	if view.get("_rewind_list") != null:
		for b in view._rewind_list.get_children():
			if b is Button and not b.is_queued_for_deletion(): out.append(b)
	out.append(view._quit_button)
	return out

## 欄の大きさを中身（REWIND できるターンの数・言語ごとの文字の幅）に合わせる。
func _layout_menu() -> void:
	var font := _menu_button.get_theme_font("font")
	var width := MENU_W-MENU_PAD*2
	var rewinds := 0
	for b in _menu_buttons():
		var icon_width := 26.0 if b.icon != null else 0.0
		if pixel:
			# ドット絵の窓: 字は各ボタンの字体と大きさで測る。左に ▶ の場所（20px）と余白
			width = maxf(width,ceilf(b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x)+icon_width+20.0+30.0+12.0)
		else:
			width = maxf(width,ceilf(font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+icon_width+26.0)
		if b.get_parent() == view.get("_rewind_list"):
			rewinds += 1
			b.custom_minimum_size.y = MENU_REWIND_ROW-6
		# 選んだら欄を閉じる（確認の窓・やり直した後の画面に重ねない）
		if not b.has_meta("menu_close"):
			b.set_meta("menu_close",true)
			b.pressed.connect(close_menu)
	var y := MENU_PAD
	if view.get("_restart_button") is Button:
		_menu_place(view._restart_button,y,width,MENU_BUTTON_H)
		y += MENU_BUTTON_H+8
	if _menu_rewind_caption != null:
		var scroll: Control = view._rewind_list.get_parent()
		_menu_rewind_caption.visible = rewinds > 0
		scroll.visible = rewinds > 0
		if rewinds > 0:
			_menu_rewind_caption.position.y = y
			y += 20
			(view._rewind_list as BoxContainer).add_theme_constant_override("separation",6)
			var height := minf(rewinds,MENU_REWIND_ROWS)*MENU_REWIND_ROW-6
			_menu_place(scroll,y,width,height)
			y += height+12
	_menu_place(view._quit_button,y,width,MENU_BUTTON_H)
	y += MENU_BUTTON_H+MENU_PAD
	_menu_panel.size = Vector2(width+MENU_PAD*2,y)
	_menu_panel.position = Vector2(SIDE_X+SIDE_W-_menu_panel.size.x,(PX_SIDE_Y+PX_SIDE_H+8) if pixel else (SIDE_BUTTONS_Y+SIDE_BUTTON_H+6))

func _menu_place(c: Control, y: float, width: float, height: float) -> void:
	c.position = Vector2(MENU_PAD,y)
	c.size = Vector2(width,height)

func menu_is_open() -> bool:
	return is_instance_valid(_menu) and _menu.visible

func toggle_menu() -> void:
	if menu_is_open():
		close_menu()
		return
	_layout_menu()
	_menu.visible = true

## メニューを閉じる。開いていた時だけ true（Esc の処理が「閉じただけ」かを知るため）。
func close_menu() -> bool:
	if not menu_is_open():
		return false
	_menu.visible = false
	return true

## 今のボスの絵（覚醒した後は覚醒後の絵）。ステージが今出している絵に合わせる。
func _boss_asset() -> String:
	if is_instance_valid(stage) and not str(stage._asset_ids.get("boss","")).is_empty():
		return str(stage._asset_ids["boss"])
	return RBMVisualAssets.boss_asset(view._boss_appearance_id)

## 味方の足元の影（案C）。横は今の足元、縦は立っている地面（跳んでも影は地面に残る）。味方の絵が隠れている間
## （専用の技の演出が自分で絵を描く間など）は薄くして消す。戦闘の状態には触れない。
## 場所か濃さが変わった時だけ描き直し、1人分の5つの円はまとめて描く（毎コマ20個の円を作り直すと、ANGLE で1コマ約3ミリ秒かかる）。
class GroundShadows extends Control:
	const ShapeBatch := preload("res://src/bossmaker/visuals/rbm_shape_batch.gd")
	const FADE_TIME := 0.12
	var stage: Control
	var _alpha: Dictionary = {}
	var _batch := ShapeBatch.new()
	## いま描いてある影 [[場所, 濃さ]]
	var _shown: Array = []
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		if not is_instance_valid(stage):
			return
		for key in stage._party_keys:
			var visual: Control = stage._visuals.get(key)
			var target := 1.0 if is_instance_valid(visual) and visual.visible else 0.0
			_alpha[key] = move_toward(float(_alpha.get(key,target)),target,delta/FADE_TIME)
		_refresh.call_deferred()   # ほかの部品がこのコマの分を動き終えた後の場所で見る
	func _refresh() -> void:
		if not is_instance_valid(stage):
			return
		var now := _now()
		if now != _shown:
			_shown = now
			queue_redraw()
	func _now() -> Array:
		var out := []
		for key in stage._party_keys:
			var visual: Control = stage._visuals.get(key)
			var a := float(_alpha.get(key,0.0))
			if not is_instance_valid(visual) or a <= 0.0 or not stage._homes.has(key):
				continue
			var foot := Vector2.ZERO
			if visual.has_method("foot_position"):
				foot = visual.call("foot_position")
			out.append([Vector2((visual.position+foot).x,(Vector2(stage._homes[key])+foot).y+float(stage.ground_shift.get(key,0.0))-2).round(),a])
		return out
	func _draw() -> void:
		for shadow in _shown:
			var a := float(shadow[1])
			draw_set_transform(shadow[0],0,Vector2(1,0.28))
			for k in range(4,0,-1):
				_batch.circle(Vector2.ZERO,22+k*5,Color(0,0,0,0.12*a))
			_batch.circle(Vector2.ZERO,22,Color(0,0,0,0.34*a))
			_batch.flush(self)
		draw_set_transform(Vector2.ZERO)

## 行動を選んでいる味方の頭の上の印（水色の菱形と輪）。
class ActiveMarker extends Control:
	var pixel := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if pixel:
			# ドット絵の窓: 黄色の ▼（昔の RPG のカーソル）
			RBMBattleHudPixel.draw_down_cursor(self,Vector2(0,10))
			return
		draw_colored_polygon(PackedVector2Array([Vector2(0,-9),Vector2(7,0),Vector2(0,9),Vector2(-7,0)]),HudStyle.CYAN)
		draw_arc(Vector2.ZERO,12,0,TAU,24,Color(HudStyle.CYAN,0.35),2)
