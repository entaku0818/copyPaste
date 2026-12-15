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


# 品質改善 quality-v2（2026-12-15追記・今回の完成版）

旧版MP4・元録画を保持したまま別出力。投稿・キュー差替えなし。ストレージ掃除や他Simulator操作なし。

## 新成果物

- MP4: `/Users/entaku/repository/copyPaste/build/social-promo/2026-12-15/quality-v2/ClipKit-Social-ja-quality-v2.mp4`
- ポスター: `/Users/entaku/repository/copyPaste/build/social-promo/2026-12-15/quality-v2/poster.png`
- 375px表示/境界/比較証跡: `/Users/entaku/repository/copyPaste/docs/social-promo/2026-12-15/quality-v2-evidence/`
- 各秒の375px PNG、全境界±1フレームPNG、blackdetectログ: `/Users/entaku/repository/copyPaste/build/social-promo/2026-12-15/quality-v2/`
- 再現スクリプト: `python3 docs/social-promo/2026-12-15/render_quality_v2.py`（旧版と元録画・アプリアイコンが必要）。元収録再現は前段と同じ。

## 変更前後

| 項目 | 旧版 | quality-v2 |
|---|---|---|
| 実画面 | 全画面884px幅・空白とキーボードが大きい | 操作部分だけの連続矩形を1080px幅へ拡大、2.5%の穏やかな寄り |
| 説明 | 中央に長い2行字幕 | 上部に短い見出し、操作順番号。本文/保存を覆わない |
| テンポ | 入力区間9秒 | 追加2秒→名前1.5秒→本文2.5秒→保存2秒、不要な入力待ちをカット |
| 終了 | 操作画面上の小さい文字 | 実アプリアイコン・大きなClipKit・専用検索CTAを5秒 |
| 尺 | 22秒 | 21秒 |

本体デモは0–2秒が完成文章の先出し、2–4秒追加、4–5.5秒タイトル、5.5–8秒本文、8–10秒保存、10–13秒一覧、13–16秒再表示、16–21秒検索CTA。各場面は実録内の連続矩形のみ。UI部品の並べ替え・偽UIなし。CTAは編集上の紹介カードでありApp Storeの模擬検索画面ではない。

## 対応・検証

- 公開1.8.0との機能対応は前段の当日Apple lookupを継承。無料上限3件を全編に明記、ダミー2件のみ。公開版実機バイナリそのものの録画ではなく旧収録素材である限界も継承。
- コピー操作・貼付成功・キーボード実演はなし。未コミットの本体コピー機能を採用しない。音声は無音AAC、音がなくても操作順と用途が分かる。新素材購入・生成なし。
- **375px幅**の全21秒サンプルを3枚のシートで確認。タイトル「お礼の返信」、本文「ありがとうございます。確認してご連絡します。」、保存ボタン、一覧2件のタイトルが読める。既存UIの一覧本文プレビューは低コントラストで小さいため、全文を読む場面は再表示画面を使用。無意味なUI全文の可読性を主張しない。
- **境界**: 60/120/165/240/300/390/480フレームの前後±1（計21枚）を確認。字幕重複、白/黒の挿入、本文遮蔽なし。一覧から再表示の逆戻りを避けるよう切り出しを調整。1秒間隔レビューと境界レビューは `quality-v2-evidence/`。
- **仕様**: 21.000秒、1080×1920、30fps、630 frames、H.264/yuv420p、AAC stereo 48kHz。全カットを30fpsに統一後に再出力・再検証。`quality-v2-ffprobe.json`。
- **全編デコード**: ffmpegエラーなし。blackdetect（98%以上が閾値0.02以下・0.015秒以上）検出0。意図した黒いアプリ背景と黒抜けは区別。
- **全編再生**: 最終書き出しMP4をQuickTimeで開き直し、00:00/00:21から通常再生しCTAまで確認。ネイティブCUAで画面を観察。前回Chrome拡張ホスト不通だったため、今回は利用可能なQuickTimeを使用。Playwrightなし。
- 未確認: 実機SNSアプリ上の表示・再圧縮・端末別の字幕安全領域、公開版実機画面との完全一致。SNS投稿/キュー変更は今回行わない。

## SHA256・保全

- 新MP4: `61ebfe04ca5f9c5fbf625634e174373c72f4dec5bb9cc943f8032e0076f1bd72`
- 新ポスター: `7d5f0493ce195e41a94f1b888b8236f7fef1746142d222610d0598883eceddd0`
- 元録画: `0349b93c2d0f81d518ecb4c9f1cf8992b78118d958de915e99e32a254c5fae0a`
- 旧MP4（旧validationと一致、変更なし）: `0c7ac8bb586f961c06e46ed274706a2b4c5e9b4c25a6d61c8bc5c8bf2e96d1a6`

着手時HEADとorigin/mainは左右差0/0、未push履歴なし。既存作業ツリーは今回ファイルに含めず保全。今回変更はこのREPORT、quality-v2スクリプト・検証JSON・証跡画像のみ。製品コード変更なし。MP4本体は既存方針でbuild配下、上記絶対パスからハブが回収する。
