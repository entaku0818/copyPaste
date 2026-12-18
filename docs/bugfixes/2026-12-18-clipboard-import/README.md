# Clipboard import fix — 2026-12-18

対象報告: ClipKit 1.8.0 (50)、iPhone、iOS 26.6.2でコピーした内容が追加されない。ここでは本体の履歴取り込みを対象とする。元アプリ、データ形式、PiP状態、貼り付け許可、初回/継続利用、再起動の有無は報告要約からは不明。本人の本文・連絡先・Slack添付原文を保存/ログ出力していない。報告された端末での同一原因の確定とは分ける。

## 公開版と既存修正

- 調査開始時HEAD: `8da4774`、1.8.1 (51)。fetch後mainとorigin/mainの左右差0/0、未push履歴なし。
- 2026-12-18日本App Store lookupは公開 **1.8.0** を返した。取得した必要最小限の掲載メタデータ: [public-version.json](public-version.json)。1.8.1の公開済みとは扱わない。
- 1.8.1はバナー広告追加（`dffa30a` / `26b1b66`）、12/17の審査提出記録は `docs/releases/1.8.1-51/README.md`。今回ASC状態の取得・提出・公開は行っていない。
- 1.8.0 build 50のリリース記録commit `16090b2`、tag `v1.8.1`、今回HEADの ClipboardHistoryFeature / MonitoringView はそれぞれSHA256が同一。[release-source-comparison.json](release-source-comparison.json)。**今回扱う不具合は1.8.1ソースでも未修正**。
- 既存 `f591602` は初回changeCount=-1、設定からの復帰時の許可再試行、同サイズ別画像取り込みを修正済み。`b949ade` は複数pasteboard itemの文章結合を修正済み。これらを再実装しない。
- repo AGENTSのmain方針、提供された振り返りcontext（観測した成功の範囲、全CIと個別テストの区別、既存差分保全）を適用。ビルド/テストはios-build-testスキルに従った。

## 残っていた実装問題と変更

1. **監視開始が監視タブのonAppearに依存**。初期選択は履歴タブ（ContentView selectedTab=1）だが、履歴側はonAppear→loadItemsまでで、監視を始めない。タブの遅延生成などで監視タブが現れない場合、1秒タイマーもライフサイクル購読も存在しない。初回itemsLoadedで一度だけ監視を開始し、保存済み履歴を読んでからコピーを確認するよう変更した。表示タブを条件にしない。
2. **復帰時に即時確認なし**。従来appDidBecomeActiveはPiP退避のflushだけだった。監視開始時とforeground復帰時に即時checkClipboardを送る。停止中は取り込まない。監視タブを開き直すたびに手動停止を解除するonAppear送信も除去。
3. **PiPの背景読取がnilでもchangeCountを消費**。内容取得前にlastChangeCountを更新するため、同じコピーをforegroundで読めるようになってもタイマーが処理済みとして飛ばしていた。読取がnilなら空/未対応とアクセス不可を断定せず、型情報もnil/falseの場合を含め再試行フラグを記録し、実際のbackground→foregroundで一度だけ同じchangeCountを再確認する。毎秒再要求せず、許可ダイアログのみの再アクティブ化で失敗カウントをリセットしない。

`hasInitializedMonitoring` は初回onAppearの初期化を一度だけ行うフラグ。初回表示から要求した読込にだけ `startMonitoringAfterInitialLoad` を立て、通常の履歴再読込・CloudKit通知からは監視を開始しない。明示的な停止が初回読込より先でも、保留フラグを取り下げて読込完了で停止を覆さない。履歴内の既存アイテムをコピーした場合も、古い読取再試行フラグを解除して自分のコピーを再取り込みしない。

## iOS制約との区別

- iOSは通常backgroundへ移ったアプリをsuspendする。タイマーを作るだけで他アプリの全コピーを継続収集できるわけではない。[Apple: background execution sequence](https://developer.apple.com/documentation/uikit/about-the-background-execution-sequence)、[background modes](https://developer.apple.com/documentation/xcode/configuring-background-execution-modes)。PiPが動作してもpasteboardアクセス許可を保証するものではない。
- iOS 16以降のプログラムによるpasteboard読取には利用者の許可が関係する。[Apple: UIPasteControl](https://developer.apple.com/documentation/uikit/uipastecontrol)。今回権限回避・権限拡大は行わない。
- changeCountは内容変更の指標で、アクセス成功の証拠ではない。アプリの再アクティブ化で他アプリの変更も反映される。[Apple: changeCount](https://developer.apple.com/documentation/uikit/uipasteboard/changecount)。
- PiPなしで他アプリ利用中の全コピーや、起動前に上書きされた内容・過去のコピー一覧・未対応形式の復元は保証しない。今回直すのは、通常の利用条件で現在のコピーを確認するアプリ側の開始/再試行の欠落。

## 検証

再現用のテストはすべて合成テキスト/空pasteboardを使用。実ユーザーの内容は不要。

| 検証 | 結果 |
|---|---|
| 未修正1.8.1 + 初期版回帰テスト | 9件中7件失敗、2件成功。29 assertion failuresは29個の不具合という意味ではない。[baseline-tests.json](baseline-tests.json) |
| 今回のライフサイクル回帰テスト | **9件成功、0失敗**。最終の初回取り込みテストはonAppear→repository load→itemsLoaded→監視→追加までを通す |
| 既存 ClipboardCaptureRegressionTests | **5件成功、0失敗**。起動前コピー、設定復帰、複数item、同サイズ別画像を維持 |
| 上記の合計 | **14件成功、0失敗、xcodebuild exit 0**。[targeted-tests.json](targeted-tests.json)、`targeted-27.xcresult` |
| Debug Simulator build | **BUILD SUCCEEDED**。署名なし。`build.log` |
| UI起動回帰 | **BackTapGuideUITests/testBackTapGuideOpensFromSettings 1件成功**。起動シートを閉じて設定・ガイドへ遷移。単体テスト用の空画面が通常UIテストには適用されないことを確認。`ui-smoke.xcresult` |
| 広域の全ClipKitTests | 未完了。初期試行でホスト側監視によるUnimplemented Clockを検出し、DEBUG単体テストホスト分離を追加。再実行ではそのエラーは消えたが、既存testCopyItem_freeUser_notifiesInterstitialAd実行中に進行停止し中断。採取スタックにはScreenTime XPC/Firebaseの待ちがあったが、停止の根本原因は確定していない。全単体テスト成功とは扱わない |
| iOS 26.5 Simulator | 新規専用端末はBootedとなったが、テストランナー起動/bootstatus完了を確認できず中断（xcodebuild exit 73）。テスト結果なし。iOS 26.6.2での成功証拠にはしない |

成功した検証はiPhone 17 Pro / iOS 27.0 Simulator、Xcode iOS Simulator 27.1 SDKを使用。全UIテスト・GitHubの全CIは今回のローカル成功範囲に含めない。

単体テストホスト分離は既存PersistenceControllerと同じ `XCTestConfigurationFilePath` 判定をDEBUGの画面分岐で使用。テストが共有UserDefaultsのonboardingを変更しても、実ホストの別Storeが監視を開始してTestStoreと干渉しない。通常のDEBUG起動とReleaseの製品画面は保持する。

ローカルログ/xcresultは以下の専用領域の `baseline.log`、`fixed-unit.log` / `final-unit.log`（途中試行）、`verified-unit.log`（広域中断）、`targeted-26.log`（起動未完）、`targeted-27.log`、`build.log`、`ui-smoke.log`。RawログはGitへ含めず、必要最小限の結果JSONを保存した。

再実行の基本形（repoルート、専用Simulator IDは同ディレクトリsimulator-id.txt）:

```sh
xcodebuild test -project build/clipboard-import-20261218/source/ios/copyPaste.xcodeproj \
  -scheme ClipKit -configuration Debug -destination 'platform=iOS Simulator,id=866A12F0-B046-47D8-994E-24A67CF66B55' \
  -derivedDataPath build/clipboard-import-20261218/DerivedData \
  -clonedSourcePackagesDirPath build/app-preview/SourcePackages \
  -only-testing:ClipKitTests/ClipboardImportLifecycleTests \
  -only-testing:ClipKitTests/ClipboardCaptureRegressionTests \
  -parallel-testing-enabled NO -jobs 2 CODE_SIGNING_ALLOWED=NO
```

専用作業領域: `/Users/entaku/repository/copyPaste/build/clipboard-import-20261218/`。
HEADのgit archiveから作成したsourceへ今回分だけのpatchを適用して検証し、既存の未コミットコピー機能/翻訳/実機検証コードはビルドに混ぜない。FirebaseはCI用ダミー、広告はテンプレートのテストID。新規専用Simulator `ClipKit-ClipboardImport-20261218` を使用し、他の起動中端末は操作しない。

## 未確認と実機確認条件

- 報告端末iOS 26.6.2での再現・修正確認。該当runtimeはローカルにない。Simulatorの結果で他アプリのOS許可挙動/PiP長時間動作を実証済みとはしない。
- 実機で貼り付け許可を許可/拒否/設定から変更し、①新規起動→履歴タブのまま、②監視中に他アプリでテキスト/URL/画像をコピーして復帰、③PiP表示中の背景コピー→復帰、④停止→別アプリコピー→復帰（取り込まない）→手動開始、を確認する。
- 許可ダイアログを拒否した直後に再要求を繰り返さないこと。バックグラウンド読取不可のケースでも現在のコピーがforeground復帰時に取り込まれること。アプリ再起動後の永続履歴、複数itemコピー、同サイズ別画像を確認する。
- App Store提出/公開は未実施・今回の承認範囲外。修正の配布完了/利用者側解決とは扱わない。

## 既存差分の保全・main反映

今回のコード変更はClipboardHistoryFeature / MonitoringView、回帰テストと既存テストの初期化条件調整、単体テストホスト画面の分離（copyPasteAppのDEBUG分岐）、およびこの調査資料のみ。ClipboardHistoryFeatureに元からある未コミットのcopySnippet関連変更はstageしない。既存の大量翻訳、SnippetsView、copyPasteApp、未追跡テスト・文書なども対象外。今回分だけのpatchをindexへ適用してコミットする。PRは作成しない。
