# 裏の箱の鍵を開ける場面を焼く道具

表の挑戦状を15通全部倒して、裏の箱が初めて開く時の演出（`src/bossmaker/author/fx/rbm_box_unlock_fx.gd`。2027-01-02 ユーザーが動画で決めた）のうち、
錠前に寄った立体の場面を、1コマずつドット絵（640×360・16色ほど）にして `assets_bossmaker/ui/author/unlock_key.res` に入れる。

- `key.gdshader`: 箱・錠前・鍵の形と、金と革の色。`key_scene.gd`: 何コマ目にどの形か。`bake.gd`: 焼く道具。
- `mark_sdf.png`: 鍵の持ち手の HAMAL の印（羊の頭と、うしろのおひつじ座）。`marktex.mjs` で作った。
- 場面の時刻とカメラは演出の方の `T`・`camera()` を使う。変えたら焼き直す（焼いた絵と、上に重ねる火花や音がずれるため）。
- 他の素材は使っていない（形も色も、全部この道具の計算だけで作った絵）。音は `assets_bossmaker/audio/desk/key_*.wav`（これも計算だけで作った音）。

## 焼き方（画面のあるパソコンで。約20秒）

```text
godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/key_scene/bake.gd --output=<出す所>
```

できた `unlock_key.res` を `assets_bossmaker/ui/author/` へ置く。
