# Orchestrator (任意のビジュアルスクリプト用アドオン) を、
# 固定バージョンで addons/ に入れるセットアップスクリプト (Windows 用)。
#
# プラグイン本体はリポジトリに入れない「依存」として扱う。
# プロジェクトを clone したら、各自の環境で最初に1回だけ実行すること。
# これを済ませた環境では、OScript を含むシーンやリソースも普通に開ける。
#
# バージョンは Godot 4.7.2 に合わせて v2.5.stable に固定。
# 上げる場合は docs/NOTES-godot.md の Orchestrator の節も一緒に直すこと。

$ErrorActionPreference = "Stop"

$Version = "v2.5.stable"
$Url = "https://github.com/CraterCrash/godot-orchestrator/releases/download/$Version/godot-orchestrator-v2.5-stable-plugin.zip"

Set-Location (Join-Path $PSScriptRoot "..")

if (Test-Path "addons/orchestrator") {
    Write-Host "addons/orchestrator は既にあります。入れ直す場合は先に消してください。"
    exit 0
}

$Tmp = Join-Path ([System.IO.Path]::GetTempPath()) ([System.Guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $Tmp | Out-Null
try {
    $Zip = Join-Path $Tmp "orchestrator.zip"
    Write-Host "Orchestrator $Version を取得します..."
    Invoke-WebRequest -Uri $Url -OutFile $Zip
    Expand-Archive -Path $Zip -DestinationPath (Join-Path $Tmp "x")

    # zip の中は addons/orchestrator/ の形で入っている想定。
    # 階層が違う場合に備えて orchestrator フォルダを探して配置する。
    $Src = Get-ChildItem -Path (Join-Path $Tmp "x") -Directory -Recurse -Filter "orchestrator" | Select-Object -First 1
    if (-not $Src) {
        throw "zip の中に orchestrator フォルダが見つかりませんでした。"
    }

    New-Item -ItemType Directory -Path "addons" -Force | Out-Null
    Copy-Item -Path $Src.FullName -Destination "addons/orchestrator" -Recurse
    Write-Host "addons/orchestrator に配置しました。"
    Write-Host "グラフを編集する場合は、Godot のプロジェクト設定 > プラグインで Orchestrator を有効化してください（開く・実行するだけなら不要）。"
}
finally {
    Remove-Item -Path $Tmp -Recurse -Force -ErrorAction SilentlyContinue
}
