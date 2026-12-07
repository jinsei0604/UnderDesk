extends GutTest
## ホーム右上の4つのボタン（RBMHomeCornerButton）。2026-12-07 ユーザーが案B（アイコンと文字のタイル）を選び、
## 大きさは「余白がありすぎる」（84×64）と「でかすぎる」（120×100）の間の 100×80。
## - 4つとも同じ大きさ（文字の種類で高さが変わらない。Button の並べ方に任せると「BGM」「English」だけ高くなっていた）
## - 右から 言語・設定・BGM・アカウント、間は 8、画面の右上の端から 16
## - アイコンは種類ごとに違う絵、文字は text のまま（言語の切り替えで変わる）

var _saved_locale := "ja"

func before_each() -> void:
	_saved_locale = RBMLocale.current_locale()

func after_each() -> void:
	RBMLocale.set_locale(_saved_locale)

const ORDER := ["LocaleToggleButton", "SettingsButton", "MusicRoomButton", "AccountButton"]
const KINDS := ["globe", "gear", "note", "person"]

func _root() -> RBMGameRoot:
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	return root

func test_the_four_tiles_have_the_same_size_in_both_languages() -> void:
	for locale in ["ja", "en"]:
		RBMLocale.set_locale(locale)
		var root := await _root()
		await get_tree().process_frame
		var right := 1280.0 - RBMHomeCornerButton.MARGIN
		for i in ORDER.size():
			var b := root.find_child(ORDER[i], true, false) as RBMHomeCornerButton
			assert_not_null(b, "%s は RBMHomeCornerButton" % ORDER[i])
			if b == null:
				continue
			var rect := b.get_global_rect()
			assert_eq(rect.size, RBMHomeCornerButton.SIZE, "%s %s: 大きさ（文字で高さが変わらない）" % [locale, ORDER[i]])
			assert_almost_eq(rect.end.x, right, 0.5, "%s %s: 右から %d 番目" % [locale, ORDER[i], i + 1])
			assert_almost_eq(rect.position.y, RBMHomeCornerButton.MARGIN, 0.5, "上の端から 16")
			assert_eq(b.icon_kind, KINDS[i], "%s のアイコン" % ORDER[i])
			assert_false(b.text.is_empty(), "%s %s: 文字がある" % [locale, ORDER[i]])
			right = rect.position.x - RBMHomeCornerButton.GAP
		root.queue_free()
		await get_tree().process_frame

func test_each_icon_is_a_different_picture() -> void:
	var seen := {}
	for kind in KINDS:
		var tex := RBMHomeCornerButton.icon_texture(kind)
		assert_eq(tex.get_size(), Vector2(RBMHomeCornerButton.ICON_PX, RBMHomeCornerButton.ICON_PX))
		var img := tex.get_image()
		var lit := 0
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					lit += 1
		assert_gt(lit, 60, "%s の絵が描かれている" % kind)
		var key := img.get_data().hex_encode()
		assert_false(seen.has(key), "%s は他のアイコンと違う絵" % kind)
		seen[key] = true
	assert_same(RBMHomeCornerButton.icon_texture("gear"), RBMHomeCornerButton.icon_texture("gear"), "同じ種類は1回だけ作る")

func test_the_labels_follow_the_language() -> void:
	RBMLocale.set_locale("ja")
	var root := await _root()
	var labels := {}
	for n in ORDER:
		labels[n] = (root.find_child(n, true, false) as Button).text
	assert_eq(labels["SettingsButton"], "設定")
	assert_eq(labels["MusicRoomButton"], "BGM")
	assert_eq(labels["AccountButton"], "アカウント")
	assert_eq(labels["LocaleToggleButton"], "English", "言語のボタンはもう一方の言語の名前")
	RBMLocale.set_locale("en")
	await get_tree().process_frame
	assert_eq((root.find_child("SettingsButton", true, false) as Button).text, "Settings")
	assert_eq((root.find_child("MusicRoomButton", true, false) as Button).text, "Music")
	assert_eq((root.find_child("AccountButton", true, false) as Button).text, "Account")
	assert_eq((root.find_child("LocaleToggleButton", true, false) as Button).text, "日本語")
