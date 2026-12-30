class_name RBMHomeNotice
extends Control
## ホームの「おしらせ」に手紙や知らせが届く所（2026-12-30 ユーザー決定。試作は claude-mc/welcome_1230）。
## - 手紙: 初めて遊ぶ人に「HAMALから手紙が届きました」。自分からは開かず、押した時だけ RBMWelcomeLetterFx が開く。1回読んだら出ない
##   （読むまでは、起動するたびに届く）。体験版と製品版で同じ手紙。
## - 知らせ: 自分のボスに新しい挑戦者が来た時（RBMHomeNews）。
## - 届いた時に通知音を1回だけ鳴らし、窓に「NEW」の札を付ける。タイトルの間・ほかの画面にいる間は待って、ホームが見えてから届く。

const LETTER_FILE := "welcome_letter.json"
## 前の体験版の「初めての起動の歓迎の画面」を見た印。見た人は、もう初めてではない
const OLD_WELCOME_FILE := "demo_welcome_seen.json"
const YELLOW := Color("ffd75a")
## ホームが見えてから届くまで（秒）
const ARRIVE_AFTER := 0.9
const AudioNode := preload("res://src/bossmaker/rbm_audio.gd")

var home: RBMDesktopHome
## 手紙を閉じた後に選ぶ物（キーボードで開いた時）
var next_focus: Control
## 今、窓に届いている物: ""・"letter"・"news"
var kind := ""

var _words := ""
var _started := false
var _letter := false
var _news := false
var _wait := ARRIVE_AFTER
var _t := 0.0
var _reading: RBMWelcomeLetterFx
var _button := Button.new()

## 保存の置き場（体験版と製品版は別。RBMHomeNews と同じ所）
static func _dir() -> String:
	return RBMLocalStageRepository.stages_dir().get_base_dir()

static func letter_path() -> String:
	return _dir() + "/" + LETTER_FILE

static func was_letter_read() -> bool:
	return FileAccess.file_exists(letter_path()) or FileAccess.file_exists(_dir() + "/" + OLD_WELCOME_FILE)

static func mark_letter_read() -> void:
	DirAccess.make_dir_recursive_absolute(_dir())
	RBMLocalStageRepository._atomic_write(letter_path(), JSON.stringify({"read": true}))

func _init() -> void:
	name = "HomeNotice"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_meta("desktop_skip", true)
	set_meta("world_skip", true)
	var w := RBMDesktopHome.NEWS_WINDOW
	_button.name = "HomeLetterButton"
	_button.position = w.position * RBMDesktop.K
	_button.size = w.size * RBMDesktop.K
	_button.focus_mode = Control.FOCUS_ALL
	_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_button.set_meta("desktop_styles", true)
	_button.set_meta("rbm_audio_bound", true)  # 音は手紙の動きの方で鳴らす
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_button.visible = false
	_button.pressed.connect(open_letter)
	add_child(_button)
	set_process(false)

## タイトルが終わってホームが出た時に呼ぶ。まだ読んでいない手紙があれば、少し後に届く。
func start() -> void:
	_started = true
	if not was_letter_read():
		_letter = true
		if RBMDeskFx.enabled():
			RBMWelcomeLetterFx.warm()
	_wait = ARRIVE_AFTER
	set_process(true)

## おしらせのふだんの文（RBMHomeNews。言語を切り替えた時も）。
func set_news(text: String) -> void:
	_words = text
	_show_words()

## 新しい挑戦者の知らせが来た（文は set_news で先に入る）。
func notify_news() -> void:
	_news = true
	_wait = ARRIVE_AFTER
	set_process(true)

func has_unread_letter() -> bool:
	return kind == "letter"

## 封筒を押した: 手紙を開く。
func open_letter() -> void:
	if kind != "letter" or is_instance_valid(_reading):
		return
	var by_key := _button.has_focus(true)
	_button.visible = false
	if not RBMDeskFx.enabled():
		_on_letter_read()
		return
	_reading = RBMWelcomeLetterFx.new()
	_reading.closing.connect(_on_letter_read)
	_reading.finished.connect(_on_letter_closed.bind(by_key))
	_reading.start(get_parent())
	queue_redraw()

func _on_letter_read() -> void:
	mark_letter_read()
	_letter = false
	kind = ""
	_wait = ARRIVE_AFTER
	_show_words()

func _on_letter_closed(by_key: bool) -> void:
	_reading = null
	_button.visible = kind == "letter"  # 読み終える前に画面が替わった時は、封筒に戻る
	if by_key and is_instance_valid(next_focus) and next_focus.is_visible_in_tree():
		next_focus.grab_focus()
	queue_redraw()

func _arrive(what: String) -> void:
	kind = what
	_t = 0.0
	if what == "news":
		_news = false
	_button.visible = what == "letter"
	_show_words()
	AudioNode.for_owner(get_parent()).play_sound("desk_news")

## 届いた物が窓に出ている間は、この部品が文を描く。
func _show_words() -> void:
	if is_instance_valid(home):
		home.news_text = _words if kind == "" else ""
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		if kind == "news":  # 見た知らせは、ホームを離れたらふだんの文に戻る
			kind = ""
			_show_words()
		return
	if kind != "":
		_t += minf(delta, 0.05) * 60.0
		queue_redraw()
	elif _started and not is_instance_valid(_reading):
		if not _letter and not _news:
			set_process(false)
			return
		_wait -= delta
		if _wait <= 0.0:
			_arrive("letter" if _letter else "news")

func _draw() -> void:
	if kind == "" or is_instance_valid(_reading):
		return
	var w := RBMDesktopHome.NEWS_WINDOW
	var hot := _button.visible and (_button.is_hovered() or _button.has_focus(true))
	if kind == "letter":
		_draw_letter_line(w, hot)
	else:
		var a := clampf((_t - 2.0) / 8.0, 0.0, 1.0)
		RBMDesktopHome.fit_line(self, w.position.x + 12 + roundf(6.0 * (1.0 - a)), w.position.y + 24, w.size.x - 24, _words, Color(RBMDesktop.PX, a))
	# 窓の枠: 届いた時に2回だけゆっくり光る。手紙は読むまで細い黄色の枠が残る
	var glow := maxf(0.0, sin(PI * fmod(_t, 36.0) / 36.0)) if _t < 72.0 else 0.0
	if kind == "letter":
		glow = maxf(glow, 1.0 if hot else 0.55)
	if glow > 0.0:
		RBMDesktop.outline_rect(self, w.position.x - 2, w.position.y - 2, w.size.x + 4, w.size.y + 4, Color(YELLOW, glow), 2)
	# 「NEW」の札（題の帯の右）
	var x := w.end.x - 36
	var y := w.position.y - 5 - roundf(3.0 * (1.0 - clampf(_t / 7.0, 0.0, 1.0)))
	RBMDesktop.rect(self, x + 1, y + 1, 32, 15, Color(0, 0, 0, 0.35))
	RBMDesktop.rect(self, x, y, 32, 15, Color("c23a2e"))
	RBMDesktop.rect(self, x, y, 32, 1, Color("e4715f"))
	RBMDesktop.draw_text(self, x, y + 2, "NEW", 10, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, 32)

func _draw_letter_line(w: Rect2, hot: bool) -> void:
	var x := w.position.x
	var y := w.position.y
	# 封筒が上から落ちてきて1回はずむ。その後は3秒に1回だけ小さくはねる
	var up := 26.0 * (1.0 - pow(clampf(_t / 9.0, 0.0, 1.0), 2.0))
	if _t > 9.0 and _t < 21.0:
		up = 7.0 * sin(PI * (_t - 9.0) / 12.0)
	var loop := fmod(_t - 60.0, 180.0)
	if _t > 60.0 and loop < 16.0:
		up = 4.0 * absf(sin(PI * loop / 8.0)) * (1.0 if loop < 8.0 else 0.5)
	_draw_envelope(x + 12, y + 23 - roundf(up), hot)
	var words := tr("HAMALから手紙が届きました")
	var ink := RBMDesktop.BLUE if hot else RBMDesktop.PX
	RBMDesktop.draw_text(self, x + 48, y + 24, words, 12, Color(ink, clampf((_t - 6.0) / 6.0, 0.0, 1.0)), true)
	if hot:
		RBMDesktop.rect(self, x + 48, y + 38, RBMDesktop.font_at(24, true).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x / 2.0, 1, RBMDesktop.BLUE)
	if _t > 14.0:
		RBMDesktop.draw_icon(self, "R", x + w.size.x - 15 + (1 if hot else 0), y + 26, ink)

func _draw_envelope(x: float, y: float, hot: bool) -> void:
	RBMDesktop.rect(self, x - 1, y - 1, 30, 20, Color("2e2a26"))
	RBMDesktop.rect(self, x, y, 28, 18, Color("fff6da") if hot else Color("efe3c2"))
	for i in 10:
		RBMDesktop.rect(self, roundf(x + i * 1.4), y + i, 2, 1, Color("b99a55"))
		RBMDesktop.rect(self, roundf(x + 26 - i * 1.4), y + i, 2, 1, Color("b99a55"))
	RBMDesktop.disc(self, x + 13.5, y + 10, 3, Color("2f55b8"))
