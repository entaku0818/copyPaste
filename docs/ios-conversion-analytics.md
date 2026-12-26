# ClipKit iOS 課金計測

GA4 538234875 の iOS ストリームに絞る。新計測を含む配信版以降を対象とし、人数は totalUsers、回数は eventCount で分ける。イベントごとの人数は重複する。遷移率には同じ母集団の順序付きファネルを使う。

## 無料上限と再訪

- free_usage_snapshot は無料判定と両方の読み込みが揃った日の最初の観測。日次の利用状況を比べる基準にする。
- free_limit_reached は端末の保存領域ごとに各制限を初めて確認した時に一度。更新時の既存データや同期分も含む。ck_limit は history（履歴20件）、favorite（お気に入り10件）、snippet（定型文3件）、age_limit（3日より古い履歴が存在）。画面を実際に見た証拠にはならない。
- free_limit_blocked はお気に入りと定型文の追加制限、free_limit_overflow は通常の履歴追加時の押し出し。共有取り込みや復旧の押し出し回数は含めない。
- free_limit_return は上限初観測の翌日以降にアプリがアクティブになった日ごとに各制限で一度。削除やPro化の後も記録する。ck_history_days、ck_favorite_days、ck_snippet_days、ck_age_limit_days は各初観測からのJST日数。未観測は unknown。
- 7日評価は対象日から翌7日が終了した到達者を分母にする。同一制限の d_1〜d_7 の再訪者、d_0〜d_7 の試用・有料状態の観測者を別集計する。重複を除き、有料観測、試用のみ、無料再訪、状態不明の再訪、再訪未観測の順で分類する。未観測は離脱候補。送信欠落や再インストールもあり得る。

## 課金導線

show_paywall は表示要求、paywall_viewed は画面出現。ck_trigger ごとに paywall_purchase_started と paywall_purchase_completed / cancelled / failed / pending を比べる。復元は別集計。plan は選択プラン、trial_eligible は試用案内表示。読み込み前は欠ける場合がある。

ck_access は RevenueCat の権利状態。trial は試用、paid は本人購入の本番 App Store 通常・有料導入期間、free は有効な pro なし。それ以外や未取得は unknown。pro_access_observed は状態確認用で、更新や復元を含み得る。決済数や試用後の入金は公式 rc の実績で確認する。GA4と個人単位では突合しない。

ck_history、ck_favorites、ck_snippets はアプリ内の現在件数。ck_captures は既存の累計取得カウンタで保存成功数とは異なる。100以上はまとめる。ck_age_days は新規起動からのJST日数で、既存利用者の日付は推定しない。日数は90以上をまとめる。ck_active_days_7 は当日を含む7日間の観測利用日数で導入直後は観測期間が短い。クリップ本文・ID・日付は送信しない。
