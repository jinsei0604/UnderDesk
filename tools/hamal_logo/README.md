# HAMAL のロゴ・アプリのアイコンの道具（2026-11-30）

元の絵は `hamal_icon_source.png`（ユーザーのアイコン、1024x1024、青い丸の中にクリーム色の線画と星座）。
どれも node だけで動く（`png.cjs` が PNG を読み書きする）。途中の物は `work/` に置く（Git では管理しない）。

## アプリのアイコン（タスクバー・exe）

```
node tools/hamal_logo/make_app_icon.cjs
```

- `assets_bossmaker/app_icon/app_icon.ico`（16〜256 の 10 サイズ。光の量で面積平均して縮小）と `app_icon.png`（512）を書く。
- `project.godot` の `application/config/icon`・`config/windows_native_icon`、`export_presets.cfg` の `application/icon`（`modify_resources=true`）がこれを使う。
  プロジェクトの設定が無いと、Godot が窓（タスクバー）に Godot のアイコンを付ける。exe に埋め込むだけでは窓は変わらない。

## 起動時のロゴ（RBMLogoIntro）

```
node tools/hamal_logo/analyze.cjs        # 元の絵を 線・線の道筋の表 に分ける（work/）
node tools/hamal_logo/render.cjs --export # ゲームが読むデータ assets_bossmaker/logo_intro/hamal_logo_intro.json
node tools/hamal_logo/audio.cjs          # 音 assets_bossmaker/logo_intro/hamal_logo_intro.wav（ファミコン風。「bell」で鈴の版を work/ へ）
```

- 画面全体を 320x180 のドットで描く（元の 8px = 1 ドット、`pix.cjs`）。ゲームは最近傍で拡大する（1080p で 1 ドット 6px）。
- 置き場所: 横はマークの中心線（しずくと角＝太い線の範囲の中心）を画面の真ん中へ、HAMAL の文字も真ん中へ（文字の幅が奇数なので半ドット右）。
  左上へ飛び出す星座は範囲に入れない（入れるとマークが 3 ドット右へずれ、文字がマークより左に見えた。2026-12-07 に直した）。
- 星座は、おひつじ座の本物の並び（`render.cjs` の `STARS`。曲がり角の一番大きい星がハマル＝作者の名前の由来、2026-12-25）。
  元のアイコン（`hamal_icon_source.png`）は、一番大きい星が端にある。アプリのアイコンはユーザーの決定で元のまま。
- 台本（`render.cjs` の `T`）: 星 0.25 → 星座の線 0.38〜0.95 → しずく 1.05〜1.75 → 角 1.4〜2.25 → 描き終わりの光 2.28 →
  HAMAL の文字 2.62〜（0.075 秒おき）→ 光の帯 3.15〜3.75 → 5 段の暗転 4.45〜4.93、全体 5.3 秒。
- ゲーム側（`src/bossmaker/logo_intro/rbm_logo_intro.gd`）は `render.cjs` の `frame(t)` を移したもの。
  `--export` が書く `reference_md5`（暗転前の 10 コマの画素の md5）で、テスト `test_rbm_logo_intro.gd` が同じ絵になることを確かめる。
  **絵を変えたら、`render.cjs` と `rbm_logo_intro.gd` の両方を直し、`--export` で JSON を書き直す。**
- 確認用: `node render.cjs --zoom=3.3`（図の周りを 8 倍で work/）・`--still=t1,t2`・`--raw=t1,t2`（照合用の画素）。
  動画: `node render.cjs | ffmpeg -f rawvideo -pix_fmt rgb24 -s 1920x1080 -r 60 -i - -i <wav> -c:v libx264 -crf 12 -pix_fmt yuv420p -c:a aac -shortest out.mp4`
- 流すのは書き出したゲームだけ（エディター・GUT・検証の道具では流さない）。エディターから見る時は `-- --logo-intro`。
  実GPUの確認: `godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_logo_intro_gpu.gd --output=<dir> --size=1280x720`
