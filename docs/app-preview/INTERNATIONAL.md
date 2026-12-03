# ClipKit 海外獲得の読取調査

観測日: 2026-12-03 14:11 JST。対象App ID: 6759832862。11月の新規DLは**全世界263、日本179（68.1%）、海外84（31.9%）**。「海外にまったく刺さっていない」とは言えない一方、海外最大の米国でも13件で、国を絞って用途の理解と利用開始を検証する余地がある。第一候補は**米国 × 顧客への定型返信をiPhoneで再利用する用途**。これは検証仮説であり、市場適合の確定判断ではない。

今回は既存レポート・公開掲載・アプリコードの読取だけを実施。動画v2は維持し、掲載変更、英語動画制作、広告出稿、分析レポートの新規作成はしていない。

## 11月「DL263」の定義と照合

既存集計 `/Users/entaku/repository/memo/scripts/generate_analytics_chart.py` の `APPSTORE_METRICS` は、`App Downloads Standard` の `Download Type = First-time download` に限定して `Counts` を日別合算する。`.analytics_cache.json` のClipKit・2026-11-01〜30の30日分を再合算すると263。既存ONGOINGレポートを直接取り直した今回の国別合計も263で一致した。

Appleの新規DLはApple Accountを基準とする初回ダウンロードであり、再インストールや「利用した人数」ではない。[App Store Downloads](https://developer.apple.com/documentation/analytics-reports/app-download.md) に基づき、今回の他の種類は別集計にした。

| 11月の種類 | 世界合計 | 263に含むか |
|---|---:|---|
| First-time download | 263 | 含む |
| Redownload | 19 | 含まない |
| Restore | 12 | 含まない |
| Auto-update | 1,294 | 含まない |
| Manual update | 153 | 含まない |

Appleの定義によるTotal Downloads（新規＋再DL）は282で、263と区別する。[指標定義](https://developer.apple.com/help/app-store-connect-analytics/reference/metrics-definitions/)。TerritoryはApp Storeの国・地域であり、国籍、居住地、使用言語を直接示さない。

取得方法: 既存request `31b655cf-8aea-4b6a-aa46-976417293192` のレポート・instances・segmentsをページ末尾までGET。日次96インスタンスを全セグメント取得、失敗0。processingDateをイベント日とせず、TSVのDateが11月の行を集計。同一イベント日が複数processingDateに現れた場合は最新のまとまりを採用。DL・表示/閲覧は30日分、ASCセッションは26日分の行があった。12/03時点の日次データによる集計で、後日訂正の可能性は残る。月次レポートの配布日を待った値ではない。

## 国別の獲得と流入

表示・閲覧はDiscovery and Engagement Standardの `Event = Impression / Page view` の**Counts**。人数や月間ユニークではない。国別全件は [CSV](international-2026-11-countries.csv)、集計証跡は [JSON](international-evidence.json)。

| 国・地域 | 新規DL | 表示回数 | ページ閲覧回数 |
|---|---:|---:|---:|
| 世界 | 263 | 4,297 | 781 |
| 日本 | 179 | 3,152 | 609 |
| 海外計 | 84 | 1,145 | 172 |
| 米国 | 13 | 210 | 46 |
| ウクライナ | 9 | 91 | 12 |
| インド | 4 | 26 | 7 |
| 英国 | 4 | 18 | 5 |
| 台湾 | 4 | 45 | 7 |
| サウジアラビア | 4 | 52 | 7 |
| インドネシア | 3 | 46 | 3 |
| 中国 | 3 | 94 | 8 |
| フランス | 3 | 28 | 6 |
| ブラジル | 3 | 16 | 3 |
| ドイツ | 2 | 24 | 1 |
| 韓国 | 2 | 16 | 5 |

海外の残り30件もCSVに収録。CSVのDL/表示/閲覧の0は取得レポートに該当行なし、ASCセッションの空欄は観測行なしを意味する。ユーザーが絶対に存在しないことを保証する値ではない。

| 新規DLのSource Type | 日本 | 海外 |
|---|---:|---:|
| App Store search | 83 | 44 |
| App referrer | 48 | 35 |
| Web referrer | 45 | 1 |
| App Store browse | 3 | 3 |
| Unavailable | 0 | 1 |

米国13件の内訳は検索7・アプリ参照5・Web参照1。ウクライナ9件は検索8・アプリ参照1。検索にはSearch Adsも含まれるため、自然検索だけの成果とは呼ばない。参照アプリ/サイト名、検索語、広告費、キャンペーン別内訳は今回欠測（StandardにSource Infoがない）。

**見つけられているか:** 海外でも表示1,145・検索経由新規44はある。米国の表示210/月は日本3,152より小さいので、露出規模は確認すべき課題。ただし国の市場規模・広告・検索順位の母数がなく「露出不足が唯一の原因」とは断定しない。

**掲載で選ばれないか:** 参考比率として新規DL/ページ閲覧Countsは日本29.4%、米国28.3%。同じユーザーを追跡した転換率ではなく、検索結果から直接DLも可能なため、これを掲載CVRとして扱わない。海外全体が掲載段階で劣るという証拠はまだない。Apple公式CVRはTotal Downloads＋pre-ordersをユニーク表示で割る指標であり、今回は国別・月間重複除外の分母を取得していないため**欠測**。

## 利用後の観測と欠測

スキルの古い説明にはClipKit GA4未設定とあるが、実際の取得コードには `clipkit-entaku / GA4 538234875` があり、読取APIで取得できた。実データを優先した。

| GA4（11月、Etc/GMT-9） | 日本 | 米国 | ウクライナ |
|---|---:|---:|---:|
| activeUsers | 250 | 11 | 9 |
| newUsers | 187 | 11 | 9 |
| sessions | 530 | 12 | 18 |
| first_open（イベント回数/利用者） | 187 / 187 | 11 / 11 | 9 / 9 |
| copy_item（回数/利用者） | 124 / 41 | 観測行なし | 1 / 1 |
| add_snippet（回数/利用者） | 35 / 15 | 観測行なし | 5 / 2 |

GA4国別は利用時の地域で、ASCのStore Territoryとは別の軸。newUsers/first_openはASC新規DLと同義ではなく、再インストール・同意・計測・タイムゾーン等で一致しない。国をまたぐ利用者があり得るためactiveUsersの国別和を世界ユニークとしない。

米国は初回起動の観測に比べ、計測済みの本体操作が少ない可能性がある。ただし `copy_item` は本体履歴コピー、`add_snippet` は登録操作を測るイベント。`ios/ClipboardKeyboard/KeyboardViewController.swift` の `textDocumentProxy.insertText` には対応するAnalyticsイベントがなく、**キーボードからの再利用は今回のイベント表で測れない**。米国行なしを「誰もコピーしなかった」「全員離脱した」と読み替えない。

ASCのSessionsは世界685、日本534、海外151の観測値があるが、共有に同意した利用者に限られ、11月は26日分の行のみ。新規263人の継続率ではない。国別D1/D7/D30の新規コホート、キーボード有効化/貼付成功率、課金転換は**今回未取得・欠測**。利用後に続かないかは確定できない。

## 海外掲載の現物とローカル素材

現在公開1.7.10のApp Info / App Store Versionに各50ロケールのメタデータが登録済み。以下はASCから読んだ値で、ローカルfastlaneファイルだけからの推測ではない。

| ロケール | タイトル | サブタイトル |
|---|---|---|
| en-US | ClipKit - Clipboard Manager | Save, search & paste history |
| en-GB | ClipKit - Clipboard Manager | Save & search copied history |
| de-DE | ClipKit - Zwischenablage | Kopieren und wiederfinden |
| ko | ClipKit - 클립보드 기록 | 복사한 항목을 저장하고 검색 |
| zh-Hant | ClipKit - 剪貼簿紀錄 | 儲存、搜尋並快速貼上 |
| uk | ClipKit — буфер обміну | Зберігайте та вставляйте |

ASC en-USキーワード: `clipboard,copy paste,history,widget,keyboard,auto save,iCloud,search,manager,snippet,template`。en-GB: `clipboard,copy paste,history,widget,keyboard,auto save,iCloud,search,snippet,favourites`。独・韓・繁中等も現地語キーワードがある（取得した8ロケールは証跡JSON参照）。登録があることと検索順位が上がることは別で、キーワード別の実績は欠測。

Apple公開lookup APIでJP/US/GB/DE/KR/TW/BR/INの掲載・1.7.10・iPhone画像URL5枚を確認。**先頭画像の実物**をダウンロードして比較した結果:

- [米国ストア](https://apps.apple.com/us/app/id6759832862)・[英国ストア](https://apps.apple.com/gb/app/id6759832862): 英語キャプション「Find copied text in your history」と英語UI。
- [ドイツ](https://apps.apple.com/de/app/id6759832862)・[韓国](https://apps.apple.com/kr/app/id6759832862)・[台湾](https://apps.apple.com/tw/app/id6759832862): タイトルは現地語だが、先頭画像のキャプションとUIは日本語。日本ストアの先頭画像と同じ内容だった。

ASCで直接アセットを確認した8ロケール（en-US/en-GB/de-DE/ko/zh-Hant/ja/pt-BR/hi）では、jaとen-USにiPhone5枚＋iPad5枚があり、残り6ロケールに直接のスクショセットは0。公開ページで画像が見えるため、直接セット0を「掲載画像なし」としない。実際に表示されたフォールバック画像を上記のとおり区別した。対象8ロケールのAppプレビュー直接セットはすべて0。全50ロケールの画像・動画セット、各国の全デバイス表示は未調査。

アプリ自体は公開APIに英語・独語・韓国語・繁体中国語・ウクライナ語等44言語コード項目（ZH重複あり）があり、repoにも対応lprojがある。**言語が宣言されていることと全文の自然さ・翻訳完了は別**。海外各言語の実機オンボーディング・キーボード設定案内の理解度は未検証。ローカル `fastlane/metadata/` やスクショ素材は再制作元であり、公開状態の根拠には使用していない。

## 検証候補と優先順位

**第一候補: 米国 × 顧客への定型返信を繰り返し入力する個人事業者。** 海外最大の新規13・表示210・閲覧46があり、既に英語掲載と英語UIがあるため、翻訳量を増やす前に用途理解と最初の再利用を検証できる。広い「Clipboard Manager」から「毎日の同じ返信を短く済ませる」という用途へ絞る仮説。無料3件以内で試せる。現状の日本語動画の内容フローとも対応する。

次に許可を得て行う検証案（今回は未実施）:

1. 米国の対象者5人へ、現行英語掲載を見せて「何に使えるか」「最初に何をするか」を説明してもらう。仮の判定基準は4/5人が定型返信の再利用を説明できること。市場全体の統計的判定には使わない。
2. 実機でダミー返信1件を登録し、キーボードの有効化と別入力欄への貼付まで到達できるか観察。Full Access等の条件と無料枠を正確に伝える。仮基準4/5人が補助なく完了。未達なら掲載動画を増やす前に案内の改善仮説を作る。
3. 本体copyとキーボードinsertを区別した計測設計、および国別新規コホートD1/D7のベースラインを先に整える。公開実験を承認する段階で、同一期間・同一国・同一流入条件の比較方法を固定する。
4. 内容理解が課題と分かった場合だけ、定型返信用途の英語スクショ/動画案を比較候補にする。既存英語スクショがあるため「英語動画なし」が原因だとは置かない。

第二候補はウクライナの検索経由獲得（新規9中8が検索、GA4定型文登録利用者2）。用途適合の兆候として観察を続けるが、母数9で順位や継続を確定しない。独・韓・台湾は先頭スクショの日本語フォールバックが明確な掲載課題候補。ただし新規各2〜4件で、現地語画像を足すだけで増えるという因果は未確認。米国で用途理解を検証してから展開可否を判断する。

## 証跡・制約

取得生データ: `/Users/entaku/repository/copyPaste/build/international/`（Git対象外）。`daily-rows.json`、各Standard.november.json、listing-assets.json、public-*.json、public-screenshots.jpg、ga4-country.json、ga4-activation.json。署名付きセグメントURLや認証トークンは報告資料に転記していない。永続する要約は本書・CSV・international-evidence.json。

掲載の観測は12/03現在で、11月当時の各国掲載履歴は未取得。今の画像と11月DLから因果を断定しない。動画ファイルのSHA-256と既存validation.jsonは本調査で変更しない。
