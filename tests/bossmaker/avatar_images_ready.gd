extends RefCounted
## アカウントの画像のテストの補助（2026-12-08）。アカウントページを開くと、RBMAvatar.preload_choices() が画像（55枚）を
## 裏のスレッドで一度に読み始める。headless のテストの描画（ダミー）は、テクスチャの表（RID_PtrOwner）がスレッドに安全でなく、
## テクスチャの番号を読んでいる裏のスレッドで取る。そのため、裏で同時に何枚も読むと、裏のスレッド同士（と本体のスレッド）が
## 同じ番号を取り合い、"Parameter "t" is null"・"Initializing already initialized RID" が出ることがある
## （本体のスレッドが何もしていない間でも 25回中6回出た。実際の GPU の描画は安全なので本番では起きない）。
## テストでは、画像を先に本体のスレッドで読んで参照を持っておく（hold）。読み済みの画像は load_threaded_request が
## 裏のスレッドで読まずに「読み終わり」で返すので、ページを開いても本番と同じ経路（裏で読み始める → texture() で受け取る）を通り、
## テクスチャを裏で同時に作らない。裏で本当に読む経路を確かめる時は、その画像だけを持たずに1枚だけ裏で読ませ、
## 読み終わるまで待つ（wait_for_background_loads）。1枚なら裏のスレッド同士がぶつからず、待つ間は本体のスレッドも
## テクスチャを作らないので、次のテストへも持ち越さない。

## 選べる画像（初期のアイコン以外）を本体のスレッドで読み、参照を返す。テストはこの参照を持っている間だけ、画像が読み済みになる。
## except の画像は読まない（裏で本当に読ませる画像）。
static func hold(except: Array = []) -> Array:
	var held: Array = []
	for id in RBMAvatar.choices():
		if id == RBMAvatar.DEFAULT or except.has(id):
			continue
		var path := RBMAvatar.image_path(id)
		if ResourceLoader.exists(path, "Texture2D"):
			held.append(load(path))
	return held

## 手紙の演出（RBMLetterStage.warm・RBMWelcomeLetterFx.warm）が裏で読み始める絵も、同じ理由で先に本体のスレッドで読み、参照を返す
## （2027-01-02。称号をもらう演出の絵が3枚から6枚に増え、24回中3回 "Parameter "t" is null" が出た）。フォルダの絵を全部読むので、
## 演出が読む絵が増えてもここは直さなくてよい。
static func hold_letters() -> Array:
	var held: Array = []
	for dir in ["res://assets_bossmaker/ui/author/", "res://assets_bossmaker/ui/welcome/"]:
		for file_name in DirAccess.get_files_at(dir):
			if file_name.ends_with(".png"):
				held.append(load(dir + file_name))
	return held

## 裏で読み始めた画像（RBMAvatar._requested）が全部読み終わるまで待つ。フレームを進めない（待つ間、本体のスレッドは
## テクスチャを作らない）。読み終われば true、timeout_msec を過ぎても読み終わらなければ false。
static func wait_for_background_loads(timeout_msec: int = 10000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while true:
		var busy := false
		for path in RBMAvatar._requested.values():
			if ResourceLoader.load_threaded_get_status(str(path)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				busy = true
				break
		if not busy:
			return true
		if Time.get_ticks_msec() > deadline:
			return false
		OS.delay_usec(1000)
	return true
