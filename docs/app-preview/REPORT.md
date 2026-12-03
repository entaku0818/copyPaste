# ClipKit Appプレビュー制作報告

2026-12-03 JST、修正版v2。日本語iPhone用の完成MP4を制作し、技術検証・全編再生・抽出フレームの目視確認を実施。ハブレビュー待ち。ASC提出・公開は実施していない。

## 成果物

- 完成動画: `/Users/entaku/repository/copyPaste/build/app-preview-artifacts/ClipKit-AppPreview-ja.mp4`
- ポスター（19秒時点）: `/Users/entaku/repository/copyPaste/build/app-preview-artifacts/poster.png`
- 全編1秒ごとの一覧: `/Users/entaku/repository/copyPaste/build/app-preview-artifacts/contact-sheet.jpg`
- 実操作の元録画: `/Users/entaku/repository/copyPaste/build/app-preview-artifacts/raw.mov`
- 操作テスト証跡: 同フォルダの `capture.xcresult`、`capture.log`、`build.log`
- 機械検証: [ffprobe.json](ffprobe.json)、[validation.json](validation.json)
- [台本](STORYBOARD.md)、[再制作手順](REPRODUCE.md)、[編集スクリプト](render.py)、[タイムライン](timeline.json)

生成動画・画像・ビルド証跡は既存の生成アセット方針に合わせGit対象外のbuild配下へ保存。ハブは上記絶対パスから回収すること。手順・検証結果・収録ドライバーをGit管理する。

## 公開版との対応

Apple日本ストア公開APIで2026-12-03 13:52 JSTに版1.7.10を確認。App ID 6759832862、bundle ID com.entaku.clipkit。応答を `build/app-preview-artifacts/store-lookup.json` に保存。収録ソースはmain `7e2f722b45cb1b1ca71c907d1aeee5f5c078f489`（MARKETING_VERSION 1.7.10）のDebugビルド。公開バイナリそのものの録画ではないが、製品コードやUIへの変更・模擬画面・機能追加はない。

本体の定型文タブにコピー操作はなく、コピー/貼付はキーボード拡張が担当する。自アプリ内で完結する条件を守り、仮台本のコピー訴求は「よく使う文章を、手元に」へ調整。定型文一覧→＋→お礼文を登録→保存→行を開いて再表示する。コピーできたように見せる演出はない。

使用データは「いつもの挨拶」「お礼の返信」のダミー2件。無料3件の範囲内であり、無料3件・Pro無制限の製品内表示も映している。個人情報・顧客データ・他アプリ画面は完成動画に含めない。音楽・ナレーションなし。無音でも字幕で操作目的が伝わる。

## Apple仕様と検証

2026-12-03に[公式仕様](https://developer.apple.com/help/app-store-connect/reference/app-information/app-preview-specifications/)と[制作ガイド](https://developer.apple.com/app-store/app-previews/)を閲覧。対象はiPhoneのDynamic Island/Face ID系で受入解像度886×1920の縦動画。

| 項目 | 実測・結果 |
|---|---|
| 長さ | 22.000秒（要件15〜30秒） |
| サイズ | 29,973,133 bytes（500MB未満） |
| 映像 | H.264 High / Level 4.0、progressive、yuv420p |
| 解像度 | 886×1920 |
| フレーム | CFR 30fps、660 frames |
| 映像ビットレート | 10,633,619 bps（目標10〜12Mbps） |
| 音声 | AAC LC、stereo 2ch、48kHz、255,968 bps、無音 |
| トラック | 映像1・音声1、default enabled |
| デコード | ffmpegで全編エラー0 |
| 実操作テスト | testAppPreviewCapture 1件成功、失敗0、65.104秒 |
| 全編再生 | Chromeで0:00から0:22まで再生、冒頭・入力・保存後・再表示・終了をUIと画像で確認 |
| 目視 | 全編1秒ごとの22枚、元録画の操作場面、ポスターを確認。外側余白なし。字幕は画面内の本文下の空白へ重ね、保存・キャンセル・本文・キーボードを隠さない |

収録端末: 専用 `ClipKit-AppPreview-20261203-27`（F1A7FF0A-6CBC-40C6-A0B9-72B5C210C590）、iOS 27.0、1206×2622のiPhone。元CI-copyPasteを停止状態から複製し、複製先のClipKitだけを再インストールして使用。他担当端末は停止・変更していない。初回作成したiOS26.5端末は移行が止まったため、自分の端末だけ停止した。

## 残る確認

- ハブによる完成動画の内容レビュー。
- ASC側での受入処理・審査結果は未確認（今回の範囲外）。
- 実機収録とiPad版動画は今回未実施。iPhone Simulatorの実操作録画を使用。
- Debugと公開Releaseの設定差はあるため、提出前に公開版の見た目との最終照合を推奨。

共有メモリはフックに依存せず `memo/retrospective/memory.json` のglobal/copyPaste有効項目を手動確認。main作業方針と公開ストア版の照合を適用。

## ハブレビュー後の修正（v2）

UIを囲んでいた余白と上部字幕帯を除去。元録画1206×2622を886×1920全体へ配置し、透明な白文字＋黒縁字幕をアプリ内の空白へ重ねた。内容・22秒の時間配分・操作フローは変更していない。旧版は `build/app-preview-artifacts/revision-1/` に保管し、成果物の本来のパスはv2へ更新済み。

v2を書き出し後、ffprobe・全編デコード・22枚のcontact-sheet・19秒のポスターを再検証。Chromeで再読み込み後、0:00から0:22の終了まで通して再生し、入力・保存後一覧・再表示の字幕位置と本文・ボタンの可視性を確認した。技術検証の全項目が合格。新しいSHA-256はvalidation.jsonに保存。
