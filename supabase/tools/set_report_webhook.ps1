# 通報の知らせ（Discord）の行き先を、本番の Secret（DISCORD_REPORT_WEBHOOK_URL）に入れる（2027-01-02）。
# 使い方: Discord で「ウェブフックURLをコピー」を押してから実行する（引数なし。URL はコピーした中身から読む）。
#   powershell -ExecutionPolicy Bypass -File supabase\tools\set_report_webhook.ps1
# URL は鍵と同じ（知っている人はだれでも書き込める）。画面・ログ・ファイル・コマンドの行には出さない。
# 順番: 形を確かめる → その行き先へ試しの1通を送る → 届いたら Secret に入れる → 名前が入ったことだけを確かめる。
# CLI の場所は環境変数 SUPABASE_CLI で変えられる（moderate_bosses.mjs と同じ）。

$name = 'DISCORD_REPORT_WEBHOOK_URL'
$cli = 'C:/src/tools/supabase/supabase.exe'
if ($env:SUPABASE_CLI) { $cli = $env:SUPABASE_CLI } elseif (-not (Test-Path $cli)) { $cli = 'supabase' }
$repo = Split-Path (Split-Path $PSScriptRoot)

function Show-Problem([string] $message) { Write-Host $message -ForegroundColor Yellow }

$url = ([string] (Get-Clipboard -Raw)).Trim()
if ($url -cnotmatch '^https://(ptb\.|canary\.)?discord(app)?\.com/api/(v[0-9]+/)?webhooks/[0-9]+/[A-Za-z0-9_-]+$') {
  Show-Problem 'いまコピーされているのは、DiscordのウェブフックURLではありません。'
  Show-Problem 'Discordで「ウェブフックURLをコピー」を押してから、もう一度実行してください。'
  exit 1
}

$hello = @{ username = '通報のお知らせ'; content = "つながりました`n通報が届くとここに知らせます"; allowed_mentions = @{ parse = @() } } | ConvertTo-Json -Depth 4
try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  Invoke-RestMethod -Uri $url -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($hello)) -TimeoutSec 15 | Out-Null
} catch {
  $status = ''
  if ($_.Exception.Response) { $status = "（番号 $([int] $_.Exception.Response.StatusCode)）" }
  Show-Problem "Discordに届きませんでした$status。何も変えていません。"
  Show-Problem 'ウェブフックが消されていないか確かめて、URLをコピーし直してから、もう一度実行してください。'
  exit 1
}
Write-Host 'Discordに試しの1通を送りました。'

# CLI の出した文は、URL が混ざるかもしれないので画面に出さない
& $cli secrets set "$name=$url" --workdir $repo *> $null
if ($LASTEXITCODE -ne 0) {
  Show-Problem "サーバーに入れられませんでした（番号 $LASTEXITCODE）。"
  exit 1
}
$names = (& $cli secrets list -o json --workdir $repo 2> $null) -join "`n"
if (-not $names.Contains("`"$name`"")) {
  Show-Problem 'サーバーに入ったことを確かめられませんでした。もう一度実行してください。'
  exit 1
}
Write-Host 'できました。通報が届くと、Discordに知らせます。' -ForegroundColor Green
