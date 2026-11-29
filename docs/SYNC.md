# SYNC.md — 同期対象の一覧

このテンプレはプロジェクトごとにコピーして使うため、テンプレ側の後の修正は
プロジェクト側へ自動では入らない。ズレを防ぐため、ファイルを「同期対象」と
「プロジェクト固有」に分けて明示する。

## 運用

- 同期対象の正はテンプレ側。修正したら、変更したファイルだけを
  パス付きの小さい zip にして各プロジェクトリポへ配り、ブランチ → PR で適用する
- プロジェクト固有のファイルは、同期で上書きしない
- この一覧自体も同期対象（docs/ の一部として配る）

## 同期対象（テンプレが正）

- `docs/` 一式（ただし `docs/PROJECT.md` を除く）
- `.github/workflows/` / `.github/ISSUE_TEMPLATE/`
- `tools/`
- `export_presets.cfg`
- `assets/fonts/`（フォント本体）
- `addons/dialogic/`（Dialogic 本体。バージョンを上げるときは丸ごと差し替え＋検証）

## プロジェクト固有（同期しない）

- `docs/PROJECT.md`
- `scenes/` / `scripts/`（ゲーム本体）
- `assets/` のうちフォント以外（実素材）
- `assets_manifest.txt`
- `project.godot` / `icon.svg`
  - ただし共通設定に直しが要る時は、ファイル丸ごとではなく小さい差分で適用する
