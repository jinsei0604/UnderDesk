class_name RBMDemoWelcome
extends Control

## 体験版の初めての起動だけに出す歓迎画面（2026-10-29 ユーザー確定）。ガイド（RBMDemoGuide）とは別の画面。
## 流れ: 体験版を起動 → タイトルの上にこの画面 →「はじめる」→ この画面を閉じる → すぐにガイドを開く（RBMGameRoot）。
## 製品版では作らない（RBMGameRoot が体験版の時だけ置く）。
## 2026-12-23: 見た目を「パソコンとカセットの世界」の窓にした（ゲーム終了の窓と同じ部品・字は真ん中。言葉は前のまま）。
## 出したかどうかは体験版の保存の置き場（RBMEdition.data_root()）のファイルで覚える（通常の保存・製品版への引き継ぎとは別）。

signal started

const SEEN_FILE := "demo_welcome_seen.json"
const PANEL_SIZE := Vector2(760, 400)

var _start_button: Button
var _title_label: Label
var _thanks_label: Label
var _intro_label: Label

static func seen_path() -> String:
	return RBMEdition.data_root() + "/" + SEEN_FILE

static func was_seen() -> bool:
	return FileAccess.file_exists(seen_path())

static func mark_seen() -> void:
	DirAccess.make_dir_recursive_absolute(RBMEdition.data_root())
	RBMLocalStageRepository._atomic_write(seen_path(), JSON.stringify({"seen": true}))

func _ready() -> void:
	name = "DemoWelcome"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_meta("world_skip", true)
	set_meta("desktop_styles", true)
	var dim := ColorRect.new()
	dim.color = Color(20 / 255.0, 24 / 255.0, 24 / 255.0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := RBMDesktopParts.PcWindow.new()
	panel.name = "DemoWelcomePanel"
	panel.title = "Makers & Challengers"
	panel.size = PANEL_SIZE
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = (-PANEL_SIZE / 2.0).round()
	add_child(panel)
	_title_label = _centered(panel, tr("ようこそ！"), 62, RBMDesktop.SIZE_BIG, true, RBMDesktop.PX, "DemoWelcomeTitle")
	_centered(panel, "Makers & Challengers", 128, RBMDesktop.SIZE, true, RBMDesktop.BLUE, "DemoWelcomeGameName")
	_thanks_label = _centered(panel, tr("体験版をプレイしていただきありがとうございます！"), 186, RBMDesktop.SIZE, false, RBMDesktop.PX, "DemoWelcomeThanks")
	_intro_label = _centered(panel, tr("自分だけのボスを作り、ほかのプレイヤーが作ったボスに挑戦しよう！"), 234, RBMDesktop.SIZE_SMALL, false, Color("6b6355"), "DemoWelcomeIntro")
	_start_button = Button.new()
	_start_button.name = "DemoWelcomeStartButton"
	_start_button.text = tr("はじめる")
	RBMDesktop.style_pc_button(_start_button, RBMDesktop.SIZE, true)
	_start_button.size = Vector2(240, 48)
	_start_button.position = Vector2((PANEL_SIZE.x - 240) / 2.0, PANEL_SIZE.y - 84)
	_start_button.pressed.connect(_on_start_pressed)
	panel.add_child(_start_button)

## 中央ぞろえの文（幅は窓の内側いっぱい。長い英語は折り返す）。
func _centered(parent: Control, text: String, y: float, font_size: int, bold: bool, color: Color, node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(label, color, bold, font_size == RBMDesktop.SIZE_SMALL, font_size)
	label.position = Vector2(24, y)
	label.size = Vector2(PANEL_SIZE.x - 48, 0)
	parent.add_child(label)
	return label

## ホームの言語の切り替えの後に RBMGameRoot が呼ぶ。作った時の言語のまま残る文字を今の言語で付け直す（2026-11-05）。
func refresh_locale() -> void:
	if not is_instance_valid(_start_button):
		return
	_title_label.text = tr("ようこそ！")
	_thanks_label.text = tr("体験版をプレイしていただきありがとうございます！")
	_intro_label.text = tr("自分だけのボスを作り、ほかのプレイヤーが作ったボスに挑戦しよう！")
	_start_button.text = tr("はじめる")

func open_welcome() -> void:
	visible = true
	_start_button.grab_focus()

## 「はじめる」（Enter・Esc も同じ）: 出したことを覚えてから閉じ、started を出す（ガイドを開くのは RBMGameRoot）。
## 先に覚えるので、このあとガイドの途中でゲームを終えても、次の起動で歓迎画面は出ない。
func _on_start_pressed() -> void:
	if not visible:
		return
	mark_seen()
	visible = false
	started.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_start_pressed()
