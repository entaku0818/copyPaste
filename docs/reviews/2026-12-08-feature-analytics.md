# ClipKit 機能計測 — 2026-12-08

## 結果
カテゴリ・分類・関連候補・URL挿入要求・画像コピーの固定イベントを既存Firebase Analytics経路へ統合。拡張にはFirebaseを追加せず、同意付きApp Groupキューを本体が回収する。関連単体36件と署名付き実拡張UI1件は成功。DebugView/GA4での実受信は未確認。公開・審査提出・ポリシー配信なし。

## イベント表
全イベント共通のカスタム属性は `source=app|keyboard`、`schema_version=2`、`queue_age_bucket=sameMinute|underHour|underDay|older`。以下の追加属性もすべて閉じたenumで、自由文を受け付けない。

| イベント | 発火点 | 固定属性・意味 |
| --- | --- | --- |
| `content_category_action` | 追加/編集/上下移動/削除の保存結果 | `action=added|edited|reordered|deleted`, `level=root|subcategory`, `outcome=success|failure` |
| `content_classification` | 手動割当・未分類・自動へ戻す操作の保存結果 | `mode=manual|unclassified|automatic`, `outcome=success|failure` |
| `content_auto_classification` | 履歴/カテゴリ変更後の自動分類状態 | `classified_bucket`, `unclassified_bucket`。各 `none|one|twoToFive|sixOrMore`。新規分類件数ではなく観測した状態 |
| `related_tab_viewed` | 関連タブへの明示切替/関連表示中の拡張再表示 | 固定の閲覧イベント。SwiftUI body再描画・入力キー毎には送らない |
| `related_results` | 関連表示中の結果状態 | `result_bucket=none|one|twoToFive|sixOrMore`, `outcome=success|noContext|loadFailed`。件数は画面へ提示する上限適用後の候補数 |
| `related_url_action` | 関連URLの選択とinsertText呼出し | `action=selected|insertRequested`, `outcome=requested`。通常タップとURL変換メニュー。void APIの要求でありホスト挿入成功の確認ではない |
| `related_image_copy` | 関連画像のコピー処理 | `outcome=success|denied|readFailed|invalid|failure`。successは自分が書いたPNGのペーストボード読戻し一致。ホスト貼付け成功はイベント化しない |
| `keyboard_history_load_failed` | 共有履歴の読込失敗 | `outcome=loadFailed`。エラーメッセージやパスは含めない |

既存 `keyboard_snippet_insert_requested` は集計回数と従来schema_version=1の意味を維持し、新しい候補イベントへ二重計上しない。キュー保存ファイルのschema=2とは別。

## プライバシー・同意・キュー
- 入力文/選択文、URL、画像、タイトル、自由カテゴリ名、タグ、キーワード、保存項目UUID、入力先アプリ、エラーメッセージはカスタムイベント・キューへ渡さない。固定enum、source、発生時刻のローカル分単位値と試行回数だけを保存する。発生時刻そのものは送信しない。
- Firebase標準のアプリ/端末情報・アプリインスタンス識別子は既存SDKに付随し得る。匿名計測とは呼ばない。新しい保存UUIDや独自ユーザーIDは送らない。
- 初期OFF。旧v1の同意は「定型文回数のみ」の範囲だったため、v2移行時にOFFへ戻し、未送信診断だけを破棄して再同意を要求。履歴/カテゴリ/課金データは移行・破棄しない。
- 設定の説明を範囲拡張に合わせ、日英の専用 `FeatureMeasurement.strings` を追加。既存の53言語Localizable未コミット差分は変更しない。他言語の新説明は英語fallback。
- OSファイルロック＋プロセス内ロックで同意・キュー・排出を同じトランザクションにする。最大100件、満杯では最古を破棄、7日超を失効。ローカルadapterが「SDKへ渡せなかった」と返す場合は最大3回の送信試行。SDK未準備では保持。
- SDK呼出し前にclaimを保存し、受理済みの再排出を防ぐ。クラッシュ等では欠損し得るbest effort。Firebase.logEventは配信ackを返さず、SDKへ渡した後のネットワーク再送はFirebase側の処理。ローカルキューの受付成功を実受信とは扱わない。
- OFFで未送信キュー/定型文回数を消去。排出と撤回の競合をロックで遮断。Firebaseの静的収集停止フラグでも新計測を停止・破棄。SDKへ既に渡した過去イベントの撤回はしない。既存app_open等の別経路は変更しない。
- Full Access=falseでは共有キューへの書込自体を拒否。画像拒否は型付き計測要求を出すが、この条件ではGAへ送れない。DEBUGのキュー状態 `fullAccessDenied` でのみ観測でき、拒否率をGAだけで算出できない。App Group unavailableもローカル `unavailable` で、送信成功や件数を偽装しない。
- 関連結果は同じbucket/outcomeを1表示activation内で抑止し、キューでも同じ固定状態を分単位で集約。自動分類はローカルの内容/分類snapshot変更時だけ集計し、再描画・favorite・履歴の並び順変更だけでは再計上しない。snapshotのUUID/内容は送らない。再同意でdedupもリセット。
- 本体ContentViewの起動/foregroundで拡張分を回収。本体のカテゴリ操作は同じ同意付きキュー経由で既存SDKへ渡す。送信時刻（GAのイベント時刻）を発生時刻とは呼ばず、遅延はqueue_age_bucketで区別。

## ファネルの読み方
1. `content_category_action`/`content_classification` のsuccess/failureで整理機能の利用と保存失敗を確認。
2. `related_tab_viewed` → `related_results` の結果有無 → `related_url_action` のselected/insertRequested、または `related_image_copy` successを機能利用の概況として見る。
3. bucket集約・同意対象・Full Access・キュー欠損・遅延があるので、イベント総数を厳密な一対一CVRへ変換しない。同じ保存項目の再利用回数はUUIDを送らないため測れない。反復する機能利用の集計として読む。
4. URL requestedや画像copy successをホスト貼付け成功へ読み替えない。通常の文字欄と画像対応欄の差、拒否/未取得の欠測を含む。未公開版なので実ユーザー効果・DL改善は未評価。

## 検証と受信確認範囲
- `/private/tmp/clipkit-feature-analytics-final.xcresult` / 同 `.log`: Debugアプリ＋拡張の署名付きbuild/test成功。
- 単体36件成功: キュー/同意/移行/上限/7日期限/3試行/排出重複/撤回競合/破損/負の時刻、SDK bridge spy、停止フラグ、キーボードセッションspy、カテゴリ保存成功後の呼出し/保存失敗/分類mode/自由文非送信、既存分類・履歴保持。
- 実際の拡張UI1件成功（約151秒）: 通常キーボード→ClipKit→候補、URL挿入、画像コピー読戻し→ホスト手動Paste、拒否、読込失敗/復旧、secure置換。これは同意OFFの機能回帰テストで、実キュー→Firebase受信確認を行ったものではない。
- SDK bridgeのspyは固定イベント名/完全な固定属性・1回呼出しを検証。Firebase live adapterのコンパイル/既存SDK接続は確認したが、DebugView/GA4受信は未実施。利用可能なFirebaseコネクタにAnalytics/DebugView参照APIはなく、受信成功と記載しない。
- App Privacy: 新しいカスタムデータ種別として本文/画像/URLは増やさないが、Usage Data / Product InteractionのAnalytics用途の範囲が増える。Firebase標準Identifiers/Device情報も確認が必要。既存 `docs/app-preview/international/PRIVACY-REVIEW.md` には12/3の公開ラベル不一致記録がある。現在のASC申告は今回取得・変更しておらず、整合済みとはしない。
- `lp/privacy-policy.html` のローカル日英説明を更新。公開していない。将来配布前にASC申告と公開ポリシーを照合する。

## CIと反映
既存全体CIは停止しない。現在のworkflowは新pushで実行中CIをキャンセルする設定だったため、iOS CIの `cancel-in-progress` をfalseにし、既存実行を残して後続を待機させる。テスト内容・ゲート・self-hosted条件は維持。長時間完了待ちは今回しない。今回の実装SHAは `84ef4ed7f09ac27aee5f46a221b2e9bd528cee04`。既存差分55ファイルは完全一致で保全。


- 実装commit [84ef4ed](https://github.com/entaku0818/copyPaste/commit/84ef4ed7f09ac27aee5f46a221b2e9bd528cee04) をmainへpush済み。
- push後の[通常CI](https://github.com/entaku0818/copyPaste/actions/runs/48081414933)はin_progress、[新iOS CI](https://github.com/entaku0818/copyPaste/actions/runs/48081414986)はpending。既存 [7ac5c64 iOS CI](https://github.com/entaku0818/copyPaste/actions/runs/48077290565) はin_progressのまま保持され、キャンセルされていないことを23:26 JSTに確認。完了待ちは本人指示に従い行わない。
- 検証抜粋: [feature-analytics-verification.log](2026-12-08-feature-analytics-verification.log)。後続のSHA/状態記録とコメント明確化だけのcommitは `[skip ci]` とし、既に待機中の実装CIを置き換えない。
- 最終状態回収: 実装84ef4edの通常CIはcompleted/successへ更新。新iOS CIはpending、既存7ac5c64 iOS CIはin_progressのまま保持。全体iOS成功とは報告しない。

### 2026-12-09 CI回収と申請準備

`84ef4ed` の通常CI 48081414933 / iOS全体CI 48081414986 はいずれも success。呼出しテスト・実拡張接続の検証とFirebase実受信の区別は変更なし。本人の追加指示で1.8.0 (49) の審査申請準備を開始したが、AppleのバージョンAPI500/管理画面エラーで未提出。App Privacyの最新宣言は画面エラーにより未検証。ポリシーWeb反映は自動承認レビュー拒否のため別途承認待ち。公開・審査済みとは扱わない。

### 申告・公開説明の現状確認（2026-12-09）

Apple一時障害解消後の認証済みApp Privacy画面では製品の操作とデバイスIDがAnalytics目的・ユーザー関連付けありとして既に申告されていた（8種類の収集データ申告）。今回の固定属性イベント追加でそのデータ種別は増えない。本人が別途ポリシー公開を承認しFirebase Hosting更新成功。公開URLを再取得し拡張後の任意計測・上限・内容非送信・ホスト貼付け非観測の説明を確認。Firebase新イベント実受信は引き続き未確認であり、SDK呼出しテストの成功と区別する。

### 1.8.0 (49) の配布ビルド

署名付きarchive/export、IPA深い署名検証、App Group一致、App Store Connectアップロード成功。2026-12-09 00:48 JST時点でApple upload正式状態PROCESSING（エラー/警告0）、ビルド一覧49は未出現で**審査未提出**。追加計測の本番受信は依然未確認。最新通常CI success、最新版全体iOS CIはテスト実行中（それ以前の機能/計測・番号更新版は全体success）。

### 審査提出完了（2026-12-09 朝）

1.8.0 (49)を提出し、Apple APIでWAITING_FOR_REVIEW/MANUALを再取得。reviewSubmission `59f1da94-257e-42fd-ba8c-28f9440e3e03`。公開は未実行、Firebase新イベント実受信も未確認のまま。再開時の全体CI失敗は旧スクショ生成テスト2件の描画クラッシュで、テスト方式修正後4件の撮影テストが成功。計測/製品コードの配布ビルドは変更せず、新全体CI48190939954は再実行中として区別する。

### 2026-12-10 審査修正版50

評価依頼をオンボーディング後の利用記録から72時間以上・起動2回以上へ制限し、1.8.0 (50)を再提出。firstReviewEligibleUseDateはローカルのみで分析イベントへ追加しない。計測機能/固定属性/同意キューは変更なし。Apple readbackでWAITING_FOR_REVIEW/MANUAL/build50を確認。関連unit107+UI1成功、最新全体CIは待機中として区別。Firebase新イベントの実受信は引き続き未確認。
