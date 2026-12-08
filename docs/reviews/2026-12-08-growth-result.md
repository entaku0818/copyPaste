# ClipKit growth MVP — 2026-12-08

## 最終結果
- カテゴリ・サブカテゴリ編集、ローカル自動分類／手動修正、キーボード入力関連候補を実装。
- 最終Debugビルド（アプリ＋拡張）と関連単体87件成功。カテゴリ追加・改名・削除UIテスト1件成功。全iOS UIスイート、実機・実拡張での文脈長／他社ホストは未確認。
- 既存履歴・画像・お気に入り・ゴミ箱の保持、既存Codable、破損メタデータ非上書きを検証。既存CoreData/CloudKitスキーマと着手時差分55ファイルを保全。
- 画像はリッチUITextViewへの添付1件を実測。キーボードからの画像直接挿入や全ホスト対応は主張しない。
- 関連候補はClipKitキーボードへ切替後に使用。分類は端末内のみ。外部AI追加・公開・審査提出なし。
- 証跡: [検証ログ](2026-12-08-growth-verification.log)、[カテゴリ編集UI](2026-12-08-growth-categories.png)。

## 初期進捗
- 依頼書のClipKit・共通条件を確認。main上で作業。
- 着手時に履歴Feature、SnippetsView、App、各言語翻訳、Debug、既存テスト等の未コミット差分あり。既存追跡差分を /private/tmp/clipkit-growth-existing.patch、未追跡一覧を /private/tmp/clipkit-growth-existing-untracked.txt に保全。今回対象以外はコミットしない。
- 既存CoreData/CloudKitの履歴を変更せず、App Groupに内容カテゴリのローカルメタデータを追加する方針。カテゴリ同期は今回の実現範囲に含まれないことをUI・結果に明記する。
- 保存分類、編集UI、キーボード候補を同スペース担当へ分担。既存カテゴリ（形式・解析分類）と内容カテゴリを分離。
- ビルド、移行保持、入力文脈と画像/ホスト制約の検証はこれから。未確認の動作を対応済みと扱わない。

## 実装範囲
- 5親カテゴリ（お店・場所／商品／記事・資料／作品・イベント／定型情報）とサブカテゴリを初期化。内容分類は既存形式フィルタと独立。
- 追加・改名・キーワード・上下移動・削除、保存内容の手動分類／明示未分類／自動復帰、内容カテゴリ別フィルタ。
- 関連候補は選択文字優先、なければカーソル直前のホスト提供文脈（末尾160文字）からローカル照合。カテゴリ・親カテゴリ・登録キーワード・保存内容に一致するURL/画像だけを表示。最近順の代替表示はしない。文脈を保存・ログ・送信しない。
- 画像の直接挿入APIは使用しない。Full Access時のみ画像をローカル有効期限付きペーストボードへコピーし、ホスト側の手動貼り付けを案内。
- 既存CoreDataモデル／ClipboardItem Codable／CloudKit同期処理は無変更。追加分類はApp Group sidecarで端末内のみ。既存同期履歴を変更せず、新端末の分類はローカル再判定となる。

## 初期確認
- ベースSHA `2e90ccc23e777d6c2aacec8330eca95a78ea180c`、fetch後 origin/main との差分0/0。
- ベース通常CI成功: https://github.com/entaku0818/copyPaste/actions/runs/47596032828
- ベースiOS CI成功: https://github.com/entaku0818/copyPaste/actions/runs/47596032713
- Xcode27.1、iOS27専用CI-copyPasteシミュレータでアプリ＋キーボード拡張 build-for-testing 成功。ログ `/private/tmp/clipkit-growth-build.log`。
- 関連単体・既存履歴・カテゴリUIテスト実行中。現時点では実機/他社ホストと実際の拡張プロキシ文脈の取得範囲は未確認。

## 実測と制約（更新）
- iOS 27.0 / 専用シミュレータ / UIKitテストホスト: PNGペーストボードを実際に作成。canPasteはUITextField=false、通常UITextView=false、allowsEditingTextAttributes=trueのUITextView=true。
- UIWindowへ接続したリッチUITextViewをfirst responderにして paste(nil) を実行し、NSTextAttachment=1・attributedLength=1を実測。URLのカーソル位置挿入で既存文字列の前後保持も成功。
- 未接続UIInputViewControllerのプロキシはbefore=nil、after=nil、selectedTextは非nil。これは未接続プロキシの観測に限り、実際の拡張で取得可能な文字数・ホスト制約の実測ではない。
- 実際の拡張での文脈長、secure/電話入力欄、他社ホストの許否、Full Access許可/拒否、他社アプリの画像貼り付けは未確認。文脈はホストが返した範囲だけ使用し、nil/空なら候補なしの案内。全文読取や全ホスト対応とは主張しない。
- 参照したApple仕様: [text interactions](https://developer.apple.com/documentation/uikit/handling-text-interactions-in-custom-keyboards)、[keyboard configuration](https://developer.apple.com/documentation/uikit/configuring-a-custom-keyboard-interface)、[custom keyboard extension guide](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/CustomKeyboard.html)。secure/電話系入力欄や拡張を禁止するホストではシステムキーボードに置換され得る。
- 画像内容の新規認識は追加していない。既存OCR・手動分類・キーワードを使用。外部AI／新規課金／ストア公開／審査提出なし。
- 新規UI文言は既存のString(localized:defaultValue:)方式で日本語fallbackを用意。全53言語の追加翻訳は未実施。

## 検証途中の結果
- tests3: 関連単体86件成功（履歴Feature66、保存8、履歴保全1、カテゴリ8、ホスト3）。カテゴリUIテストは画面外行の対象指定で失敗し、階層証跡から背後の履歴フィルタを誤指定していたことを確認。専用シミュレータのみで発生、今回修正中。
- SwiftLint: 今回対象にerror 0、warning 20（既存キーボードのtrailing comma等を含む）。git diff --check成功。UIテストlocalization matrix 53言語整合チェック成功。
- 着手時の追跡差分55ファイルは、退避パッチとの完全一致を確認。
- 構造上の入力制約: 既存ClipKitキーボードは履歴/定型文ピッカーで通常の文字キーを持たない。システム等で入力・選択後にClipKitへ切り替えて関連タブを選ぶ導線。別キーボードが表示されている間の入力は監視できず、常時の候補バーではない。拡張がアクティブな間のtextDidChange/selectionDidChangeと再表示で更新する。


## 最終検証詳細
- 最終実行: `xcodebuild ... -scheme ClipKit -configuration Debug -destination id=9D15DBBD-806F-4210-9B2F-03DA879C7B9D -derivedDataPath /private/tmp/clipkit-growth-build -parallel-testing-enabled NO test CODE_SIGNING_ALLOWED=NO`、only-testingはClipboardHistoryFeatureTests / ClipboardStorageManagerTests / ContentCatalogHistoryPreservationTests / ContentCatalogTests / KeyboardHostCapabilityTests。
- 2026-12-08 22:27 JST: 最終関連単体87件、失敗0。結果 `/private/tmp/clipkit-growth-final.xcresult`、ログ `/private/tmp/clipkit-growth-final.log`。
- UI: `ContentCatalogUITests/testCustomCategoryCanBeCreatedRenamedAndDeleted` 成功（32秒）。結果 `/private/tmp/clipkit-growth-tests4.xcresult`。この後の変更は1文字キーワード照合・回帰テストと削除説明文の明確化、最終ビルド・単体で再確認。
- 1文字登録キーワード「猫」の候補照合を追加確認。自動分類＋任意キーワードは自動判定を固定しない。
- カテゴリ削除時、手動割当は未分類、自動判定は残存カテゴリで再判定。保存内容自体は変更しない。
- 初回UIテストのコンパイル指定誤り（lastMatch）と、画面外行／背後フィルタの誤指定を修正して成功まで再実行。これらをアプリ不具合の検証成功とは混同しない。
- SwiftLint error0 / warning20、git diff --check成功。既存差分の保全一致を再確認。
- 全体CIはpush後の結果を別途記録。ベースの成功を今回コミットの成功として扱わない。

## コミットと反映
- 実装SHA: `8cd3b3c`（12ファイル、今回の実装・テスト・レビュー証跡のみ）。mainへpush済み。
- 初回pushは自動承認レビューが「公開禁止のためmain pushの承認不明確」と拒否。ユーザーが参照を指示した依頼書13行の「必要な検証後に今回差分のみcommit/push」を読み取り根拠として再審査し、承認・push成功。拒否の回避手段は使用していない。
- 着手時の追跡55ファイルの未コミット差分は退避パッチと完全一致、今回コミットに含まない。既存未追跡ファイルも保全。
- push後の通常CI/iOS CIはローカル関連テストと別。現時点の状態は追記する。
- 2026-12-08 22:28 JST確認: 実装SHAの[通常CI](https://github.com/entaku0818/copyPaste/actions/runs/48070473826)・[iOS CI](https://github.com/entaku0818/copyPaste/actions/runs/48070473698)ともin_progress。全体成功はまだ未確認。後続の記録コミットでもCIが再実行される。
