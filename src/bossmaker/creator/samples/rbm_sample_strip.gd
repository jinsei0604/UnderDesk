extends Button
## ボス作成の入口の下の帯「見本から作る」（2027-01-01）。今までの2枚の大きな札はそのままで、その下に細く足す。
const Samples := preload("res://src/bossmaker/creator/samples/rbm_sample_bosses.gd")
const K := RBMDesktop.K

func _init() -> void:
	name = "SampleStripButton"
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_meta("desktop_styles", true)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	RBMMenuUi.accessible_name(self, TranslationServer.translate("見本から作る"))

func _draw() -> void:
	var w := size.x / K
	var h := size.y / K
	var hot := is_hovered() or has_focus()
	RBMDesktop.rect(self, 3, 4, w, h, Color(0, 0, 0, 0.22))
	draw_style_box(RBMDesktop.paper_box(0.0, RBMDesktop.PAPER_HI if hot else RBMDesktop.PAPER), Rect2(Vector2.ZERO, size))
	# 黄色の「見本」の札
	var tag := maxf(36.0, RBMDesktop.text_width(tr("見本"), true) + 8.0)
	RBMDesktop.round_rect(self, 8, 7, tag, 16, RBMDesktop.INK, 1)
	RBMDesktop.round_rect(self, 9, 8, tag - 2, 14, RBMDesktop.YELLOW, 1)
	RBMDesktop.draw_text(self, 8, 9, tr("見本"), 12, RBMDesktop.INK, true, HORIZONTAL_ALIGNMENT_CENTER, tag)
	var title := tr("見本から作る")
	RBMDesktop.draw_text(self, tag + 16, 9, title, 12, RBMDesktop.INK, true)
	var x := tag + 16.0 + RBMDesktop.font_bold().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x / K + 12.0
	RBMDesktop.draw_text(self, x, 10, tr("できあがったボスを写して作れます"), 10, RBMDesktop.GRAY)
	# 見本の顔
	var list := Samples.shown()
	var fx := w - 22.0 - list.size() * 24.0
	for s in list:
		RBMDesktop.rect(self, fx, 4, 22, 22, RBMDesktop.INK)
		var tex := RBMAvatar.texture(str(s["boss"]))
		if tex != null:
			RBMAccountPage.draw_face(self, tex, Rect2((fx + 1) * K, 5 * K, 20 * K, 20 * K))
		fx += 24.0
	RBMDesktop.draw_icon(self, "R", w - 14, 10, RBMDesktop.RED if hot else RBMDesktop.INK)
