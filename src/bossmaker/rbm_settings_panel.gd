class_name RBMSettingsPanel
extends Control

## ホームの「設定」で開く画面（2026-11-08）: 全体・BGM・効果音の音量と、全画面／ウィンドウ。値の持ち主は RBMGameSettings。
## BGM のスライダーを動かしている間だけ試聴の曲を流す（効果音・全体は短い音で確かめる）。ホームにメニューの BGM
## （RBMMenuBgm）が流れている時は試聴の曲を重ねない（流れている曲の大きさが変わるので分かる）。
## 2026-12-07: 一番下に「お問い合わせ」（サポートのアドレス・写す・メールを開く。ユーザーが案を承認）。
## 2026-12-21 パソコンとカセットの世界（ユーザー決定の設定 案A、MC_決定版\06_パソコンとカセットの世界\5_ホーム・アカウント・BGM\05_設定.png）:
## ホームの上を少し暗くして、真ん中にパソコンの窓。音量3つ（目盛りつきのつまみと％）・画面（全画面／ウィンドウ）・言語（日本語／English）・
## お問い合わせ（写す・メールを開く）・とじる。寸法は試作（640×360 のドット）の2倍。

signal closed

const Menu := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")
const K := RBMDesktop.K
## 窓（試作 pwin(130,40,380,284)。2026-12-23: お問い合わせの一言が「とじる」に触れ、長い一言は右で切れていたので、2行入るように下を 24px 広げた）
const WINDOW_RECT := Rect2(260, 68, 760, 592)
const PANEL_SIZE := Vector2(760, 592)
## サポートの連絡先（HAMAL の Gmail。2026-12-07 ユーザー指定）
const SUPPORT_EMAIL := "hamal.support@gmail.com"
## 「コピーしました」などを出しておく秒数
const SUPPORT_FEEDBACK_SECONDS := 2.5
## [音量の種類, 見出しの文言, ノードの名前の頭]
const ROWS := [["master", "全体の音量", "Master"], ["bgm", "BGMの音量", "Bgm"], ["se", "効果音の音量", "Se"]]
## 窓の中の位置（ゲームの px、窓の左上から）
const ROW_Y := 52.0
const ROW_STEP := 64.0
const LABEL_X := 36.0
const SLIDER_X := 252.0
const SLIDER_W := 362.0
const PERCENT_X := 632.0
const RADIO_X := 252.0
const RADIO_STEP := 220.0
## 試聴の曲（機械武者の曲。体験版にも入っている）と、触るのをやめてから止めるまでの秒数。
const PREVIEW_BOSS := "musha"
const PREVIEW_HOLD := 1.2

var settings: RBMGameSettings
## 今 BGM が聞こえているか（RBMGameRoot が RBMMenuBgm.is_audible を渡す）。true の時は試聴の曲を流さない。
var bgm_audible: Callable
var _title: Label
var _window: _Window
var _row_labels: Array[Label] = []
var _sliders := {}
var _percents := {}
var _display_label: Label
var _fullscreen_button: _Radio
var _window_button: _Radio
var _language_label: Label
var _japanese_button: _Radio
var _english_button: _Radio
var _chinese_button: _Radio
var _close: Button
var _preview: AudioStreamPlayer
var _preview_left := 0.0
var _dragging := false
var _support_label: Label
var _support_copy: Button
var _support_mail: Button
var _support_feedback: Label
var _support_feedback_left := 0.0
## メールを開く・クリップボードに入れる（テストで差し替える）。
var open_url: Callable = func(url: String) -> Error: return OS.shell_open(url)
var copy_text: Callable = func(text: String) -> void: DisplayServer.clipboard_set(text)

func setup(game_settings: RBMGameSettings) -> void:
	settings = game_settings

func _ready() -> void:
	name = "SettingsPanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_meta("desktop_skip", true)
	set_meta("world_skip", true)
	var dim := _Dim.new()
	dim.name = "SettingsDim"
	add_child(dim)
	_window = _Window.new()
	_window.name = "SettingsWindow"
	_window.set_meta("fx_window", true)  # ホームのアイコンから開く動き（RBMWindowOpenFx）の枠が、この窓の形になる
	_window.position = WINDOW_RECT.position
	_window.size = WINDOW_RECT.size
	add_child(_window)
	# 見出しの字は窓の帯に描く（このラベルは言語の確かめ用に持つだけ）
	_title = Label.new()
	_title.name = "SettingsTitle"
	_title.visible = false
	_window.add_child(_title)
	for i in range(ROWS.size()):
		var row: Array = ROWS[i]
		var y := ROW_Y + i * ROW_STEP
		_row_labels.append(_label(_window, str(row[2]) + "VolumeLabel", Rect2(LABEL_X, y, SLIDER_X - LABEL_X - 8, 36), true))
		_build_slider(_window, str(row[0]), str(row[2]), y)
	_window.rules = [ROW_Y + ROWS.size() * ROW_STEP + 12.0, 0.0]
	var display_y := 268.0
	_display_label = _label(_window, "DisplayLabel", Rect2(LABEL_X, display_y, RADIO_X - LABEL_X - 8, 36), true)
	_fullscreen_button = _radio("FullscreenButton", Rect2(RADIO_X, display_y, RADIO_STEP - 12, 36), func(): _set_fullscreen(true))
	_window_button = _radio("WindowedButton", Rect2(RADIO_X + RADIO_STEP, display_y, RADIO_STEP - 12, 36), func(): _set_fullscreen(false))
	var language_y := 324.0
	_language_label = _label(_window, "LanguageLabel", Rect2(LABEL_X, language_y, RADIO_X - LABEL_X - 8, 36), true)
	_japanese_button = _radio("JapaneseButton", Rect2(RADIO_X, language_y, 128, 36), func(): _set_language("ja"))
	_english_button = _radio("EnglishButton", Rect2(RADIO_X + 140, language_y, 140, 36), func(): _set_language("en"))
	_chinese_button = _radio("ChineseButton", Rect2(RADIO_X + 292, language_y, 148, 36), func(): _set_language("zh"))
	_chinese_button.add_theme_font_override("font", load(RBMDesktop.ZH_FONTS[RBMDesktop.FONT_REGULAR_PATH]))
	_chinese_button.set_meta("own_font", true)
	_window.rules[1] = 372.0
	_build_support(396.0)
	_close = _pc_button("SettingsCloseButton", Rect2(280, 528, 200, 40), close_settings, true)
	_preview = AudioStreamPlayer.new()
	_preview.name = "BgmPreview"
	_preview.bus = RBMBattleBgm.ensure_bus()
	add_child(_preview)
	refresh_locale()
	set_process(false)

func _label(parent: Control, node_name: String, rect: Rect2, bold: bool = false, color: Color = RBMDesktop.PX) -> Label:
	var l := Label.new()
	l.name = node_name
	l.position = rect.position
	l.size = rect.size
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	RBMDesktop.style_label(l, color, bold)
	parent.add_child(l)
	return l

func _pc_button(node_name: String, rect: Rect2, on_pressed: Callable, default_button: bool = false) -> Button:
	var b := Button.new()
	b.name = node_name
	b.position = rect.position
	b.size = rect.size
	RBMDesktop.style_pc_button(b, RBMDesktop.SIZE, default_button)
	b.pressed.connect(on_pressed)
	_window.add_child(b)
	if default_button:
		_window.default_button = b
	return b

func _radio(node_name: String, rect: Rect2, on_pressed: Callable) -> _Radio:
	var b := _Radio.new()
	b.name = node_name
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(on_pressed)
	_window.add_child(b)
	return b

## お問い合わせ: アドレスと「写す」「メールを開く」（メールのアプリが無い PC でも、アドレスを写して使える）。
func _build_support(y: float) -> void:
	_support_label = _label(_window, "SupportLabel", Rect2(LABEL_X, y, RADIO_X - LABEL_X - 8, 36), true)
	var email := _label(_window, "SupportEmailLabel", Rect2(RADIO_X, y, 300, 36))
	email.text = SUPPORT_EMAIL
	_support_feedback = _label(_window, "SupportFeedbackLabel", Rect2(RADIO_X, y + 78, PANEL_SIZE.x - RADIO_X - 36, 52), false, RBMDesktop.GREEN)
	RBMDesktop.style_label(_support_feedback, RBMDesktop.GREEN, false, true)
	_support_feedback.clip_text = true
	_support_copy = _pc_button("SupportCopyButton", Rect2(RADIO_X, y + 36, 180, 40), copy_support_email)
	_support_mail = _pc_button("SupportMailButton", Rect2(RADIO_X + 200, y + 36, 240, 40), open_support_mail)

func copy_support_email() -> void:
	copy_text.call(SUPPORT_EMAIL)
	_show_support_feedback(tr("コピーしました"))

## メールのアプリで、宛先と件名（ゲームの名前と、製品版か体験版か）を入れた新しいメールを開く。
## 本文の下に、調べる時に使う版と OS を入れておく（個人の情報は入れない）。
func open_support_mail() -> void:
	var edition := tr("体験版") if RBMEdition.is_demo() else tr("製品版")
	var subject := tr("Makers & Challengers お問い合わせ（%s）") % edition
	var body := "\n\n----\nMakers & Challengers (%s) / %s %s" % [edition, OS.get_name(), OS.get_version()]
	var err: Error = open_url.call("mailto:%s?subject=%s&body=%s" % [SUPPORT_EMAIL, subject.uri_encode(), body.uri_encode()])
	if err != OK:
		_show_support_feedback(tr("メールを開けませんでした。アドレスをコピーしてください"))

func _show_support_feedback(text: String) -> void:
	_support_feedback.text = RBMDesktop.break_sentences(text, _support_feedback.size.x, RBMDesktop.SIZE_SMALL)
	_support_feedback_left = SUPPORT_FEEDBACK_SECONDS
	set_process(true)

func _build_slider(parent: Control, kind: String, prefix: String, y: float) -> void:
	var slider := HSlider.new()
	slider.name = prefix + "VolumeSlider"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.position = Vector2(SLIDER_X, y)
	slider.size = Vector2(SLIDER_W, 36)
	slider.focus_mode = Control.FOCUS_ALL
	slider.scrollable = false
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.add_theme_stylebox_override("slider", _track(Color("8d8577")))
	slider.add_theme_stylebox_override("grabber_area", _track(RBMDesktop.PT))
	slider.add_theme_stylebox_override("grabber_area_highlight", _track(RBMDesktop.PT.lightened(0.15)))
	slider.add_theme_icon_override("grabber", _grabber(false))
	slider.add_theme_icon_override("grabber_highlight", _grabber(true))
	slider.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	parent.add_child(slider)
	var percent := Label.new()
	percent.name = prefix + "VolumePercent"
	percent.position = Vector2(PERCENT_X, y - 2)
	percent.size = Vector2(96, 40)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	percent.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	RBMDesktop.style_label(percent, RBMDesktop.PX)
	percent.add_theme_stylebox_override("normal", RBMDesktop.inset_box(RBMDesktop.FIELD, 8, 0))
	parent.add_child(percent)
	_sliders[kind] = slider
	_percents[kind] = percent
	_window.sliders.append(slider)
	slider.value_changed.connect(_on_slider_changed.bind(kind))
	slider.drag_started.connect(func(): _dragging = true)
	slider.drag_ended.connect(func(_changed: bool):
		_dragging = false
		_after_change(kind))

## 溝（試作: 濃い縁の中に灰色、つまみまでは赤茶）。高さ6ドット。
static func _track(fill: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = RBMDesktop.PX
	s.set_border_width_all(K)
	s.content_margin_top = 3 * K
	s.content_margin_bottom = 3 * K
	return s

## つまみ（試作: 13×18 ドットの出っ張った四角に縦の線）。
static func _grabber(lit: bool) -> ImageTexture:
	var w := 13
	var h := 18
	var img := Image.create(w * K, h * K, false, Image.FORMAT_RGBA8)
	var put := func(x: int, y: int, ww: int, hh: int, c: Color) -> void:
		img.fill_rect(Rect2i(x * K, y * K, ww * K, hh * K), c)
	put.call(0, 0, w, h, RBMDesktop.PX)
	var face: Color = RBMDesktop.PH if lit else RBMDesktop.PF
	put.call(1, 1, w - 2, h - 2, face)
	put.call(1, 1, w - 2, 1, RBMDesktop.PH)
	put.call(1, 1, 1, h - 2, RBMDesktop.PH)
	put.call(1, h - 2, w - 2, 1, RBMDesktop.PD)
	put.call(w - 2, 1, 1, h - 2, RBMDesktop.PD)
	put.call(6, 4, 1, 10, RBMDesktop.PX)
	return ImageTexture.create_from_image(img)

func refresh_locale() -> void:
	if _title == null:
		return
	_title.text = tr("設定")
	_window.title = _title.text
	for i in range(ROWS.size()):
		_row_labels[i].text = tr(str(ROWS[i][1]))
	_display_label.text = tr("画面")
	_fullscreen_button.text = tr("全画面")
	_window_button.text = tr("ウィンドウ")
	_language_label.text = tr("言語")
	_japanese_button.text = "日本語"  # 各言語の自称（どちらの言語でも同じ）
	_english_button.text = "English"
	_chinese_button.text = "简体中文"
	_close.text = tr("とじる")
	_support_label.text = tr("お問い合わせ")
	_support_copy.text = tr("写す")
	_support_mail.text = tr("メールを開く")
	# 英語で見出しが入らない時は小さい字に
	for l in _row_labels + [_display_label, _language_label, _support_label]:
		var label := l as Label
		var fits := RBMDesktop.font_bold().get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x <= label.size.x
		RBMDesktop.style_label(label, RBMDesktop.PX, fits, not fits)
	_refresh_language_buttons()

func open_settings() -> void:
	for kind in _sliders:
		(_sliders[kind] as HSlider).set_value_no_signal(float(settings.volumes[kind]))
		_update_percent(kind)
	_refresh_display_buttons()
	_refresh_language_buttons()
	visible = true
	(_sliders["master"] as HSlider).grab_focus()

func close_settings() -> void:
	if not visible:
		return
	_stop_preview()
	_support_feedback.text = ""
	_support_feedback_left = 0.0
	visible = false
	closed.emit()

func _update_percent(kind: String) -> void:
	(_percents[kind] as Label).text = "%d%%" % roundi(float(settings.volumes[kind]) * 100.0)

func _refresh_display_buttons() -> void:
	var on := settings.is_fullscreen() if settings.fullscreen_choice == null else bool(settings.fullscreen_choice)
	_fullscreen_button.on = on
	_window_button.on = not on

func _refresh_language_buttons() -> void:
	if _japanese_button == null:
		return
	var l := TranslationServer.get_locale().left(2)
	_japanese_button.on = l == "ja"
	_chinese_button.on = l == "zh"
	_english_button.on = not l in ["ja", "zh"]

func _set_fullscreen(on: bool) -> void:
	settings.set_fullscreen(on)
	_refresh_display_buttons()

## 言語（ホームの右の列の言語のボタンと同じ切り替え。RBMLocale が保存して、画面の文字を付け直す）。
func _set_language(locale: String) -> void:
	var manager := get_node_or_null("/root/RBMLocale")
	if manager != null:
		manager.set_locale(locale)
	_refresh_language_buttons()
	var b: _Radio = {"ja": _japanese_button, "zh": _chinese_button}.get(locale, _english_button)
	if is_instance_valid(b) and is_visible_in_tree():
		b.grab_focus.call_deferred()

func _on_slider_changed(value: float, kind: String) -> void:
	settings.set_volume(kind, value)
	_update_percent(kind)
	if kind == "bgm":
		_start_preview()
	elif not _dragging:
		_after_change(kind)

## 音量を決めた時（ドラッグを離した・キーで動かした）に、短い音で確かめる。
func _after_change(kind: String) -> void:
	if kind != "bgm":
		preload("res://src/bossmaker/rbm_audio.gd").cue(settings.get_parent(), "ui_confirm")

func _start_preview() -> void:
	if bgm_audible.is_valid() and bool(bgm_audible.call()) and not _preview.playing:
		return
	_preview_left = PREVIEW_HOLD
	set_process(true)
	if _preview.playing:
		return
	var path := RBMBossBgm.path_for(PREVIEW_BOSS, false)
	var stream := RBMBossBgm.load_stream(path)
	if stream == null:
		return
	_preview.stream = stream
	_preview.volume_db = RBMBossBgm.volume_db(PREVIEW_BOSS, false)
	_preview.play()

func _stop_preview() -> void:
	set_process(_support_feedback_left > 0.0)
	_preview_left = 0.0
	if is_instance_valid(_preview):
		_preview.stop()

func _process(delta: float) -> void:
	if _support_feedback_left > 0.0:
		_support_feedback_left -= delta
		if _support_feedback_left <= 0.0:
			_support_feedback.text = ""
	if _dragging:
		_preview_left = PREVIEW_HOLD
		return
	if _preview_left > 0.0:
		_preview_left -= delta
		if _preview_left <= 0.0:
			_stop_preview()
	elif _support_feedback_left <= 0.0:
		set_process(false)

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_settings()

## 上の帯から下を少し暗く（試作 rgba(20,24,24,.45)）。
class _Dim:
	extends Control
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_rect(Rect2(0, 18 * K, size.x, size.y - 18 * K), Color(20 / 255.0, 24 / 255.0, 24 / 255.0, 0.45))

## 窓（試作 pwin）と、音量の目盛り・区切りの線。
class _Window:
	extends Control
	var title := "":
		set(v):
			title = v
			queue_redraw()
	var sliders: Array = []
	## 区切りの線の高さ（窓の中、ゲームの px）
	var rules: Array = []
	var default_button: Button
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _draw() -> void:
		RBMDesktop.window(self, 0, 0, size.x / K, size.y / K, title, true)
		# 目盛り（試作: 18ドットごと、5つめごとに長い）
		for s in sliders:
			var sl := s as HSlider
			var gw := 13.0 * K
			var x0 := sl.position.x + gw / 2.0
			var span := sl.size.x - gw
			for i in range(11):
				var x := roundf(x0 + span * i / 10.0)
				var h := (5 if i % 5 == 0 else 3) * K
				draw_rect(Rect2(x, sl.position.y + sl.size.y / 2.0 + 6 * K, K, h), RBMDesktop.PX)
		for y in rules:
			if float(y) <= 0.0:
				continue
			draw_rect(Rect2(16 * K, float(y), size.x - 32 * K, K), RBMDesktop.PD)
			draw_rect(Rect2(16 * K, float(y) + K, size.x - 32 * K, K), RBMDesktop.PH)
		# 決まりのボタン（とじる）の外側の濃い線（試作 pbtn の def）
		if default_button != null and default_button.visible:
			var r := Rect2(default_button.position - Vector2(K, K), default_button.size + Vector2(2 * K, 2 * K))
			draw_rect(r, RBMDesktop.PX)

## 丸い選ぶボタン（試作: 丸の中に赤茶の点、選んでいる方は太字）。
class _Radio:
	extends Button
	var on := false:
		set(v):
			on = v
			queue_redraw()
	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		toggle_mode = false
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, empty)
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
			add_theme_color_override(key, Color(0, 0, 0, 0))
		add_theme_font_override("font", RBMDesktop.font_regular())
		add_theme_font_size_override("font_size", RBMDesktop.SIZE)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var cy := size.y / K / 2.0
		var hover := get_draw_mode() == DRAW_HOVER or get_draw_mode() == DRAW_HOVER_PRESSED
		RBMDesktop.disc(self, 7, cy, 7, RBMDesktop.PX)
		RBMDesktop.disc(self, 7, cy, 6, RBMDesktop.PH if hover and not on else RBMDesktop.FIELD)
		if on:
			RBMDesktop.disc(self, 7, cy, 3, RBMDesktop.PT)
		var font := RBMDesktop.font_bold() if on else RBMDesktop.font_regular()
		if has_meta("own_font"):  # 「简体中文」は、日本語・英語の画面でも中国語の字体で（日本語の字体に「简」が無い）
			font = load(RBMDesktop.ZH_FONTS[RBMDesktop.FONT_BOLD_PATH if on else RBMDesktop.FONT_REGULAR_PATH])
		var fs := RBMDesktop.SIZE
		var base := (size.y - (font.get_ascent(fs) + font.get_descent(fs))) / 2.0 + font.get_ascent(fs)
		draw_string(font, Vector2(19 * K, roundf(base)), atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, RBMDesktop.PX)
