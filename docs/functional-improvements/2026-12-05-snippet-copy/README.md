# ClipKit 定型文一覧のコピー操作

定型文の行をタップすると編集画面が開き、行内のコピーボタンを押すと日付・時刻を展開した本文をコピーする。キーボード拡張の設定は不要。

## 2026-12-27 の統合検証

課金計測を含む main（`93b3386`）に統合。52個の翻訳ファイルで新規3キーの構文、重複、空値、書式指定子、既存のキーと値の保持を検証した。`scripts/validate_localizations.py --all` の出力は統合前と一致した。既存の不足は本体46ロケール、キーボード45ロケールに残る。

単体テストはXCTest 361件中1件スキップ、失敗0件。Swift Testingは1件成功。英語UIテストで起動時の案内が重なったため、テスト側で閉じる処理を追加した。定型文コピー5件、課金計測2件、英語と日本語のUI操作2件の再実行は全件成功。

以下の検証結果、画像、JSON、コマンドは2026-12-05の初回実装時の記録。マニフェストのハッシュと配布状況は当時の作業ツリーに対応する。

## 実装

- `SnippetsView.swift`: 行内に編集・コピーの独立したborderless Buttonを配置。Buttonをネストせず、コピーで編集sheetが開かない。UUIDを使う既存ForEach identityとonMove/onDeleteを保全。
- コピーは最小44×44pt。通常サイズは「コピー」/「コピー済み」とアイコン、大文字アクセシビリティサイズは文字の縦折返しを避けるアイコン/checkmark。タイトルを含む読み上げ名とコピー済みvalue、成功状態の変化を起点にした完了announcementを保つ。編集中はコピーを無効化して並べ替えとの誤操作を避ける。
- `ClipboardHistoryFeature.swift`: `copySnippet(UUID)`で現在のリストからIDを再解決。削除済みIDと空白だけの本文は無視し、既存クリップボードを上書きしない。
- キーボードと同じ `SnippetVariableExpander` を再利用。対応する `{日付}` / `{時刻}` / `{date}` / `{time}` をコピー時の値へ展開。元の定型文は変更せず、未対応トークンは既存仕様どおり保持。日時/locale/timeZoneは依存注入し単体テストで固定。
- 自己コピー後に `lastChangeCount` を同期し、監視ループが自分の出力を新規履歴として取り込む重複を防ぐ。既存履歴の順序や定型文のsortOrderを変えず、定型文を新規保存し直さない。
- 完了表示の正本はTCAの一時状態 `copiedSnippetID`。2秒後に解除。連続コピーで前の解除effectをcancelし、新しい完了表示を古いタイマーが消さない。
- 新しいAnalyticsイベント・本文/タイトル/ID/展開値の送信・新しい広告表示を追加していない。既存 `copy_item` は履歴再利用のイベントのままで、新しい定型文コピーを既存履歴コピーとして誤計上しない。1.7.11の保存完了/任意キーボード計測やASC説明保存は変更していない。
- 無料/Proの登録上限とキーボード表示上限は変更なし。Pro解約後に一覧に残る定型文にも、新しいコピー課金ゲートを加えていない。

## 翻訳

コピー名（タイトルの%@を保持）・コピーhint・編集hintの3キーを52個の既存Localizable.strings bundleへ追加。日英と各対象言語の実訳を用意し、英語を未翻訳localeへコピーするだけの状態にはしていない。英語圏localeは英語。全ての既存キー値はHEADとの比較で不変、%@保持と52bundleの新3キー存在、strings構文とUI起動matrix53locale設定の静的整合を検証した。全53言語を実際に起動したものではなく、今回の実UI試験は日英2件である。現地話者レビューは未実施。

既存の全locale検証 `scripts/validate_localizations.py` は、任意計測の `measurement.keyboard.title` / `measurement.keyboard.detail` が既存46対象locale（base bundleを含めると47bundle）で不足するため失敗する。今回の新3キー不足は0。HEADの不足集合と変更後の不足集合が完全に同一であることを `localization-validation.json` へ保存した。既存海外計測の内容は範囲外として変更していない。ゲート全体を成功とは報告しない。

## 検証

初回の専用DerivedData buildはjobs2、目視修正後はキャッシュを再利用しjobs1。専用Simulator: `ClipKit-SnippetCopy-20261205` / `E7B084C4-1ED3-4A1A-B7F0-E70C2A52C38C` / iPhone 18 Pro / iOS27.0。App Groupを保持するSimulator ad-hoc署名で実施し、他作業のSimulatorを変更していない。

対象: `SnippetCopyTests`、`SnippetsFeatureTests`、`SnippetVariableExpanderTests`、`ClipboardCaptureRegressionTests`、`SnippetCopyUITests`。

- 新単体5件: 複数行コピーと元本文保全/自己監視抑止、固定日時・localeの日本語/英語変数/反復/未知トークン、空白/削除済みID、長文/並替後ID/無料状態の保存済み4件、連続コピーのタイマー。
- 既存単体22件: 登録無料上限/Pro・保存成功/失敗・編集・削除/並べ替え・読込・変数展開・履歴監視回帰。
- UI2件: 英語/日本語アクセシビリティ最大文字。コピーの44pt、コピー済みvalue、コピーで編集されないこと、行タップ編集と元プレースホルダーの保全、スワイプ削除。自分で作ったダミーfixtureのみ使用し、末尾で削除。
- 初回の新単体3件は日時/locale/timeZoneのテストoverride不足で失敗した。テスト定義を固定値に修正して再実行した。UIは成功したが、目視で最大文字のコピー済みlabelが縦折返しになっていたためアイコン表示へ修正し、幅/高さ上限assertも追加して最終再実行した。テスト成功だけで視覚確認済みとしなかった。
- 全体SwiftLint: エラー0・既存を含む警告77。git diff --check成功。Functionsは変更なしのため未実行。

最終 `layout-final-tests.xcresult` は **29件成功・0失敗・0skip、xcodebuild exit 0、TEST SUCCEEDED**。`test-summary.json` にxcresultの実要約を保存した。最終日英画面を抽出して目視し、日本語最大文字の縦折返し解消とcheckmark表示を確認した。

- [英語のコピー完了表示](en-copy-feedback.png)
- [日本語アクセシビリティ最大文字のコピー完了表示](ja-accessibility-copy-feedback.png)

この2画像は最終テストの実画面であり、ストア素材ではない。テストログに既存のAVAudioSessionメインスレッド警告2件がある。今回音声処理を変更しておらず、警告解消や全体性能改善を確認したものではない。

最終実行コマンドは `verification-commands.txt`、変更ファイルのSHAは `change-manifest.json`。全ログ・xcresultは `build/snippet-copy-20261205/` に保持し、アプリバイナリや実行環境の個人データを文書へ含めない。

## 未確認事項

実機と他アプリへの最終貼付、VoiceOverの実際の読み上げ、最低対応OS端末/横向き/ダークモード/全52言語の画面は未実施。今回確認したのはSimulator上のUI操作と単体テストのUIPasteboard出力であり、外アプリでの貼付完了や獲得/収益の改善を保証しない。
