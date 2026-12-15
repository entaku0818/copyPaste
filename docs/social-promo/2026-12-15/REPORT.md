# ClipKit SNS宣伝動画 — ハブ回収用

2026-12-15。制作完了。SNSへの投稿はSNS担当が実施する。X/YouTubeへの送信は行っていない。

## 成果物（絶対パス）

- MP4: `/Users/entaku/repository/copyPaste/build/social-promo/2026-12-15/ClipKit-Social-ja.mp4`
- ポスター: `/Users/entaku/repository/copyPaste/build/social-promo/2026-12-15/poster.png`
- 全区間1秒間隔22枚: `/Users/entaku/repository/copyPaste/build/social-promo/2026-12-15/contact-sheet.jpg`
- 元実操作録画: `/Users/entaku/repository/copyPaste/build/app-preview-artifacts/raw.mov`
- 編集スクリプト: `/Users/entaku/repository/copyPaste/docs/social-promo/2026-12-15/render.py`
- 技術結果: 同ディレクトリ `ffprobe.json` / `validation.json`（元・完成動画のSHA256を含む）。

生成アセットは既存方針どおりGit対象外build配下。SNS担当はローカル絶対パスから回収する。再編集はrepoで `python3 docs/social-promo/2026-12-15/render.py`。Python Pillow、ffmpeg、macOSヒラギノが必要。元録画の再収録方法は `docs/app-preview/REPRODUCE.md`。

## 台本

| 秒 | 実画面 | 字幕 |
|---|---|---|
| 0–4 | 定型文から追加画面へ | その返信、毎回入力してる？／よく使う文章は、定型文に。 |
| 4–13 | タイトル・本文入力、保存 | いつものお礼を登録／タイトルと本文を入力 → 保存 |
| 13–17 | 保存した2件の一覧 | 定型文をまとめて管理／必要な文章を一覧から選択 |
| 17–22 | 登録したお礼文を再表示 | ClipKit／App Storeで「ClipKit」を検索 |

元録画70–74、81–90、90–94、94–99秒を等速で使用。旧字幕入り完成動画からは作っていない。全画面を縦いっぱいに表示し、横98pxずつ背景を補う。字幕はアプリ内の空白に配置、入力本文・保存ボタン・キーボードを隠さない。実操作Simulator素材であり、公開バイナリの実機録画ではない。UIの捏造なし。

## 公開版・表現確認

Apple日本公開lookupを制作日に取得し `store-lookup.json` に保存。掲載名は **ClipKit - コピー履歴・クリップボード**、公開版 **1.8.0**。
公式URL: https://apps.apple.com/jp/app/id6759832862

公開説明に定型文登録・無料3件・カスタムキーボードの記載を確認。録画は1.7.10時点の実操作素材で、収録時点から現在HEADまでSnippetsViewのコミット済み差分なし（`git diff 7e2f722b HEAD -- ios/copyPaste/Features/Snippets/SnippetsView.swift`）。公開1.8.0実機画面との完全一致は未確認。既存作業ツリーにある本体コピー追加は未収録・未採用。今回の訴求は登録・一覧・再表示だけで、コピー/貼付けの成功を示さない。キーボードの実演もない。

ダミー2件「いつもの挨拶」「お礼の返信」のみ。顧客・個人データなし。無料・Proの独自訴求や料金の断定なし。音楽・ナレーション・効果音なし、無音AAC。字幕のみで用途を理解できる。

## 検証

- ffprobe: 22.000秒、1080×1920、H.264 / yuv420p / 30fps、660映像フレーム、AAC stereo 48kHz。
- ffmpeg全編デコード成功、エラーなし。追加で `ffmpeg -re` による等速全編デコードも実施。
- contact-sheet全22枚を目視。冒頭hook、入力、保存後一覧、再表示、最終CTA、字幕配置を全区間確認。旧字幕との重複なし。
- GUI全編再生はChrome拡張の接続ホストが unavailable で実施できなかった。全編デコード・全区間フレーム確認とは分けて記録する。SNS担当の投稿前確認としてGUI再生が残る。
- Simulator新規起動・他作業の停止なし。製品コード変更なし。アプリテストは今回の動画編集範囲では実行していない。

## 投稿文

X:

> 「ありがとうございます。確認してご連絡します。」を毎回入力していませんか？
> ClipKitなら、よく使う文章を定型文に登録してまとめて管理。
> いつもの返信を、手元に。
> https://apps.apple.com/jp/app/id6759832862
> #ClipKit #iPhone #定型文

Shortsタイトル: `その返信、毎回入力してる？｜ClipKitで定型文を管理`

Shorts説明:

> よく使うお礼や返信をClipKitの定型文に登録。登録→一覧→文章の確認を実画面で紹介します。
> App Storeで「ClipKit」を検索。
> アプリ名：ClipKit - コピー履歴・クリップボード
> #ClipKit #iPhone #定型文 #Shorts

Shorts説明欄のURLクリックには依存しない。プロフィールリンクを使う場合はSNS担当が実際の設定を確認する。

## Git・保全

着手時main、fetch後HEADとorigin/mainは同一（左右差0/0）、既存未push履歴なし。既存Swift/翻訳/未追跡テスト・文書などは保全し、今回の `docs/social-promo/2026-12-15/` だけをコミット対象とする。MP4は上記build配下で回収できる。反映コミットは `git log -1 -- docs/social-promo/2026-12-15` で特定できる。
