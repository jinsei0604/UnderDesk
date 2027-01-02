class_name RBMCreatorUiKit
extends RefCounted

## Creator本体UI刷新（2026-09-04）——STEP1〜6（Creator各工程）専用の
## 共通デザインシステム。
##
## 背景（ユーザー指示§1）: Home／作成入口／作成方法選択画面は世界観を強く
## 見せる画面（濃紺＋金の意匠、RBMCreatorEntry.METHOD_*／ModeChoice*系・
## ENTRY_*系、いずれも無改修のまま維持）だった。Creator本体（実際にボスを
## 作り込むSTEP1〜6）は役割が異なり、「ファンタジー世界観を残した、使い
## やすい編集ツール」（世界観30%／操作性70%）を目標とする——このファイルは
## その専用パレット・Theme・再利用可能なControl生成ヘルパーを集約する。
##
## 適用範囲（重要）: このThemeはRBMCreatorMain._steps_root（STEP1〜6の
## 6ビューだけが属するControl）へのみ適用する。TEST BATTLE／Clear Check／
## 保存画面／外見選択ピッカーは、_steps_rootの外側（root_columnの兄弟）に
## 位置するため、引き続き既存のRBMUiTheme（RBMCreatorEntry.theme経由の
## カスケード、暖色の銅アクセント）を使い続ける——それらの画面が既に依存
## しているHPBar/SPBar/SecondaryButton等のVariationを、この新Themeが
## 一切定義していないTheme resourceへ差し替えてしまう回帰リスクを、
## 「適用対象を最初から分ける」ことで構造的に避けている。
##
## 色（§2）: 金は一切使用しない。黒に近い濃紺／ダークネイビー／青灰色／
## 低彩度で青みを持つ落ち着いた銀／アイボリー寄りの白のみ。強い発光・
## ネオン表現は使わない。
##
## Note: STEP1〜6の個々の画面（rbm_creator_step2_stats.gd等）が既に使って
## いる`RBMUiTheme.VARIATION_SECONDARY_BUTTON`（キャンセル/削除ボタン等）は
## 文字列"SecondaryButton"の定数参照でしかないため、_steps_root配下では
## Godotのtheme_type_variation解決が「祖先の中で最も近いTheme resource」
## （＝このファイルがbuild_theme()した新Theme）を見るようになり、既存の
## 呼び出しコードを1行も変更せずに新しい配色へ自動的に切り替わる——
## VARIATION_SECONDARY_BUTTONという同じ文字列をこのファイルでも意図的に
## 再利用している。

# =============================================================================
# パレット（最小限、固定。金は使用しない）
# =============================================================================

## UI再配色パス(承認済みプレビュー基準): 金/銀パレットから、ほぼ黒に近い
## 濃紺+青緑〜シアンへ全面差し替え。定数名(COLOR_SILVER*)は既存呼び出し
## 側を一切変更せずに済むようそのまま維持し、値だけを置き換えている。
##
## 重要: このThemeが生成するStyleBoxFlatは、実行時にsrc/bossmaker/
## rbm_world_ui.gd(全画面共通の「採用されたドット絵世界観」レイヤー、
## RBMCreatorMain._refresh_world_ui()経由で毎回自動適用される)の
## convert_style()によってStyleBoxTexture(ピクセルアート調9-sliceフレーム)
## へ丸ごと変換される——角丸(CORNER_RADIUS)・グロー(shadow)はその変換で
## 破棄されるため、ここでは色の値だけを変える。実際の枠の「形」や
## Creator専用ボタンの金→シアン差し替えはrbm_world_ui.gd側
## (creator_layout()/creator_selection())で行う。
const COLOR_PANEL := Color("#0b0f14")           # STEP画面のパネル/カード背景
const COLOR_PANEL_BORDER := Color("#2f5b61")     # パネル/枠線（青緑〜シアン）
const COLOR_BAR_BACKGROUND := Color("#05070a")   # 入力欄などの最も暗い地色

const COLOR_TEXT_PRIMARY := Color("#eef5f6")     # 白〜薄い青灰色
const COLOR_TEXT_SECONDARY := Color("#93a7ac")   # 補助文字（青緑がかった灰色）
const COLOR_TEXT_DISABLED := Color("#5a6270")

## アクセント（旧: 銀／青銀 → 新: 青緑〜シアン。選択中/主要操作だけが
## COLOR_SILVER_BRIGHTの明るいシアンになる）。
const COLOR_SILVER := Color("#3e747b")
const COLOR_SILVER_BRIGHT := Color("#43efff")
const COLOR_SILVER_DIM := Color("#2a4d52")

## 通常ボタン（Button既定、§9）。
const COLOR_BUTTON_BASE := Color("#0e161a")
const COLOR_BUTTON_BASE_HOVER := Color("#132227")
const COLOR_BUTTON_BASE_PRESSED := Color("#0a1215")
const COLOR_BUTTON_BASE_DISABLED := Color("#0a0d10")

## 副系統（戻る等、控えめ、§10「副操作なので控えめにします」）。
const COLOR_SECONDARY := Color("#0b0f14")
const COLOR_SECONDARY_HOVER := Color("#121c20")
const COLOR_SECONDARY_PRESSED := Color("#070a0d")

## 主要ナビゲーション（次へ、§10「通常ボタンよりわずかに強い銀/青銀」）。
const COLOR_PRIMARY_NAV := Color("#0d2226")
const COLOR_PRIMARY_NAV_HOVER := Color("#123035")
const COLOR_PRIMARY_NAV_PRESSED := Color("#081619")

const CORNER_RADIUS := 4
const BORDER_WIDTH := 1

const FONT_SIZE_SECTION := 21
const FONT_SIZE_BODY := 16
const FONT_SIZE_SMALL := 13

const VARIATION_SECONDARY_BUTTON := "SecondaryButton"
const VARIATION_SECTION_LABEL := "SectionLabel"
const VARIATION_SMALL_LABEL := "SmallLabel"

const BUTTON_CONTENT_MARGIN_H := 16.0
const BUTTON_CONTENT_MARGIN_V := 8.0
const PANEL_CONTENT_MARGIN := 22.0

## build_theme()自体は呼び出しのたび新規Theme resourceを構築する純関数
## （RBMUiTheme.build_theme()と同じ方針）。RBMCreatorMainが_steps_rootへ
## 一度だけ適用する。
static func build_theme() -> Theme:
	var theme := Theme.new()
	_configure_button(theme)
	_configure_secondary_button(theme)
	_configure_label(theme)
	_configure_panel(theme)
	_configure_inputs(theme)
	_configure_h_slider(theme)
	_configure_separator(theme)
	return theme

# -----------------------------------------------------------------------
# Button（既定＝通常ボタン。§9: Normal＝暗い紺、Hover＝わずかな明度差＋
# 銀の縁、Pressed＝Hoverよりわずかに沈む、Focus＝銀の細枠）
# -----------------------------------------------------------------------

static func _configure_button(theme: Theme) -> void:
	theme.set_stylebox("normal", "Button", _box(COLOR_BUTTON_BASE, COLOR_SILVER_DIM))
	theme.set_stylebox("hover", "Button", _box(COLOR_BUTTON_BASE_HOVER, COLOR_SILVER_BRIGHT))
	theme.set_stylebox("pressed", "Button", _box(COLOR_BUTTON_BASE_PRESSED, COLOR_SILVER))
	theme.set_stylebox("disabled", "Button", _box(COLOR_BUTTON_BASE_DISABLED, COLOR_SILVER_DIM))
	theme.set_stylebox("focus", "Button", _focus_box())
	theme.set_color("font_color", "Button", COLOR_TEXT_PRIMARY)
	theme.set_color("font_hover_color", "Button", COLOR_TEXT_PRIMARY)
	theme.set_color("font_pressed_color", "Button", COLOR_TEXT_PRIMARY)
	theme.set_color("font_disabled_color", "Button", COLOR_TEXT_DISABLED)
	theme.set_color("font_focus_color", "Button", COLOR_TEXT_PRIMARY)
	theme.set_font_size("font_size", "Button", FONT_SIZE_BODY)

## SecondaryButton（Theme Type Variation）——キャンセル/削除/戻る等の補助
## 操作。形（角丸・枠線・padding）は通常ボタンと同じまま、塗り色だけを
## より控えめなトーンへ差し替える。
static func _configure_secondary_button(theme: Theme) -> void:
	theme.set_type_variation(VARIATION_SECONDARY_BUTTON, "Button")
	theme.set_stylebox("normal", VARIATION_SECONDARY_BUTTON, _box(COLOR_SECONDARY, COLOR_SILVER_DIM))
	theme.set_stylebox("hover", VARIATION_SECONDARY_BUTTON, _box(COLOR_SECONDARY_HOVER, COLOR_SILVER))
	theme.set_stylebox("pressed", VARIATION_SECONDARY_BUTTON, _box(COLOR_SECONDARY_PRESSED, COLOR_SILVER_DIM))
	theme.set_stylebox("disabled", VARIATION_SECONDARY_BUTTON, _box(Color(COLOR_SECONDARY, 0.5), COLOR_SILVER_DIM))
	theme.set_stylebox("focus", VARIATION_SECONDARY_BUTTON, _focus_box())
	theme.set_color("font_color", VARIATION_SECONDARY_BUTTON, COLOR_TEXT_SECONDARY)
	theme.set_color("font_hover_color", VARIATION_SECONDARY_BUTTON, COLOR_TEXT_PRIMARY)
	theme.set_color("font_pressed_color", VARIATION_SECONDARY_BUTTON, COLOR_TEXT_PRIMARY)
	theme.set_color("font_disabled_color", VARIATION_SECONDARY_BUTTON, COLOR_TEXT_DISABLED)
	theme.set_color("font_focus_color", VARIATION_SECONDARY_BUTTON, COLOR_TEXT_SECONDARY)
	theme.set_font_size("font_size", VARIATION_SECONDARY_BUTTON, FONT_SIZE_BODY)

static func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(CORNER_RADIUS)
	box.set_content_margin_all(0.0)
	box.content_margin_left = BUTTON_CONTENT_MARGIN_H
	box.content_margin_right = BUTTON_CONTENT_MARGIN_H
	box.content_margin_top = BUTTON_CONTENT_MARGIN_V
	box.content_margin_bottom = BUTTON_CONTENT_MARGIN_V
	box.border_width_left = BORDER_WIDTH
	box.border_width_right = BORDER_WIDTH
	box.border_width_top = BORDER_WIDTH
	box.border_width_bottom = BORDER_WIDTH
	box.border_color = border
	box.shadow_size = 0
	box.anti_aliasing = false
	return box

## focus枠——キーボード/ゲームパッド操作向けの、視認性のためだけの細い銀枠
## （光沢・グロー無し）。
static func _focus_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.set_corner_radius_all(CORNER_RADIUS)
	box.border_width_left = BORDER_WIDTH
	box.border_width_right = BORDER_WIDTH
	box.border_width_top = BORDER_WIDTH
	box.border_width_bottom = BORDER_WIDTH
	box.border_color = COLOR_SILVER_BRIGHT
	box.draw_center = false
	return box

## _steps_rootの外側（RBMCreatorMain.root_column直下）に置かれる共有
## ナビゲーション行（戻る/最終確認へ戻る/次へ）向け——このTheme resource
## 自体のカスケードが届かないため、Buttonへ直接StyleBox/文字色を上書きする
## （RBMCreatorEntryのENTRY_*系ボタンと同じ確立済み手法）。これにより、
## TEST BATTLE/Clear Check/保存画面が今も使う既存RBMUiThemeのカスケードには
## 一切触れない。
static func style_secondary_button(button: Button) -> void:
	button.theme_type_variation = ""
	button.add_theme_stylebox_override("normal", _box(COLOR_SECONDARY, COLOR_SILVER_DIM))
	button.add_theme_stylebox_override("hover", _box(COLOR_SECONDARY_HOVER, COLOR_SILVER))
	button.add_theme_stylebox_override("pressed", _box(COLOR_SECONDARY_PRESSED, COLOR_SILVER_DIM))
	button.add_theme_stylebox_override("disabled", _box(Color(COLOR_SECONDARY, 0.5), COLOR_SILVER_DIM))
	button.add_theme_stylebox_override("focus", _focus_box())
	button.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	button.add_theme_color_override("font_hover_color", COLOR_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", COLOR_TEXT_PRIMARY)
	button.add_theme_color_override("font_disabled_color", COLOR_TEXT_DISABLED)
	button.add_theme_color_override("font_focus_color", COLOR_TEXT_SECONDARY)
	button.add_theme_font_size_override("font_size", FONT_SIZE_BODY)

## §10「次へ」——通常ボタンよりわずかに強い銀/青銀の枠・背景。無効状態は
## 視覚的にも判別できるよう、暗く沈んだ塗り＋文字色で表現する。
static func style_primary_nav_button(button: Button) -> void:
	button.theme_type_variation = ""
	button.add_theme_stylebox_override("normal", _box(COLOR_PRIMARY_NAV, COLOR_SILVER))
	button.add_theme_stylebox_override("hover", _box(COLOR_PRIMARY_NAV_HOVER, COLOR_SILVER_BRIGHT))
	button.add_theme_stylebox_override("pressed", _box(COLOR_PRIMARY_NAV_PRESSED, COLOR_SILVER))
	button.add_theme_stylebox_override("disabled", _box(COLOR_BUTTON_BASE_DISABLED, COLOR_SILVER_DIM))
	button.add_theme_stylebox_override("focus", _focus_box())
	button.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", COLOR_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", COLOR_TEXT_PRIMARY)
	button.add_theme_color_override("font_disabled_color", COLOR_TEXT_DISABLED)
	button.add_theme_color_override("font_focus_color", COLOR_TEXT_PRIMARY)
	button.add_theme_font_size_override("font_size", FONT_SIZE_BODY)

# -----------------------------------------------------------------------
# Label（既定＝Body。Section/Smallは明示的にtheme_type_variationを付けた
# Labelのみ適用される）
# -----------------------------------------------------------------------

static func _configure_label(theme: Theme) -> void:
	theme.set_color("font_color", "Label", COLOR_TEXT_PRIMARY)
	theme.set_font_size("font_size", "Label", FONT_SIZE_BODY)

	theme.set_type_variation(VARIATION_SECTION_LABEL, "Label")
	theme.set_color("font_color", VARIATION_SECTION_LABEL, COLOR_TEXT_PRIMARY)
	theme.set_font_size("font_size", VARIATION_SECTION_LABEL, FONT_SIZE_SECTION)

	theme.set_type_variation(VARIATION_SMALL_LABEL, "Label")
	theme.set_color("font_color", VARIATION_SMALL_LABEL, COLOR_TEXT_SECONDARY)
	theme.set_font_size("font_size", VARIATION_SMALL_LABEL, FONT_SIZE_SMALL)

# -----------------------------------------------------------------------
# Panel / PanelContainer（§5: 各設定項目のカード。画面背景よりほんの少し
# 明るい濃紺、非常に細い青灰色/銀の枠、角丸はごく小さく）
# -----------------------------------------------------------------------

static func _configure_panel(theme: Theme) -> void:
	var box := panel_box()
	theme.set_stylebox("panel", "PanelContainer", box)
	theme.set_stylebox("panel", "Panel", box)

## _steps_rootの外側（root_columnの兄弟——ExitConfirmPanel等）にある
## PanelContainer/Panelは_steps_root.themeのカスケードが届かないため、
## この関数でCreator本体の通常カードと全く同じStyleBoxFlatを個別に
## 取得し、add_theme_stylebox_override("panel", ...)で明示付与する。
## _configure_panel()自身もこの同じ関数を使うことで、カスケード経由/
## 個別付与のどちらでも見た目が完全に一致することを保証する。
static func panel_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = COLOR_PANEL
	box.set_corner_radius_all(CORNER_RADIUS)
	box.set_content_margin_all(PANEL_CONTENT_MARGIN)
	box.border_width_left = BORDER_WIDTH
	box.border_width_right = BORDER_WIDTH
	box.border_width_top = BORDER_WIDTH
	box.border_width_bottom = BORDER_WIDTH
	box.border_color = COLOR_PANEL_BORDER
	box.shadow_size = 0
	return box

# -----------------------------------------------------------------------
# 入力UI（§29相当——LineEdit/SpinBox/OptionButton/CheckBox/TextEditが
# Godot標準の見た目のまま浮いて見えないよう、他STEPも含め既存の全入力種類
# を同じ配色で統一する。RBMUiTheme._configure_inputs()と同じ構成を、
# Creator専用パレットへ置き換えて踏襲——STEP2/STEP4/STEP6/STEP7が既に
# 使っているLineEdit/SpinBox/OptionButton/CheckBox/TextEditへ回帰なく
# 適用されることを保証する）。
# -----------------------------------------------------------------------

static func _configure_inputs(theme: Theme) -> void:
	_configure_line_edit(theme)
	_configure_text_edit(theme)
	_configure_option_button(theme)
	_configure_spin_box(theme)
	_configure_check_box(theme)

static func _configure_line_edit(theme: Theme) -> void:
	theme.set_stylebox("normal", "LineEdit", _input_box(COLOR_BAR_BACKGROUND, COLOR_PANEL_BORDER))
	theme.set_stylebox("focus", "LineEdit", _input_box(COLOR_BAR_BACKGROUND, COLOR_SILVER_BRIGHT))
	theme.set_stylebox("read_only", "LineEdit", _input_box(COLOR_BUTTON_BASE_DISABLED, COLOR_PANEL_BORDER))
	theme.set_color("font_color", "LineEdit", COLOR_TEXT_PRIMARY)
	theme.set_color("font_placeholder_color", "LineEdit", COLOR_TEXT_DISABLED)
	theme.set_color("caret_color", "LineEdit", COLOR_TEXT_PRIMARY)
	theme.set_color("selection_color", "LineEdit", Color(COLOR_SILVER, 0.35))
	theme.set_font_size("font_size", "LineEdit", FONT_SIZE_BODY)

static func _configure_text_edit(theme: Theme) -> void:
	theme.set_stylebox("normal", "TextEdit", _input_box(COLOR_BAR_BACKGROUND, COLOR_PANEL_BORDER))
	theme.set_stylebox("focus", "TextEdit", _input_box(COLOR_BAR_BACKGROUND, COLOR_SILVER_BRIGHT))
	theme.set_color("font_color", "TextEdit", COLOR_TEXT_PRIMARY)
	theme.set_color("font_placeholder_color", "TextEdit", COLOR_TEXT_DISABLED)
	theme.set_color("caret_color", "TextEdit", COLOR_TEXT_PRIMARY)
	theme.set_color("selection_color", "TextEdit", Color(COLOR_SILVER, 0.35))
	theme.set_font_size("font_size", "TextEdit", FONT_SIZE_BODY)

static func _configure_option_button(theme: Theme) -> void:
	theme.set_stylebox("normal", "OptionButton", _box(COLOR_BUTTON_BASE, COLOR_SILVER_DIM))
	theme.set_stylebox("hover", "OptionButton", _box(COLOR_BUTTON_BASE_HOVER, COLOR_SILVER_BRIGHT))
	theme.set_stylebox("pressed", "OptionButton", _box(COLOR_BUTTON_BASE_PRESSED, COLOR_SILVER))
	theme.set_stylebox("disabled", "OptionButton", _box(COLOR_BUTTON_BASE_DISABLED, COLOR_SILVER_DIM))
	theme.set_stylebox("focus", "OptionButton", _focus_box())
	theme.set_color("font_color", "OptionButton", COLOR_TEXT_PRIMARY)
	theme.set_color("font_hover_color", "OptionButton", COLOR_TEXT_PRIMARY)
	theme.set_color("font_pressed_color", "OptionButton", COLOR_TEXT_PRIMARY)
	theme.set_color("font_disabled_color", "OptionButton", COLOR_TEXT_DISABLED)
	theme.set_font_size("font_size", "OptionButton", FONT_SIZE_BODY)
	theme.set_stylebox("panel", "PopupMenu", _panel_box())
	theme.set_stylebox("hover", "PopupMenu", _box(COLOR_BUTTON_BASE_HOVER, COLOR_SILVER_BRIGHT))
	theme.set_color("font_color", "PopupMenu", COLOR_TEXT_PRIMARY)
	theme.set_color("font_hover_color", "PopupMenu", COLOR_TEXT_PRIMARY)

static func _configure_spin_box(theme: Theme) -> void:
	theme.set_stylebox("up_background", "SpinBox", _box(COLOR_BUTTON_BASE, COLOR_SILVER_DIM))
	theme.set_stylebox("up_background_hovered", "SpinBox", _box(COLOR_BUTTON_BASE_HOVER, COLOR_SILVER_BRIGHT))
	theme.set_stylebox("up_background_pressed", "SpinBox", _box(COLOR_BUTTON_BASE_PRESSED, COLOR_SILVER))
	theme.set_stylebox("down_background", "SpinBox", _box(COLOR_BUTTON_BASE, COLOR_SILVER_DIM))
	theme.set_stylebox("down_background_hovered", "SpinBox", _box(COLOR_BUTTON_BASE_HOVER, COLOR_SILVER_BRIGHT))
	theme.set_stylebox("down_background_pressed", "SpinBox", _box(COLOR_BUTTON_BASE_PRESSED, COLOR_SILVER))

static func _configure_check_box(theme: Theme) -> void:
	theme.set_color("font_color", "CheckBox", COLOR_TEXT_PRIMARY)
	theme.set_color("font_hover_color", "CheckBox", COLOR_TEXT_PRIMARY)
	theme.set_color("font_pressed_color", "CheckBox", COLOR_TEXT_PRIMARY)
	theme.set_color("font_disabled_color", "CheckBox", COLOR_TEXT_DISABLED)
	theme.set_font_size("font_size", "CheckBox", FONT_SIZE_BODY)
	# チェック/未チェックのアイコンはGodot標準テーマのまま（RBMUiThemeと
	# 同じ判断——独自描画は今回のスコープ外、操作性を優先する）。

# -----------------------------------------------------------------------
# HSlider（Creator本体UIコンセプト確定パス §4——STEP2のHP/ATK/SPD等が使う
# HSliderが、それまでGodot既定の見た目（青系のグロー気味のノブ）のまま
# 残っていたため、Creator専用の意匠へ追加した）。
#
# 背景レール(slider)＝暗い青灰色、進捗部分(grabber_area)＝銀〜青銀、
# つまみ(grabber icon)＝小さくシンプルな銀の縦長バー（丸いモダンUIの
# ノブにはしない——素朴な矩形にとどめる）。Hover/Focus/ドラッグ中は
# Godot自身のSlider内蔵ロジックがgrabber_area_highlight/grabber_highlight
# へ自動的に切り替える——このファイル側は3状態分の見た目を用意するだけで、
# 切り替えタイミング自体は制御しない（強い発光は使わず、進捗部分/つまみが
# わずかに明るくなる程度に留める）。既存のmin_value/max_value/step/
# value_changedシグナル配線には一切関与しない（見た目のみ）。
# -----------------------------------------------------------------------

const SLIDER_TRACK_INSET_PX := 10.0
const SLIDER_GRABBER_SIZE := Vector2i(8, 18)

static func _configure_h_slider(theme: Theme) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = COLOR_BAR_BACKGROUND
	track.set_corner_radius_all(2)
	track.content_margin_top = SLIDER_TRACK_INSET_PX
	track.content_margin_bottom = SLIDER_TRACK_INSET_PX
	track.border_width_left = BORDER_WIDTH
	track.border_width_right = BORDER_WIDTH
	track.border_width_top = BORDER_WIDTH
	track.border_width_bottom = BORDER_WIDTH
	track.border_color = COLOR_PANEL_BORDER
	track.shadow_size = 0
	track.anti_aliasing = false

	var fill := StyleBoxFlat.new()
	fill.bg_color = COLOR_SILVER_DIM
	fill.set_corner_radius_all(2)
	fill.content_margin_top = SLIDER_TRACK_INSET_PX
	fill.content_margin_bottom = SLIDER_TRACK_INSET_PX
	fill.shadow_size = 0
	fill.anti_aliasing = false

	var fill_highlight := StyleBoxFlat.new()
	fill_highlight.bg_color = COLOR_SILVER
	fill_highlight.set_corner_radius_all(2)
	fill_highlight.content_margin_top = SLIDER_TRACK_INSET_PX
	fill_highlight.content_margin_bottom = SLIDER_TRACK_INSET_PX
	fill_highlight.shadow_size = 0
	fill_highlight.anti_aliasing = false

	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill_highlight)
	theme.set_icon("grabber", "HSlider", _slider_grabber_texture(COLOR_SILVER, COLOR_SILVER_DIM))
	theme.set_icon("grabber_highlight", "HSlider", _slider_grabber_texture(COLOR_SILVER_BRIGHT, COLOR_SILVER))
	theme.set_icon("grabber_disabled", "HSlider", _slider_grabber_texture(COLOR_TEXT_DISABLED, COLOR_PANEL_BORDER))

## つまみ用の小さな矩形テクスチャを都度生成する（Theme Iconは StyleBox
## ではなくTexture2Dを要求するため）。同じ配色の組み合わせは使い回す
## （bossmakerテストスイート全体でbuild_theme()が繰り返し呼ばれるため）。
static var _slider_grabber_texture_cache: Dictionary = {}

static func _slider_grabber_texture(fill: Color, border: Color) -> ImageTexture:
	var key := "%s|%s" % [fill.to_html(), border.to_html()]
	if _slider_grabber_texture_cache.has(key):
		return _slider_grabber_texture_cache[key]
	var size := SLIDER_GRABBER_SIZE
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for x in range(size.x):
		for y in range(size.y):
			var is_border := x == 0 or x == size.x - 1 or y == 0 or y == size.y - 1
			image.set_pixel(x, y, border if is_border else fill)
	var texture := ImageTexture.create_from_image(image)
	_slider_grabber_texture_cache[key] = texture
	return texture

static func _input_box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(CORNER_RADIUS)
	box.set_content_margin_all(0.0)
	box.content_margin_left = 8.0
	box.content_margin_right = 8.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	box.border_width_left = BORDER_WIDTH
	box.border_width_right = BORDER_WIDTH
	box.border_width_top = BORDER_WIDTH
	box.border_width_bottom = BORDER_WIDTH
	box.border_color = border
	box.shadow_size = 0
	box.anti_aliasing = false
	return box

static func _panel_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = COLOR_PANEL
	box.set_corner_radius_all(CORNER_RADIUS)
	box.set_content_margin_all(6.0)
	box.border_width_left = BORDER_WIDTH
	box.border_width_right = BORDER_WIDTH
	box.border_width_top = BORDER_WIDTH
	box.border_width_bottom = BORDER_WIDTH
	box.border_color = COLOR_PANEL_BORDER
	box.shadow_size = 0
	return box

# -----------------------------------------------------------------------
# HSeparator/VSeparator（§4: ヘッダー下の細い区切り線と同系統の色）。
# -----------------------------------------------------------------------

static func _configure_separator(theme: Theme) -> void:
	var box := StyleBoxLine.new()
	box.color = COLOR_PANEL_BORDER
	box.thickness = 1
	theme.set_stylebox("separator", "HSeparator", box)
	var vbox := StyleBoxLine.new()
	vbox.color = COLOR_PANEL_BORDER
	vbox.thickness = 1
	vbox.vertical = true
	theme.set_stylebox("separator", "VSeparator", vbox)

# =============================================================================
# 再利用可能なControl生成ヘルパー（§6/§12: 今後のCreator各工程でも使う
# 「セクション見出し」「共通ヘッダー」）
# =============================================================================

## 共通ヘッダー（§3/§4）: 左に「ボス作成｜<工程名>」、右上に「STEP n / 総数」
## という文字表示のみ——添付デザインにあった横方向の進捗ライン/ノードは
## 採用しない（§3で明示禁止）。下端に極細の銀線＋左端のごく小さな菱形の
## みを添える（唐草・巨大な紋章・豪華な額縁は使わない、§4）。
## title_label/step_labelはRBMCreatorMain._refresh()が現在のSTEPに応じて
## 都度.textを書き換える（このクラス自身は現在STEPの状態を持たない）。
class HeaderBar:
	extends Control

	const DIVIDER_COLOR := Color("#3a4351")
	const DIAMOND_COLOR := Color("#8b98aa")
	## UI再配色パス: rbm_world_ui.gd creator_layout()がheader.custom_minimum_
	## size.yを52pxへ明示的に上書きするため、実際の見た目はそちらが決める
	## (この定数はworld_layout適用前の一瞬・および将来world_ui側の値と
	## 揃える際の参照用に残す)。
	const HEADER_HEIGHT_PX := 60.0
	const DIVIDER_MARGIN_PX := 8.0
	## 実機確認（2026-09-05）: 左右マージン無しだと「STEP n / 総数」が画面
	## 右端ぎりぎりに接し、文字が窮屈/一部切れて見える——他STEP画面が使う
	## 80px規模の左右余白は持たせず（ヘッダーはウィンドウ全幅の常設要素の
	## ため）、視認性のためだけの控えめな余白を確保する。
	const SIDE_MARGIN_PX := 20.0

	var title_label: Label
	var step_label: Label

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0.0, HEADER_HEIGHT_PX)

		var row := HBoxContainer.new()
		row.name = "HeaderRow"
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = SIDE_MARGIN_PX
		row.offset_right = -SIDE_MARGIN_PX
		row.offset_bottom = -DIVIDER_MARGIN_PX
		row.add_theme_constant_override("separation", 16)
		add_child(row)

		title_label = Label.new()
		title_label.name = "HeaderTitleLabel"
		title_label.theme_type_variation = RBMCreatorUiKit.VARIATION_SECTION_LABEL
		title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title_label)

		step_label = Label.new()
		step_label.name = "HeaderStepLabel"
		step_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		step_label.add_theme_color_override("font_color", RBMCreatorUiKit.COLOR_TEXT_SECONDARY)
		row.add_child(step_label)

	func _draw() -> void:
		var y := size.y - 1.0
		draw_line(Vector2(SIDE_MARGIN_PX - 10.0, y), Vector2(size.x - SIDE_MARGIN_PX, y), DIVIDER_COLOR, 1.0)
		var diamond := PackedVector2Array([
			Vector2(4.0, y - 4.0), Vector2(8.0, y), Vector2(4.0, y + 4.0), Vector2(0.0, y),
		])
		draw_colored_polygon(diamond, DIAMOND_COLOR)

# =============================================================================
# Creator UI改修（STEP4統合+最終確認再設計、2026-09-05）—— STEP1〜4共通の
# 左STEPナビ／右BOSS PROFILEパネル。STEP5（最終確認）だけはこのフレーム
# 自体を使わない例外——RBMCreatorMainが_step_nav_column/_boss_profile_panel
# 自身のvisibleをcurrent_step==STEP_COUNTで切り替えるだけで、Container
# （HBoxContainer）が非表示の子を自動的にレイアウトから除外するため、
# 中央のコンテンツ領域は追加コード無しでSTEP5だけウィンドウ幅いっぱいに
# 広がる。
# =============================================================================

## 左STEPナビ（§4/§6）: 装飾を持たない、STEP1〜4の名前一覧のみ。現在の
## STEPだけ明るい文字色＋左端の細い銀アクセントで強調する（横方向の進捗
## ライン/ノードは使わない、HeaderBarと同じ§3の方針）。クリックで該当STEPへ
## 直接移動する——RBMCreatorMain.go_to_step()自体は検証(is_step_valid)を
## 一切行わない既存設計のまま（「編集」ボタン・press_return_to_summary()と
## 同じ、任意のSTEPへ自由に行き来できる既存ナビゲーション哲学を踏襲）。
class StepNavColumn:
	extends Control

	## UI再配色パス: サイズ感を承認済みプレビュー基準へ底上げ。world_ui.gdの
	## creator_selection()はicon/font_color/accent.colorの再配色のみを行い、
	## サイズには触れないため、ここでの変更がそのまま反映される。
	const WIDTH_PX := 196.0
	const ITEM_HEIGHT_PX := 64.0
	const ACCENT_WIDTH_PX := 5.0

	var _rows: Array = []  # [{"button":Button,"accent":ColorRect}]
	var _on_select: Callable

	func setup(step_names: Array, on_select: Callable) -> void:
		_on_select = on_select
		name = "StepNavColumn"
		custom_minimum_size = Vector2(WIDTH_PX, 0.0)
		var column := VBoxContainer.new()
		column.name = "StepNavColumnList"
		column.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(column)
		for i in range(step_names.size()):
			var row := HBoxContainer.new()
			row.name = "StepNavRow_%d" % (i + 1)
			row.custom_minimum_size = Vector2(0.0, ITEM_HEIGHT_PX)
			column.add_child(row)
			var accent := ColorRect.new()
			accent.name = "StepNavAccent_%d" % (i + 1)
			accent.color = Color(RBMCreatorUiKit.COLOR_SILVER_BRIGHT, 0.0)
			accent.custom_minimum_size = Vector2(ACCENT_WIDTH_PX, 0.0)
			row.add_child(accent)
			var button := Button.new()
			button.name = "StepNavButton_%d" % (i + 1)
			button.text = str(step_names[i])
			button.flat = true
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.size_flags_vertical = Control.SIZE_EXPAND_FILL
			button.add_theme_color_override("font_color", RBMCreatorUiKit.COLOR_TEXT_SECONDARY)
			button.add_theme_font_size_override("font_size", 17)
			button.pressed.connect(_on_select.bind(i + 1))
			row.add_child(button)
			_rows.append({"button": button, "accent": accent})

	## 並ぶ STEP を差し替える（HARDCORE は「勝利条件」が増える、2026-10-29）。名前が同じなら何もしない。
	func set_step_names(step_names: Array) -> void:
		var current: Array = []
		for entry in _rows:
			current.append((entry["button"] as Button).text)
		if current == step_names:
			return
		for child in get_children():
			remove_child(child)
			child.queue_free()
		_rows.clear()
		setup(step_names, _on_select)

	func step_count() -> int:
		return _rows.size()

	func set_current_step(step: int) -> void:
		for i in range(_rows.size()):
			var is_current := (i + 1) == step
			var entry: Dictionary = _rows[i]
			var button: Button = entry["button"]
			var accent: ColorRect = entry["accent"]
			button.add_theme_color_override("font_color", RBMCreatorUiKit.COLOR_TEXT_PRIMARY if is_current else RBMCreatorUiKit.COLOR_TEXT_SECONDARY)
			accent.color = Color(RBMCreatorUiKit.COLOR_SILVER_BRIGHT, 1.0 if is_current else 0.0)

## 左の「作っているカセット」と中身の札（2026-12-21 ユーザー決定、パソコンとカセットの世界）。
## 上にカセット（RBMCassette、ラベルに今のボスの絵と名前）、下に紙の札（HP・ATK・SPD の3つの枠、弱点・耐性・行動・覚醒・
## モード（HARDCORE は勝利条件）の行）。RBMCreatorMain._refresh() が各 STEP と同じ時に update(draft) を呼ぶだけの、
## 自分では状態を持たない表示専用の部品——draft のどのメソッドも変えない。
class BossProfilePanel:
	extends Control

	const VisualAssets = preload("res://src/bossmaker/visuals/rbm_visual_assets.gd")
	const HudStyle = preload("res://src/bossmaker/rbm_battle_hud_style.gd")
	## カセット（試作の 75 の大きさ、172 ドット）と同じ幅。
	const WIDTH_PX := 344.0
	const TILE_COLORS := {"HP": Color("c9543f"), "ATK": Color("c98429"), "SPD": Color("3b7ba6")}
	## 枠の幅（試作のドット 60・48・48）
	const TILE_WIDTHS := {"HP": 120.0, "ATK": 96.0, "SPD": 96.0}
	## 札の1行の幅（札の幅から左右の余白を引いた分）と、行の中の部品のすき間。
	const ROW_WIDTH := WIDTH_PX - 6.0 - 24.0
	const ROW_GAP := 4.0
	## 見出しの列の一番小さい幅（試作 38 ドット）
	const KEY_WIDTH := 76.0

	var cassette: RBMCassette
	var _card: PanelContainer
	var _awakening_label: Label
	var _hp_label: Label
	var _atk_label: Label
	var _spd_label: Label
	var _weak_label: Label
	var _resist_label: Label
	var _weak_icon: TextureRect
	var _resist_icon: TextureRect
	var _weak_more: HBoxContainer
	var _resist_more: HBoxContainer
	var _stat_tiles: HBoxContainer
	var _info_keys: Dictionary = {}
	var _actions_label: Label
	var _mode_key: Label
	var _mode_label: Label
	var _weak_row: Control

	func _ready() -> void:
		name = "BossProfilePanel"
		set_meta("desktop_skip", true)  # 自分で紙の見た目を持つ（RBMDesktopCreator.walk の置き換えを受けない）
		custom_minimum_size = Vector2(WIDTH_PX, 0.0)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var scroll := ScrollContainer.new()
		scroll.name = "BossProfileScroll"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
		# 窓が低くて下が切れる時に分かるよう、見えるバーにする（2026-12-11）。
		RBMChallengeListStyle.style_scrollbar(scroll.get_v_scroll_bar())
		add_child(scroll)
		var column := VBoxContainer.new()
		column.name = "BossProfileColumn"
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 16)
		scroll.add_child(column)

		cassette = RBMCassette.new()
		cassette.name = "BossProfileCassette"
		cassette.cart_size = 75
		column.add_child(cassette)

		_card = PanelContainer.new()
		_card.name = "BossProfileCard"
		_card.add_theme_stylebox_override("panel", RBMDesktop.paper_box(12.0))
		_card.set_meta("world_styles", true)
		_card.custom_minimum_size = Vector2(WIDTH_PX - 6.0, 0.0)
		_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		column.add_child(_card)
		var stats := VBoxContainer.new()
		stats.name = "BossProfileStats"
		stats.add_theme_constant_override("separation", 0)
		_card.add_child(stats)
		_stat_tiles = HBoxContainer.new()
		_stat_tiles.name = "BossProfileStatTiles"
		_stat_tiles.add_theme_constant_override("separation", 4)
		stats.add_child(_stat_tiles)
		_hp_label = _stat_tile("HP", "BossProfileHpLabel")
		_atk_label = _stat_tile("ATK", "BossProfileAtkLabel")
		_spd_label = _stat_tile("SPD", "BossProfileSpdLabel")
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 6)
		stats.add_child(gap)

		# 弱点・耐性は1行に並べる（試作の row(250,'弱点',…)）
		_weak_row = _row(stats)
		var weak_key := _key(_weak_row, "弱点：%s", "BossProfileWeakKey")
		_weak_icon = _attr_icon(_weak_row, "BossProfileWeakIcon")
		_weak_more = _more_icons(_weak_row, "BossProfileWeakMoreIcons")
		_weak_label = _value(_weak_row, "BossProfileWeakLabel")
		_weak_label.custom_minimum_size.x = 0
		_weak_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_info_keys[_weak_label] = weak_key
		var resist_key := _key(_weak_row, "耐性：%s", "BossProfileResistKey")
		_resist_icon = _attr_icon(_weak_row, "BossProfileResistIcon")
		_resist_more = _more_icons(_weak_row, "BossProfileResistMoreIcons")
		_resist_label = _value(_weak_row, "BossProfileResistLabel")
		_resist_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_info_keys[_resist_label] = resist_key

		var actions_row := _row(stats)
		var actions_key := _key(actions_row, "行動：%s", "BossProfileActionsKey")
		_actions_label = _value(actions_row, "BossProfileActionsLabel")
		_info_keys[_actions_label] = actions_key

		var awakening_row := _row(stats)
		var awakening_key := _key(awakening_row, "覚醒：%s", "BossProfileAwakeningKey")
		_awakening_label = _value(awakening_row, "BossProfileAwakeningLabel")
		_info_keys[_awakening_label] = awakening_key

		var mode_row := _row(stats, false)
		_mode_key = _key(mode_row, "モード：%s", "BossProfileModeKey")
		_mode_label = _value(mode_row, "BossProfileModeLabel")
		_info_keys[_mode_label] = _mode_key

	## HP・ATK・SPD の枠（試作: 地 #e8dcc0、上に色の線、左上に小さな見出し、右下に点の字の数）。数字の Label を返す。
	func _stat_tile(caption: String, node_name: String) -> Label:
		var tile := PanelContainer.new()
		tile.name = node_name.replace("Label", "Tile")
		tile.custom_minimum_size = Vector2(TILE_WIDTHS[caption], 52)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box := StyleBoxFlat.new()
		box.bg_color = RBMDesktop.PAPER_CELL
		box.border_color = TILE_COLORS[caption]
		box.border_width_top = 4
		box.content_margin_left = 8
		box.content_margin_right = 8
		box.content_margin_top = 4
		box.content_margin_bottom = 2
		tile.add_theme_stylebox_override("panel", box)
		tile.set_meta("world_styles", true)  # 作成画面の枠の差し替え（rbm_world_ui.gd の walk）を受けない
		_stat_tiles.add_child(tile)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(v)
		var head := Label.new()
		head.name = node_name.replace("Label", "Caption")
		head.text = caption
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		RBMDesktop.style_label(head, (TILE_COLORS[caption] as Color).darkened(0.28), false, true)  # 帯と同じ色だと小さい字が読みにくい
		head.add_theme_constant_override("line_spacing", 0)
		v.add_child(head)
		var value := Label.new()
		value.name = node_name
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.add_theme_font_override("font", RBMDesktop.dot_font())
		value.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
		value.add_theme_color_override("font_color", RBMDesktop.INK)
		v.add_child(value)
		return value

	## 札の1行（下に細い線）。
	func _row(parent: Control, rule := true) -> HBoxContainer:
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 2)
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(wrap)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(ROW_GAP))
		row.custom_minimum_size = Vector2(0, 28)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(row)
		if rule:
			var line := ColorRect.new()
			line.color = RBMDesktop.PAPER_RULE
			line.custom_minimum_size = Vector2(0, 2)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wrap.add_child(line)
		return row

	func _key(row: Control, format: String, node_name: String) -> Label:
		var key := Label.new()
		key.name = node_name
		key.set_meta("format", format)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		RBMDesktop.style_label(key, RBMDesktop.GRAY, false, true)
		row.add_child(key)
		return key

	func _value(row: Control, node_name: String) -> Label:
		var value := Label.new()
		value.name = node_name
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.clip_text = true
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		RBMDesktop.style_label(value, RBMDesktop.INK, false, true)
		row.add_child(value)
		return value

	func _attr_icon(row: Control, node_name: String) -> TextureRect:
		var icon := TextureRect.new()
		icon.name = node_name
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.custom_minimum_size = Vector2(22, 0)
		row.add_child(icon)
		return icon

	## 2つ目からの属性の印を並べる所（名前が入りきらない時だけ使う）。
	func _more_icons(row: Control, node_name: String) -> HBoxContainer:
		var box := HBoxContainer.new()
		box.name = node_name
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 2)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.visible = false
		row.add_child(box)
		return box

	static func _text_width(l: Label) -> float:
		return RBMDesktop.font_small().get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x

	## 見出しの列の幅。英語の「Awakening」は 76px に入らず値に重なるので、一番長い見出しに合わせる。
	func _fit_keys() -> void:
		var keys: Array[Label] = []
		var width := KEY_WIDTH
		for value in [_weak_label, _actions_label, _awakening_label, _mode_label]:
			var key: Label = _info_keys[value]
			keys.append(key)
			width = maxf(width, _text_width(key) + 8.0)
		for key in keys:
			key.custom_minimum_size.x = width

	## 弱点と耐性を1行に入れる。名前が入る時は「印＋名前」（幅は字の長さで分ける）、属性が多くて入らない時は
	## 印だけを属性の数だけ並べる（「氷, 雷, …」のように切れると、何が弱点か分からないため。名前は行に乗せると出る）。
	func _fit_attributes(draft: RBMCreatorDraft) -> void:
		var weak_key: Label = _info_keys[_weak_label]
		var resist_key: Label = _info_keys[_resist_label]
		var sides := [[draft.weak_attributes, _weak_icon, _weak_more, _weak_label], [draft.resist_attributes, _resist_icon, _resist_more, _resist_label]]
		var room := ROW_WIDTH - weak_key.custom_minimum_size.x - _text_width(resist_key) - ROW_GAP * 3.0
		for side in sides:
			if (side[1] as TextureRect).visible:
				room -= (side[1] as TextureRect).custom_minimum_size.x + ROW_GAP
		var weak_w := ceilf(_text_width(_weak_label))
		var resist_w := ceilf(_text_width(_resist_label))
		var names_fit := weak_w + resist_w <= room
		var even := maxf(weak_w, resist_w) <= floorf(room / 2.0)
		_weak_label.size_flags_stretch_ratio = 1.0 if even or not names_fit else weak_w
		_resist_label.size_flags_stretch_ratio = 1.0 if even or not names_fit else resist_w
		for side in sides:
			var attributes: Array = side[0]
			var more: HBoxContainer = side[2]
			for old in more.get_children():
				more.remove_child(old)
				old.queue_free()
			more.visible = not names_fit and not attributes.is_empty()
			(side[3] as Label).visible = not more.visible
			if more.visible:
				for i in range(1, attributes.size()):
					_attr_icon(more, "Icon_%s" % attributes[i]).texture = _attribute_icon([attributes[i]])
		if not names_fit and draft.weak_attributes.size() >= 4:
			weak_key.custom_minimum_size.x = _text_width(weak_key) + 8.0
		_weak_row.mouse_filter = Control.MOUSE_FILTER_IGNORE if names_fit else Control.MOUSE_FILTER_PASS
		_weak_row.tooltip_text = "" if names_fit else "%s: %s\n%s: %s" % [weak_key.text, _weak_label.text, resist_key.text, _resist_label.text]

	## 翻訳した「覚醒：%s」などの見出しの部分（「覚醒」・「Awakening」）。
	static func info_key_text(format: String) -> String:
		var line := TranslationServer.translate(format).replace("%s", "")
		for sep in ["：", ": ", ":"]:
			if line.ends_with(sep):
				return line.substr(0, line.length() - sep.length()).strip_edges()
		return line.strip_edges()

	## 実在する Draft のデータだけを出す。hide_core_stats は HP・ATK・SPD と弱点・耐性を一時的に隠す
	## （今は使っていない。2026-12-21 の見た目では、能力を編集している時も左の札は同じまま出す）。
	func update(draft: RBMCreatorDraft, hide_core_stats: bool = false) -> void:
		cassette.set_from_draft(draft)
		_awakening_label.text = awakening_text(draft)
		_hp_label.text = HudStyle.commas(draft.hp)
		_atk_label.text = HudStyle.commas(draft.atk)
		_spd_label.text = HudStyle.commas(draft.spd)
		_weak_label.text = ", ".join(_attribute_labels(draft.weak_attributes)) if not draft.weak_attributes.is_empty() else tr("なし")
		_resist_label.text = ", ".join(_attribute_labels(draft.resist_attributes)) if not draft.resist_attributes.is_empty() else tr("なし")
		_weak_icon.texture = _attribute_icon(draft.weak_attributes)
		_resist_icon.texture = _attribute_icon(draft.resist_attributes)
		_weak_icon.visible = _weak_icon.texture != null
		_resist_icon.visible = _resist_icon.texture != null
		_actions_label.text = actions_text(draft)
		var hardcore := draft.creator_mode == RBMCreatorDraft.CREATOR_MODE_ADVANCED
		_mode_key.set_meta("format", "勝利：%s" if hardcore else "モード：%s")
		_mode_label.text = victory_text(draft) if hardcore else "SIMPLE"
		for value in _info_keys:
			var key: Label = _info_keys[value]
			key.text = info_key_text(str(key.get_meta("format")))
		_fit_keys()
		_fit_attributes(draft)
		_stat_tiles.visible = not hide_core_stats
		for value in [_weak_label, _resist_label]:
			value.visible = value.visible and not hide_core_stats
			(_info_keys[value] as Label).visible = not hide_core_stats
		for icons in [_weak_icon, _resist_icon, _weak_more, _resist_more]:
			(icons as Control).visible = (icons as Control).visible and not hide_core_stats

	## 行動の数（SIMPLE「2つ＋指定1つ」、HARDCORE「3ターンの並び」）。
	static func actions_text(draft: RBMCreatorDraft) -> String:
		if draft.creator_mode == RBMCreatorDraft.CREATOR_MODE_ADVANCED:
			var turns := draft.turn_actions.size() if not draft.turn_actions.is_empty() else draft.action_sequence.size()
			return TranslationServer.translate("%dターンの並び") % turns if turns > 0 else TranslationServer.translate("なし")
		var normal := draft.normal_action_percentages.size()
		var scripted := draft.scripted_actions.size()
		return count_text(normal, scripted)

	## 通常行動と指定行動の数（「2つ＋指定1つ」）。9 までは「つ」、10 からは「個」で数える（「10つ」とは言わない）。
	static func count_text(normal: int, scripted: int = 0) -> String:
		if normal <= 0 and scripted <= 0:
			return TranslationServer.translate("なし")
		if scripted <= 0:
			return _counted(normal)
		if normal <= 0:
			return TranslationServer.translate("指定%s") % _counted(scripted)
		return TranslationServer.translate("%s＋指定%s") % [_counted(normal), _counted(scripted)]

	static func _counted(n: int) -> String:
		return TranslationServer.translate("%dつ" if n < 10 else "%d個") % n

	## 覚醒の条件（無ければ「なし」）。条件が2つ以上なら最初の1つに「など」。
	static func awakening_text(draft: RBMCreatorDraft) -> String:
		if draft.awakening.is_empty():
			return TranslationServer.translate("なし")
		var conditions: Array = draft.awakening.get("conditions", [])
		if conditions.is_empty():
			return TranslationServer.translate("あり")
		var line := RBMActionPatternSummary.condition_line(conditions[0], draft)
		return line if conditions.size() == 1 else TranslationServer.translate("%sなど") % line

	static func victory_text(draft: RBMCreatorDraft) -> String:
		if draft.is_survival_victory():
			return RBMPlural.fix(TranslationServer.translate("%dターン生き残る") % draft.survive_turns())
		return TranslationServer.translate("ボスを撃破する")

	func _attribute_labels(attributes: Array) -> Array:
		var labels: Array = []
		for attribute in attributes:
			var attribute_id := str(attribute)
			labels.append(tr(str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(attribute_id, attribute_id))))
		return labels

	## 属性の小さな印（1つ目の属性）。
	func _attribute_icon(attributes: Array) -> Texture2D:
		if attributes.is_empty():
			return null
		var jp := str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(str(attributes[0]), ""))
		match jp:
			"炎":
				return RBMDesktop.icon_texture("flame", Color("e2542c"), Color("f6b53c"), Color("fff2a8"))
			"氷", "雷", "風", "無":
				return RBMDesktop.icon_texture(RBMDesktop.ELEMENT_ICONS[jp], RBMDesktop.ELEMENT_COLORS[jp])
		return null
