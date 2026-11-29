# READING.md — 読むもの一覧

このリポジトリで作業する AI が、何を・いつ読むかの一覧。
読む対象の正はこのファイル。文書が増えたら、ここに1行足すだけでよい。

## 開始時（全員）

- `docs/START_HERE.md` — 開始手順そのもの
- `docs/PROJECT.md` — プロジェクト固有の設定と役割表
- `docs/RULES.md` — 共通ルール
- `docs/NOTES-godot.md` — エンジン固有の注意

## 役割が決まったら

- 演出担当: `docs/roles/ROLE_DIRECTOR.md` と `docs/FOR_PARTNER.md`
- リソース・管理担当: `docs/roles/ROLE_RESOURCE.md`

## 場面ごと（該当するとき）

- ノベルパート（会話）を作る → Dialogic を使う。詳細は `docs/NOTES-godot.md` の「ノベルパートは Dialogic で作る」
- リソース（画像・動画・音声・3D モデル）の読み込み・差し替えを扱う → `docs/RESOURCES.md`
- 実素材での確認をする → `docs/RESOURCE_CHECK.md`
- テンプレの修正を他リポへ配る／受け取る → `docs/SYNC.md`
