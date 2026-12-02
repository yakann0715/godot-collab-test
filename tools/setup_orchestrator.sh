#!/bin/sh
# Orchestrator (任意のビジュアルスクリプト用アドオン) を、
# 固定バージョンで addons/ に入れるセットアップスクリプト。
#
# プラグイン本体はリポジトリに入れない「依存」として扱う。
# プロジェクトを clone したら、各自の環境で最初に1回だけ実行すること。
# これを済ませた環境では、OScript を含むシーンやリソースも普通に開ける。
#
# バージョンは Godot 4.7.2 に合わせて v2.5.stable に固定。
# 上げる場合は docs/NOTES-godot.md の Orchestrator の節も一緒に直すこと。
set -eu

VERSION="v2.5.stable"
URL="https://github.com/CraterCrash/godot-orchestrator/releases/download/${VERSION}/godot-orchestrator-v2.5-stable-plugin.zip"

cd "$(dirname "$0")/.."

if [ -d addons/orchestrator ]; then
    echo "addons/orchestrator は既にあります。入れ直す場合は先に消してください。"
    exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Orchestrator ${VERSION} を取得します..."
curl -L -o "$TMP/orchestrator.zip" "$URL"
unzip -q "$TMP/orchestrator.zip" -d "$TMP/x"

# zip の中は addons/orchestrator/ の形で入っている想定。
# 階層が違う場合に備えて orchestrator フォルダを探して配置する。
SRC="$(find "$TMP/x" -type d -name orchestrator | head -n 1)"
if [ -z "$SRC" ]; then
    echo "zip の中に orchestrator フォルダが見つかりませんでした。" >&2
    exit 1
fi

mkdir -p addons
cp -R "$SRC" addons/orchestrator
echo "addons/orchestrator に配置しました。"
echo "グラフを編集する場合は、Godot のプロジェクト設定 > プラグインで Orchestrator を有効化してください（開く・実行するだけなら不要）。"
