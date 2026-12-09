# ClipKit growth MVP — 2026-12-08

## 最終結果（全体CIは状態記録）
- カテゴリ・サブカテゴリ編集、ローカル自動分類／手動修正、キーボード入力関連候補を実装。
- 最終Debugビルド（アプリ＋拡張）と関連単体87件成功。カテゴリ追加・改名・削除UIテスト1件成功。実拡張とDEBUG UIKitホストの接続フローも成功。全体iOS CIは回収継続中、実機・他社ホストは未確認。
- 既存履歴・画像・お気に入り・ゴミ箱の保持、既存Codable、破損メタデータ非上書きを検証。既存CoreData/CloudKitスキーマと着手時差分55ファイルを保全。
- 実際のキーボード拡張から画像をコピーし、リッチUITextView側のPasteで添付1件を実測。画像直接挿入や全ホスト対応は主張しない。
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

## 初回のUIKit単体プローブ（実拡張未接続時）
- iOS 27.0 / 専用シミュレータ / UIKitテストホスト: PNGペーストボードを実際に作成。canPasteはUITextField=false、通常UITextView=false、allowsEditingTextAttributes=trueのUITextView=true。
- UIWindowへ接続したリッチUITextViewをfirst responderにして paste(nil) を実行し、NSTextAttachment=1・attributedLength=1を実測。URLのカーソル位置挿入で既存文字列の前後保持も成功。
- 未接続UIInputViewControllerのプロキシはbefore=nil、after=nil、selectedTextは非nil。これは未接続プロキシの観測に限り、実際の拡張で取得可能な文字数・ホスト制約の実測ではない。
- 初回時点では実拡張での文脈長、secure/電話入力欄、他社ホストの許否、Full Access許可/拒否、他社アプリの画像貼り付けは未確認だった。拡張・secure・Full Accessは後述で実測、電話入力欄・他社アプリは引き続き未確認。文脈はホストが返した範囲だけ使用し、nil/空なら候補なしの案内。全文読取や全ホスト対応とは主張しない。
- 参照したApple仕様: [text interactions](https://developer.apple.com/documentation/uikit/handling-text-interactions-in-custom-keyboards)、[keyboard configuration](https://developer.apple.com/documentation/uikit/configuring-a-custom-keyboard-interface)、[custom keyboard extension guide](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/CustomKeyboard.html)。secure/電話系入力欄や拡張を禁止するホストではシステムキーボードに置換され得る。
- 画像内容の新規認識は追加していない。既存OCR・手動分類・キーワードを使用。外部AI／新規課金／ストア公開／審査提出なし。
- 新規UI文言は既存のString(localized:defaultValue:)方式で日本語fallbackを用意。全53言語の追加翻訳は未実施。

## 検証途中の結果
- tests3: 関連単体86件成功（履歴Feature66、保存8、履歴保全1、カテゴリ8、ホスト3）。カテゴリUIテストは画面外行の対象指定で失敗し、階層証跡から背後の履歴フィルタを誤指定していたことを確認。専用シミュレータのみで発生し、対象指定を修正後のtests4で成功。
- SwiftLint: 今回対象にerror 0、warning 20（既存キーボードのtrailing comma等を含む）。git diff --check成功。UIテストlocalization matrix 53言語整合チェック成功。
- 着手時の追跡差分55ファイルは、退避パッチとの完全一致を確認。
- 構造上の入力制約: 既存ClipKitキーボードは履歴/定型文ピッカーで通常の文字キーを持たない。システム等で入力・選択後にClipKitへ切り替えて関連タブを選ぶ導線。別キーボードが表示されている間の入力は監視できず、常時の候補バーではない。拡張がアクティブな間のtextDidChange/selectionDidChangeと再表示で更新する。


## 初回MVP検証（22:27）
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

## 追加確認への対応（2026-12-08 継続中）
- 依頼書末尾のClipKit追加確認を確認。通常入力→ClipKit切替→関連タブの範囲で、実際の拡張とホスト接続を検証する。
- 既存差分を `/private/tmp/clipkit-growth-continuation-existing.patch` へ保全。
- 専用の `ClipKit-Growth-Connection` / iOS27シミュレータを作成し、Settingsから実拡張を有効化するUIテストを準備。DEBUG専用の入力ホストと決定的な保存URL/画像fixtureを追加中。ユーザー端末・既存CI端末は変更しない。
- 前回main `44e08c3` の通常CIは成功。iOS CIは現在build段階で実行中、完了結果を回収する。
- 実機一覧をdevicectlで再確認。物理iPhoneはdisconnected/unavailableのため、この継続作業では専用シミュレータを使用。
- Settings有効化テストの初回失敗は、GeneralがCellでなくButton、Add New Keyboardが省略記号なしのAddNewKeyboard識別子になったOS UI差分。実際の階層を確認して修正。通常ホストの起動・fixture保存・通常キーボードでの入力は確認済み。
- 実際のキーボード選択メニューに `ClipboardKeyboard — ClipKit` が表示されることをホスト側で確認。選択項目はButtonではなくCellで、テストを修正。
- 不具合修正: 拡張の履歴読込失敗がログのみで、以前読み込んだ候補を保持していた。loading/loaded/failedの明示状態、失敗時キャッシュ消去、古い非同期読込結果の無効化、履歴/関連タブ切替時の再読込を追加。
- 専用DEBUGシミュレータに限って履歴読込失敗を注入する回帰検証を用意。通常ビルド・任意の端末では有効化されない。
- 実拡張接続の初回観測: `before=8 after=nil selected=nil fullAccess=true`（通常UITextViewへ「カフェ cafe」と通常キーボードで入力）。未接続プロキシの代用品ではなく、OSのキーボードメニューから選択した実際のClipboardKeyboard拡張の診断表示で確認。
- 署名なし（CI用CODE_SIGNING_ALLOWED=NO）ではApp Group登録がなく、ホストと拡張が別の保存領域を読んでいた。実接続用にアドホック署名したsimulator buildへ切替。simctlで `group.com.entaku.clipkit` の共有コンテナ登録を確認済み。CIのビルド成功だけで共有接続を確認済みとはしない。
- App Group未取得時にキーボードが空のプライベート履歴へ黙ってフォールバックしないよう、読込前のコンテナ確認を追加。失敗は明示エラーとして扱う。全体のPersistenceControllerや既存履歴モデル／移行処理には変更なし。


## 追加確認の実接続結果（署名付き / iOS 27.0）
OSのキーボード選択メニューから起動した実際のClipboardKeyboard拡張と、ClipKitのDEBUG専用UIKitホストを接続。プロキシを差し替えるモックではない。`/private/tmp/clipkit-connection-final10.xcresult` の最終一連テスト成功（1件、158秒、2026-12-08 22:57 JST）。

| 確認対象 | 実測・結果 |
| --- | --- |
| 通常入力→切替→関連候補 | 通常キーボードでcafeを入力、OSメニューでClipKitを選択。保存URL・画像を提示、URLを実ホストへ挿入 |
| 長い文脈 | ホスト400文字に対しbefore=300、after=nil、selected=nil。照合は取得片の末尾160文字のみ。300文字を全OS/ホストの保証値とはしない |
| 選択文字 | before=7 / after=7 / selected=4。「cafe」を保存URLで置換し、前後のprefix/suffix保持をアサート |
| 空文脈 | before=nil / after=nil / selected=nil。候補なし案内、URL候補なし |
| 読込失敗・復旧 | 実拡張で履歴読込エラーを注入。既存候補が消え、エラー表示。復旧してタブ再選択で再表示 |
| 画像 | Full Access=trueで候補画像をコピー。実ホスト側のPasteでNSTextAttachment=1。コピーだけで直接画像挿入とは扱わない |
| Full Access拒否 | Settingsで実際にオフ、拡張診断fullAccess=false。画像候補選択でコピーを拒否し、フルアクセス案内を表示 |
| secure入力欄 | 実UITextField.isSecureTextEntry=true。ClipKit UIは消え、システムキーボードに置換 |
| 片付け | 固定fixture2件とその分類だけを削除、既存履歴を全消去する処理なし |

- サンプルPNG・通常/リッチ/secureのUIKitホストについての結果。実機、他社アプリ、電話入力欄、大容量画像、各OS版の許否は未確認。
- 検証ホスト・失敗注入はDEBUGかつsimulator、`ClipKit-Growth`接頭辞の専用端末と明示起動引数でのみ有効。Release/実機では含まれない。CloudKitを起動引数でdisabledにしてfixtureを端末間同期させない。
- 設定変更でOSがアプリを起動引数なしで再起動するケースを観測したため、UIテストはSettings復帰後に検証引数付きで明示再起動する。通常キーボードを明示選択してから入力し、切替導線を検証する。
- 最終差分の関連単体87件は再成功（final9のunit部分）。同実行のUI部分は権限変更後の検証引数消失で失敗し、明示再起動に修正後のfinal10で実接続フローが成功。DEBUGホストの状態更新警告も非同期反映へ修正し、最終ログでは該当警告0件。

- 最終実測証跡: [抜粋ログ](2026-12-08-keyboard-connection-verification.log)、[入力→実拡張の候補](2026-12-08-keyboard-related.png)、[読込失敗時の表示](2026-12-08-keyboard-read-error.png)、[拡張コピー→ホストPaste](2026-12-08-keyboard-image-paste.png)、[secure入力での置換](2026-12-08-keyboard-secure.png)。
- 再現コマンド（専用sim作成・起動後）: `xcodebuild -project ios/copyPaste.xcodeproj -scheme ClipKit -configuration Debug -destination id=FBAE6ACF-5FEA-427B-9938-FB7EF5D68D1A -derivedDataPath /private/tmp/clipkit-growth-build -parallel-testing-enabled NO -only-testing:ClipKitUITests/KeyboardConnectionUITests test CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO`。端末名は `ClipKit-Growth` 接頭辞が必要。通常CI端末ではこの実接続テストをskipし、Settingsや履歴を変更しない。
- 今回追加/変更対象のSwiftLintはerror0・warning15、git diff --check成功。初期55ファイルの既存差分と未追跡ファイルは保全。

## 継続修正の反映と全体CI
- 継続修正SHA: `7ac5c64c002733068a22c3f40dc0b4b4ecdc0424`、mainへpush済み。今回の10ファイルのみ、既存55ファイルの差分は完全一致で保全。
- 前回main `44e08c3` の[通常CI](https://github.com/entaku0818/copyPaste/actions/runs/48070580971)・[iOS CI](https://github.com/entaku0818/copyPaste/actions/runs/48070580865)は両方completed/successを回収。iOS: 単体312件（skip1）、UI10件（skip5）、失敗0。起動matrix318/318とカテゴリCRUDのUIも成功。
- 前回CIを途中キャンセルせず最終成功・artifactアップロード・後処理まで待ってから修正をpush。修正コミットのCIは別途結果を確認する。

- `7ac5c64` の[通常CI](https://github.com/entaku0818/copyPaste/actions/runs/48077290370)はcompleted/success。 [iOS CI](https://github.com/entaku0818/copyPaste/actions/runs/48077290565)は実行中。ローカルの実接続成功と全体CIを別々に記録する。
- 保存・移行の範囲: CoreDataスキーマ変更を伴わない追加メタデータ方式。既存ID・画像・お気に入り・ゴミ箱の保存前後保持と旧Codable互換を確認。複数実機でのCloudKit実同期の再試験は今回未実施（実機未接続）、既存の同期・移行実装は無変更。

## 計測追加（本人指示「あと計測も」）
- 計測実装・イベント表・ファネル・同意移行・受信確認範囲は [feature-analytics](2026-12-08-feature-analytics.md)。新SDKなし、拡張Firebaseなし、自由文/URL/画像/カテゴリ名/タグ/キーワード/保存UUIDなし。
- 最新ローカル検証は関連単体36件＋実拡張UI1件成功。SDK bridge spyと実受信は区別し、DebugView受信は未確認。
- 本人の優先指示により長時間の全体CI完了待ちは終了し、既存runは停止せず状態を記録。7ac5c64の通常CIはsuccess、iOS CIはbuild success・test in_progress（23:22〜時点）。追加pushで既存CIを自動キャンセルしないようiOS concurrencyを待機方式へ変更、テスト内容/ゲートは維持。

- 計測追加SHA `84ef4ed7f09ac27aee5f46a221b2e9bd528cee04` をmainへ反映。旧7ac5c64 iOS CIは継続、新計測iOS CIはpending、通常CIはin_progress（23:26 JST）。本人指示どおり全体完了待ちをせず結果を返却。イベント表・検証・未確認事項はfeature-analytics記録を参照。

## 2026-12-09 審査申請・スクショ更新の追加依頼

本人の「やれや！！！」により、従前の審査提出禁止を解除し、スクショ更新と新バージョン申請を開始。公開操作とは区別し、新版は手動公開を予定。
- 機能・計測コミット `84ef4ed7f09ac27aee5f46a221b2e9bd528cee04` の通常CI `48081414933` とiOS全体CI `48081414986` は双方 success を回収。以前の `7ac5c64` iOS CI `48077290565` も success。
- 1.8.0 (49) の版・ビルド番号とJA/ENリリースノートを `266558b` でmainに反映。55ファイルの着手前差分はパッチの完全一致で保全を再確認。
- 配布ソースは `git archive 266558b` で別ディレクトリへ展開。既存未コミットのidle-lock等は配布ソースに含めない。署名付きReleaseアーカイブ作成中。
- 新スクショは実際のカテゴリ編集UIと、実キーボードに合わせた関連候補UIを含む。文字キーボード新規実装や画像のホストへの直接挿入をうたわない。JA/EN・iPhone/iPadの20枚を生成・確認中。
- App Store Connect APIではバージョン一覧・既知ID直接取得・新バージョン作成がHTTP 500 `UNEXPECTED_ERROR`。builds/appInfos/reviewSubmissionsは応答する。ログイン後のChrome配信/プライバシー画面も「問題が発生しました」。申請済み・スクショ反映済みとは報告しない。
- 既存ポリシーのFirebase Hosting反映は自動承認レビューが拒否。「App Store申請の依頼は別サイト公開の明示許可ではない」という理由。該当Web公開のみ追加承認を質問済み。回避実行しない。

### 申請準備の続報（2026-12-09 00:17 JST）

- Apple側の一時エラーは解消。最新公開版1.7.11 (48)をAPIで確認し、1.8.0の手動公開版 `170666d5-614f-45e3-a574-c20d36291f77` を作成。JA/en-US/en-GB/en-CA/en-AUのリリースノート反映済み。
- 日英20枚（iPhone 1320×2868 / iPad 2048×2732）のアップロード後readbackが全件 `COMPLETE`。今回変更対象以外の言語・公開済み版は維持。記録 `docs/releases/1.8.0-49/screenshots-readback.json`。
- スクショで英語カテゴリUIが日本語fallbackになる不具合を発見し、専用日英ContentCatalog表へ修正。カスタム名/保存値保持の追加3件を含むContentCatalogTests全12件成功。JA/EN実描画テストも成功。
- 追加翻訳監査でキーボード拡張のRelated/画像コピー/履歴失敗など12キー不足を修正。地域別英語も確認中。日英以外への新機能の全翻訳は未提供で、対応完備とは扱わない。
- App Privacyの現行画面で製品の操作・デバイスIDのAnalytics利用（ユーザー関連付けあり）、広告・診断・購入等の8種類の申告を確認。旧Data Not Collectedの指摘は現状に該当しない。`privacy-readback.json` に観測記録。
- ポリシー公開は本人の追加承認後に実行し成功。公開URLの本文を再取得しカテゴリ操作・最大100件・英語説明の反映を確認。
- 最初の配布アーカイブは共有SPMキャッシュ参照とCrashlyticsスクリプトの期待パスの不一致で失敗。専用DerivedDataのSourcePackagesを実キャッシュへ接続し、翻訳修正込みで再実行中。未提出のまま。

### 翻訳漏れ追加調査

ユーザー「他翻訳漏れある？」を受け全Swiftと静的ローカライズキーを監査。キーボードの今回追加12キーがenおよび英語地域別4種に不足していたため補完。英語5種×12キー=60件のFoundation実lookupを確認。非英語・非日本語の46ロケールには新12キーの個別翻訳なし。ドイツ語辞書で旧日本語defaultValueに落ちることを実測したため、未翻訳時は英語を表示するfallback修正を追加。全言語翻訳完備とはしない。ユーザー入力のカテゴリ名・キーワードは翻訳対象から除外して保持。既存PersistenceControllerの日本語LocalizedErrorは主にログ経路で、ユーザー表示到達は未確認。

### 翻訳修正の検証完了

- `79a896c` までmain反映。キーボード英語5種・日本語・ドイツ語fallbackの12キー×7=84 lookup一致、Swift構文解析成功。53 app localizationのUIテスト起動マトリクス整合チェック成功。
- 公開済みポリシー本文は今回の任意計測説明を含むことを再取得して検証。
- AppleスクショreadbackのsourceFileChecksumとローカル画像のMD5は20/20一致。
- 配布ソースのtracked iOSファイル366件が `79a896c` と完全一致、既存55 tracked差分の保存パッチも完全一致。配布アーカイブ中の展開更新で署名入力mtimeが変わったため途中ビルドを破棄し、ソースを固定して再実行（署名検査を緩和する設定は使用せず）。
- 最新通常CI `48091867836` success。最新iOS CI `48091867746` pending、継続中の `48089408718` はBuild success / Test in progress。途中の待機runはGitHub concurrencyの待機入替でcancelled、実行中runは停止していない。機能・計測版 `84ef4ed` の全体成功と、最新翻訳版の待機状態は区別する。

### 配布ビルドアップロード完了（2026-12-09 00:29 JST）

固定ソース `79a896c` のRelease archive/export成功。IPAのdeep/strict codesign検証成功。本体・キーボード・ウィジェットはいずれも1.8.0 (49)、team 4YZQY4C47E、get-task-allow=false、共通App Group一致。アーカイブ済み実拡張のja/en/英語地域別4種の辞書を読み「関連」/「Related」を確認。altoolのUPLOAD SUCCEEDED（エラーなし）、Delivery UUID `397f4f2c-fa90-4ccb-b29e-47fc1bbd0c24`。Apple側のbuild一覧への出現/処理完了を待ち、未提出の状態。

### Apple処理待ちで未提出（2026-12-09 00:48 JST）

ビルド49はアップロード後約20分、Apple `buildUploads/397f4f2c-fa90-4ccb-b29e-47fc1bbd0c24` の正式状態が `PROCESSING` のまま（errors/warnings/infosいずれも空）。`/builds?filter[app]=6759832862&filter[version]=49` は0件で、審査版に選択できない。**審査提出は未完了**。アップロード成功を提出成功と扱わない。二重アップロードやビルド差替えはしない。

完了済み: 1.8.0 MANUAL版作成、JA/EN等リリースノート/正確な審査手順、JA/EN×iPhone/iPadスクショ20枚COMPLETEかつchecksum一致、本人承認後のポリシー公開、現行App Privacy照合、日英ローカライズ修正、署名付きarchive/export/upload、既存55差分保全、main反映。残る外部条件はAppleのビルド処理完了。処理完了後、VALIDビルド49を版 `170666d5-614f-45e3-a574-c20d36291f77` に関連付け、MANUAL/画像COMPLETE/審査メモを再確認してreviewSubmissionへ提出し、WAITING_FOR_REVIEW等を読み戻す。

通常CI最新 `79a896c` /48091867836 success。iOS全体は機能/計測版84ef4edと1.8.0番号更新版266558b（48089408718）がsuccess。最新翻訳版79a896c /48091867746はBuild success / Test in progressで、全体成功と断言しない。最新全体CIは状態記録で可という本人条件に従い、長時間の完了待ちは最終結果返却の条件にしない。App Store公開は未実行。

補助提出スクリプト `/private/tmp/clipkit_submit_growth.py` は作成済みだが未実行。ビルドVALID/手動公開/画像20件COMPLETEの前提検査後に関連付け・提出を行う。再開時にはApple状態と最新CI失敗有無を再取得し、既存未完了reviewSubmissionがあれば重複作成しない。

## 審査提出完了（2026-12-09 朝）

本人「審査提出して」で再開。Apple uploadはCOMPLETE、ビルド49はVALID/APP_STORE_ELIGIBLEへ進んでいた。
- 1.8.0 (49)、App Store version `170666d5-614f-45e3-a574-c20d36291f77` を審査へ提出。
- reviewSubmission `59f1da94-257e-42fd-ba8c-28f9440e3e03`。
- 提出後の別GETで `WAITING_FOR_REVIEW` / `MANUAL` / 関連付けbuild49を確認。**公開は未実行**。
- JA/ENスクショ20件COMPLETEを提出直前にも再確認。
- 再開時に最新iOS全体CI48091867746のfailureを発見。ログ取得で失敗は旧ScreenshotRenderTestsの2件、Native NavigationStackをImageRendererで直接flattenする経路のSwiftUI fatal（`no current update to enqueue action to`）と特定。UI全体・カテゴリUIテストは0失敗。プロダクト修正ではなく旧撮影テストをnative UIWindow/UIHostingController snapshot→ImageRendererの方式へ修正。
- 修正後ScreenshotRenderTests 2件＋GrowthScreenshotRenderTests 2件=4件すべて成功。ログ `/private/tmp/clipkit-screenshot-regression-fix.log`、xcresult `/private/tmp/clipkit-growth-build/Logs/Test/Test-ClipKit-2026.12.09_08-51-27-+0900.xcresult`。
- テスト修正main `3f79b84`、配布ビルド49の製品コードは79a896cのままで変更なし。新通常CI48190940084/iOS全体CI48190939954は開始済み。全体再実行完了とは扱わず、本人の最新全体CIは状態記録で可という条件に従い結果返却。既存55ファイル差分の完全一致も再確認。
- 提出証拠は `docs/releases/1.8.0-49/version-submitted.json`、`submitted-build.json`、`review-submission-readback.json`。

## 2026-12-10 評価依頼のタイミングに関する却下対応

本人が共有したApple指摘は、価値を十分体験する前の初回起動/オンボーディングで評価依頼が出る点。1.8.0 (49) はREJECTED、既存reviewSubmissionはUNRESOLVED_ISSUESを確認。

本人の指定「三日後」「2回目以降」に従い、全停止案は採用せず、次のAND条件を実装した。
- オンボーディング完了済み。
- 初回のオンボーディング後利用の記録から72時間以上。
- 起動回数2回以上。
- 従来の前回表示から90日・foreground/PiP・App Open広告の制限も維持。

新規日付 `clipkit.firstReviewEligibleUseDate` はローカルのみ。オンボーディング中は日付を記録せず、数日前に開始して未完了だった人へ完了直後に出る抜け道を防ぐ。既存ユーザーで日付がない場合も更新後に記録し72時間待つ。過去の起動回数から日付を推測/遡及しない。システムダイアログ呼出し直前にも日付・起動回数・完了フラグを再検査。設定からの明示的なレビュー投稿は維持。

製品修正 `2301cb6`、ビルド50。署名付きarchive/export成功、IPAのdeep/strict署名検証成功。本体/キーボード/ウィジェットは1.8.0 (50)、App Group一致、get-task-allow=false。UPLOAD SUCCEEDED、Delivery UUID `1d09a2f0-a4a9-4de4-877c-e806b1a4c09f`。Apple uploadはPROCESSING・errors/warnings空、まだ再提出していない。

日付判定等の39 tests成功（3日直前/ちょうど、未来/欠落、既存起動回数、オンボーディング未完了/復帰）。初回UIテストはunitの3日前fixtureが残っていてeligibleになって失敗したため、テストデータを分離。DEBUGかつsimulator限定のfixture初期化を追加しReleaseには含めない。修正版UI1件/0失敗、3起動（初回/2回目相当/高起動回数でも当日）で非表示を確認。証拠 `/private/tmp/clipkit-review-three-day-ui-isolated.log` と同名xcresult。

既存のレビュー待機時間テスト2件にsleep登録前advanceの競合があり、登録との同期・仮想時刻検証を追加。対象2件pass（599ms非呼出/600ms呼出維持）。テスト修正 `c93c8c8` / `6580afd`。製品の600ms待機は変更なし。関連4unitclassesの最終一括runは継続中。既存55 tracked差分は保存パッチ一致で保全。

再提出は既存の却下項目を修正済みとして更新し、同じsubmissionを再送する経路を準備。Apple公式: https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/manage-a-submission-with-unresolved-issues/ 、API属性 https://developer.apple.com/documentation/appstoreconnectapi/reviewsubmissionitemupdaterequest/data-data.dictionary/attributes-data.dictionary 。外部メッセージ返信はしていない。

### 3日条件の修正版を再提出完了（2026-12-10 01:09 JST）

- 本人の最終条件「3日後、2回目以降」を採用。関連4unitclassesは107件/0失敗、UIは1件/0失敗（3起動ケース）。最終証拠 `/private/tmp/clipkit-review-three-day-unit-final.log` と `.xcresult`、`/private/tmp/clipkit-review-three-day-ui-isolated.log` と `.xcresult`。
- テスト中の既存Clock競合は2箇所ともsleep登録同期と厳密600msチェックを追加して最終suite内でも成功。製品の待機時間は変更していない。
- Appleのビルド50はCOMPLETE/VALID。1.8.0へ50を関連付け、既存の却下項目をresolvedに更新して同じreviewSubmissionを再提出。
- 再取得したversion/buildで **1.8.0 (50) / WAITING_FOR_REVIEW / MANUAL** を確認。reviewSubmission `59f1da94-257e-42fd-ba8c-28f9440e3e03`。App Store公開は未実行。
- JA/ENスクショ20枚は再提出直前に全COMPLETEを再確認し維持。更新説明と審査メモも3日・2回目以降・オンボーディング完了・既存日付未記録時の待機を説明済み。
- 配布製品コードは2301cb6。以後の6580afd等はテスト同期/fixture（DEBUG+simulator限定、Release除外）と更新説明の修正。最新通常CI48344887560 success、最新全体iOS CI48344887780 pendingとして区別。旧実行中CIを手動停止せず、状態記録で結果返却を優先。
- 既存55 tracked差分は最終時点でも保存パッチと完全一致。結果・提出証拠は `docs/releases/1.8.0-50/` に保管。
