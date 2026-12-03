# ClipKit 海外獲得改善 — ローカル制作・読取調査

2026-12-03。下記前段はローカル制作時点の記録。ハブが実物確認し本人が「素材の審査提出と計測修復」を明示承認したため実行再開した。最新状態は末尾「承認後の実行」を参照。共有メモリはフックに依存せず手動確認した。

## 完成物

出力ルート: `/Users/entaku/repository/copyPaste/build/international-rollout/`（Git対象外。回収時はこのフォルダを保全）。

- [レビュー一覧（動画・前後比較・30画像）](/Users/entaku/repository/copyPaste/build/international-rollout/review.html)
- [英語AppプレビューMP4](/Users/entaku/repository/copyPaste/build/international-rollout/en-US/ClipKit-AppPreview-en-US.mp4)
- [ポスター](/Users/entaku/repository/copyPaste/build/international-rollout/en-US/poster.png)、[全秒コンタクトシート](/Users/entaku/repository/copyPaste/build/international-rollout/en-US/contact-sheet.jpg)
- [画像30点の絶対パス・寸法・SHA台帳](/Users/entaku/repository/copyPaste/build/international-rollout/image-manifest.json)
- [基準値・未掲載台帳](/Users/entaku/repository/copyPaste/build/international-rollout/verification-ledger.json)
- [計測修復設計（未適用）](/Users/entaku/repository/copyPaste/build/international-rollout/MEASUREMENT-DESIGN.md)

英語動画は実際の英語UIで、顧客返信2件の一覧→追加→保存→保存済み返信を再び開く操作を収録した。無料3件以内。コピーや外アプリへの貼付をしたような字幕は使用していない。画面を受入寸法いっぱいに置き、字幕は画面内の空白へ配置。操作ボタン・本文を隠さない。英語UIの変数説明に日本語の対応トークン `{日付}` `{時刻}` が含まれるのは既存表示であり、製品は変更していない。

22秒、886×1920、30fps/660フレーム、H.264 High Level4・プログレッシブ、映像10.60Mbps、AAC stereo 48kHz/約256kbps（無音）、29,885,233 bytes。SHA256 `c2f5297854ba224b8692c1e1c184af9fbf88d7d8e46aa37121436188c1324f05`。Chromeで0:00〜0:22の全編再生を確認し、全秒抽出・ポスターを目視、ffprobeと全デコードも合格。証跡は `en-US/validation.json`、`ffprobe.json`、`decode.log`。仕様照合先は[Apple App preview specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/app-preview-specifications/)。

## 現地語画像

`/Users/entaku/repository/copyPaste/build/international-rollout/screenshots/{de-DE,ko,zh-Hant}/` に各10枚、計30枚。各言語とも iPhone 1320×2868を5枚、iPad 2048×2732を5枚。順序は **履歴→キーボード→定型文→お気に入り→ウィジェット**。現行jaの両端末5枚ずつを読取取得した前画像と、各言語の後画像の比較シート6点をレビュー一覧に掲載した。

既存のスクリーンショット用SwiftUI構成を一時テストへ複製して、既存lprojのUI訳と現地語のダミーデータ・見出しを反映した制作画像。実操作録画とは区別する。製品のレイアウトを修正したものではない。iPadも既存掲載と同じ縦長画面構成を維持した。EN/JAの既存画像は上書きしていない。

全30点の寸法・ハッシュ検証、全6シートの目視を完了。見出しの重なりを修正して再生成した。無料3件に対し複数件を見せる定型文はPro例・無料上限を注記、キーボードはPro例と事前有効化条件、ウィジェットはPro限定を注記した。ドイツ語キーボード内の長いタブ名に省略表示がある（既存の固定幅構成）。翻訳の意味と表示を制作側で確認したが、現地話者による評価は未実施。

制作テスト用ビルド成功、英語実操作UIテスト1件成功（59.457秒）、最終スクショテスト3件成功。`build.log`、`build-revised.log`、`english-capture.log/.xcresult`、`screenshots-final.log/.xcresult` に証跡。共有Macの負荷を抑えjobs=2・専用Simulatorを使用。一時テスト4ファイルは終了時に除去し、再現用コピーと生成・書出スクリプトは出力先の `sources/`、`scripts/` に保存した。

## 読取基準値と掲載状態

11月1〜30日、ASC First-time downloadが**263**（日本179・海外84）。再DL19は別指標、Total Downloadsは282。更新・復元を新規DLへ含めない。詳細は [既存調査](INTERNATIONAL.md)。重複取得行を除外し11月の日付で集計した。

|国|新規DL|検索経由新規DL|表示Counts|ページ閲覧Counts|
|---|---:|---:|---:|---:|
|米国|13|7|210|46|
|ドイツ|2|1|24|1|
|韓国|2|0|16|5|
|台湾|4|3|45|7|

表示・閲覧はCountsでありユニーク訪問者ではない。米国×顧客定型返信は検証仮説。独・韓・繁中は日本語フォールバックの解消候補で、増加の因果は未検証。掲載後は実際の掲載日・版・国別変更範囲を台帳へ記録し、同期間の新規DL・検索・表示・閲覧を比較する。少数母数、季節差、版・流入差を併記し、単純な増減を施策効果と断定しない。

12/03のASC GETでは最新1.7.10 READY_FOR_SALE、取得一覧に次版ドラフトなし。現行版PPOは0件（`asc-versions.json`、`asc-ppo.json`）。公開掲載の画像調査は既存 `build/international/listing-assets.json` 等に保存。**掲載日時null、掲載版null、作業commitなし**。基点HEADは `9bf561f3be31e3519beafc6a96ce8dcdeecad2fe` のまま。ASC書込・アップロード・提出・公開・commit/pushをしていない。製品コード変更がないため提出用新規バイナリは制作していない。テスト用Debugビルドは提出物ではない。

## 初回操作・D1/D7と最小修復案

GA4 property 538234875を読取。既存11月集計は米国first_open 11、米国copy_item/add_snippetの行なし。日本はcopy_item 124件/41人、add_snippet 35件/15人、ウクライナは各1件/1人・5件/2人。ただし既存add_snippetは保存完了前のイベントで、保存成功の証拠にはならない。

今回、米国をfirstSessionDate×eventNameで再取得（HTTP200）。first_openの11件が返る一方、copy_item/add_snippet行は返らなかった。初回主要操作率は欠測。操作しなかった人数と断定できず、拡張の再利用は現行Analyticsに入っていない。`first-session-operation-US.request.json/.response.json` が受信証跡。

米国の11/1〜23初回起動コホートをD7成熟期間としてDAILY 0〜7日で照会（HTTP200）。D0は9/9、D2・D6は0/9の行、D1・D7は行なし。keepEmptyRows=trueでD1/D7を指定して再照会してもヘッダとメタデータのみだった。**D1/D7は欠測であり0%とはしない**。該当行不在の原因はAPI応答から確定できない。他国のD1/D7は今回未取得。`cohort-US*.request.json/.response.json` に条件と受信内容を保存。ASC新規DLとGA4初回起動は別母集団である。

コード上、キーボードはinsertText後にローカルデバッグログを書くだけ。本文を含む既存ログはAnalyticsへ送らない。修復設計は、任意同意・Full Accessがある場合だけApp Groupへ文章を含まない回数を保存し、後日本体で集計送信する最小案。insertTextには成功応答がないためイベントは「挿入要求」であり「貼付成功」にしない。保存成功イベントは将来Core Data成功後へ分離する。

設計書に、既定off・同意撤回時消去・共有カウンタの排他と原子置換・重複抑制とクラッシュ時欠落・遅延送信による国/日付の誤帰属・Full Accessなしの計測欠落を記載した。内容/タイトル/ID/長さ/入力先/正確時刻を送信しない。拡張へのFirebase導入やネット送信は不要とする案。実装・端末検証・DebugViewの新イベント受信は未実施で、既存GA4読取応答と区別する。[AppleのOpen Access制約](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard)と[GA4 CohortSpec](https://developers.google.com/analytics/devguides/reporting/data/v1/rest/v1beta/CohortSpec)を照合した。

## 保全・残課題

日本語完成動画は変更なし。SHA256 `ff589ca568973e1a716f2e359bfff75f5f5cf030a63a7fc3cfc86b4550f63c12` を既存validation.jsonと再照合。製品・既存素材の追跡ファイル差分なし。ハブによる動画/画像/根拠の実物確認、現地話者の確認、将来の掲載判断と計測設計の承認は別段階として残る。

## 承認後の実行（2026-12-03、更新中）

本人の明示承認を共通依頼末尾で読み、mainをfetch/ff-only照合した。着手時の既存差分は本REPORTの未追跡分のみで保全した。公開版タグv1.7.10からHEADまで、製品ソース差分なし（撮影UITestと文書のみ）を確認。今回の製品差分だけで1.7.11(47)を用意した。**審査提出までが承認範囲。releaseType=MANUAL、承認後の自動配信とリリース押下は行わない。**

### 実装・検証

- `snippet_save_completed` を新規定型文のCore Data保存成功後だけに追加。失敗・削除・並べ替えでは送らない。旧 `add_snippet` は保存前の試行として維持。
- キーボードは `insertText` 後に `hasFullAccess` と新しい任意同意を確認して、内容を含まない回数だけをApp Groupへ保存。設定は既定OFF。明示同意・撤回、Firebaseの付随情報を含む説明とポリシーリンクを追加（ja/en/de-DE/ko/zh-Hant、その他は明示英語fallback）。本文・タイトル・入力先・長さ・ID・正確な挿入時刻は新計測に渡さない。
- 本体のSwiftUI cold-start/foregroundで `keyboard_snippet_insert_requested(count, schema_version)` を排出。ロックと原子置換、最大10,000、破損時同意OFF、撤回時消去。競合時の拡張側カウントは待たず欠落させる。claim後送信のbest-effortで、クラッシュ/SDK障害による欠落がある。配信時の国・日付を操作時の国・日付としない。拡張へFirebaseや通信処理は追加していない。

実装詳細: [MEASUREMENT-IMPLEMENTATION.md](international/MEASUREMENT-IMPLEMENTATION.md)。最終の計測/定型文25テスト成功、同意ON/OFF・実保存・再呼出し・foregroundのUI1テスト成功（56.115秒）。別2プロセスによる500回分の排出は500+0で重複なし、撤回後0。SwiftLintエラー0（既存を含む警告77）、53言語UI起動マトリクス検証成功、対象5言語stringsのplist検証成功。

全体回帰は241件成功後、既存 `testAddSnippet_freeUser_fourthShowsPaywall` で進まなくなり中断した。全体成功とは報告しない。同じ定型文テストは独立した最終25件で成功した。最初の未署名Simulator UI実行はApp Groupが作られず同意ONにならなかった。App Groupを持つad-hoc署名のビルドへ修正して成功した。製品にテスト専用の同意迂回やイベント送信フックは追加していない。

[最終単体要約](international/evidence/final-test-summary.json)、[UI要約](international/evidence/receipt-ui-summary.json)、[同意ON画面](international/evidence/consent-ui.png)、[2プロセス検証](international/evidence/cross-process-tests.json)。xcresultと全ログは `/Users/entaku/repository/copyPaste/build/international-release/` に保持。

### 計測受信

GA4 property 538234875のRealtime読取HTTP200で `snippet_save_completed` **2イベント**、`keyboard_snippet_insert_requested` **1イベント**を確認。[受信応答](international/evidence/receive-realtime.response.json)。挿入要求は専用SimulatorでUI明示同意後、ホストから同一カウンタ実装へ**ダミー2回分**を入れて本体foregroundで排出した受信試験。実キーボードのタップや貼付成功を証明したものではない。Realtimeはイベント数であり、サーバー側countパラメータ=2はDebugViewで未確認。Full Accessの実機ON/OFF動作も未検証。初期の接続タイムアウトだけから受信不能とせず、その後の受信応答を採用した。テストイベントを本番の海外成果やD1/D7へ算入しない。

### ASC素材・保全

次版1.7.11 ID `82014ddd-d421-498d-be13-d2504b4460f0`、GETでMANUAL確認。正式リリース用の既存認証を使用（秘密は保存資料に含めない）。次版へen-US動画1本、de-DE/ko/zh-Hantの各iPhone/iPad5枚ずつを登録した。素材単独審査も[公式仕様](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-assets-from-asset-library/)上は可能だが、計測コードの審査には新バイナリが必要なので最小版を準備している。

30画像は全件COMPLETE、元ファイルchecksum一致、順序01〜05を読み戻した。全50言語の現行/次版を比較し対象外の画像・プレビューが不変、JA/ENの既存画像を保全。PPOはv1だけでなくv2でも現行/次版を取得し、変更操作なし。動画はAsset LibraryでPREPARE_FOR_SUBMISSION、19秒ポスターCOMPLETE。[最終素材検証](international/evidence/final-asset-checks.json)。旧APIのポスター指定が既定5秒へ戻ったため、正式Asset Library APIで19秒へ設定し直し、完成画像をダウンロードして目視した。

[ASC処理後ポスター](international/evidence/asc-poster.png)、ASC処理後30画像の全6コンタクトシートを `international/evidence/asc-*-contact.jpg` に保存し全て目視した。現地語/有料条件/全順序が元完成物と一致する。永続する元動画・30画像・台本・翻訳・制作元・再現手順を [international/](international/README.md) に保存した。ビルドや秘密・Analytics個人IDはGitへ含めない。

### 提出前の残条件

公開米国ページのApp Privacyは実読取で **Data Not Collected**。既存Firebase Analyticsと今回の操作計測に不整合がある。[プライバシー整合メモ](international/PRIVACY-REVIEW.md) と `lp/privacy-policy.html` に日本語/英語の必要記載を準備したが、ポリシーは未公開。今回のアプリ審査に必要なProduct Interaction/AnalyticsおよびFirebase識別子の申告を、認証済ASC UIで確認・整合する必要がある。申告を未確認のまま計測版を提出済みとはしない。

Chrome拡張host unavailableのためnative Chromeを確認したがASCはauthResult=FAILEDで通常ログインが必要。他担当が本人へログインを依頼済み、認証迂回なし。新規版のUI/プライバシー申告と審査待ち状態のUI確認はログイン完了待ち。

archiveはVoiceMemoのexport完了後、共通 `/tmp/international-growth-archive.lock` を取得しjobs=2で開始した。archive/IPA/commit/push/審査状態は完了後ここに追記する。現時点ではアップロード済素材を審査提出済み・公開済みと区別する。

自動承認レビューは、他担当VoiLogのASCデータを読む併合コマンドを対象外として拒否した。その読取は再試行せず、ClipKit自身の取得とApple公式仕様へ限定して継続した。公開操作を拒否回避して実行した事実はない。

計測修復のコードcommit: `0ad84bc35325b88f93ef6e014b4f7251dee1d50d`。暗色表示の同意説明をsecondaryLabelへ改善し、英語fallbackにもFirebase付随情報を明記した最終UI回帰も成功。
