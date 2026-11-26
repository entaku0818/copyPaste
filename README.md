# ClipKit

バックグラウンドでもクリップボードを監視し、コピーした内容を自動的に保存します。Picture-in-Picture（PiP）モードを活用することで、iOS 16以降の制限を回避しています。

## ✨ 主な機能

### 基本機能（無料）

- ✅ **バックグラウンドクリップボード監視**
  - PiPモードを使用してバックグラウンドでもクリップボードを監視
  - 自動PiP起動（アプリ起動2.5秒後）
  - リアルタイム状態表示

- ✅ **履歴管理**
  - 最大20件の履歴を自動保存
  - コピー日時の表示
  - スワイプで削除
  - 共有シートからショートカットでテキストやURLを保存

- ✅ **複数フォーマット対応**
  - テキスト
  - 画像（サムネイル表示・プレビュー機能付き）
  - URL（ホスト名表示）
  - ファイル（準備中）

- ✅ **iCloud同期**
  - 複数デバイス間で履歴を同期（20件まで）

### Pro機能（サブスクリプション）

- 👑 **無制限履歴**
  - 件数の上限なし（無料版は直近3日・20件まで）

- 👑 **高度な検索機能**
  - テキスト、URL、ファイル名から瞬時に検索
  - 大文字小文字を区別しない

- 👑 **お気に入り/ピン機能**
  - 重要な項目を固定
  - 自動的にリストの最上位に表示

- 👑 **ホーム画面ウィジェット**
  - 3サイズ（小・中・大）のウィジェット
  - アプリを開かずに履歴を確認

- 👑 **キーボードエクステンション**
  - どのアプリでもキーボードから履歴にアクセス
  - 素早いペースト操作

- **テキスト変換**
  - 大文字/小文字・改行除去・空白トリム（無料）
  - 👑 スネークケース/キャメルケース・全角/半角・Markdown除去・URLエンコード/デコード（Pro）
  - 👑 キーボードから変換して貼付け（Pro）

### 技術的な特徴

- ✅ **TCA（The Composable Architecture）による実装**
  - テスタブルで保守性の高いコード
  - 状態管理の明確化

- ✅ **RevenueCatによるサブスクリプション管理**
  - シンプルな購入フロー
  - 7日間の無料トライアル

- ✅ **詳細なログ機能**
  - os.logによる構造化ログ
  - カテゴリ別ログ（PiP, Clipboard）

### 🔜 今後実装予定

- [ ] 共有エクステンション
- [ ] ショートカット/Siriアクションの追加（最新のコピー取得・スニペット貼り付け）
- [ ] Spotlight検索対応
- [ ] カスタムスニペット機能

## 💰 価格プラン

### 無料版
- 履歴20件まで
- 基本的なコピー＆ペースト
- iCloud同期（20件まで）

### Pro版
- **月額**: ¥250
- **年額**: ¥2,400（月額換算 ¥200、20%オフ）
- **7日間無料トライアル**

Pro版の特典：
- 無制限履歴（無料版は直近3日・20件まで）
- 高度な検索機能
- お気に入り/ピン機能
- ホーム画面ウィジェット
- キーボードエクステンション
- 高度なテキスト変換機能

## 📱 動作環境

- iOS 17.0以上
- iPhone / iPad
- Xcode 15.0以上（開発環境）
- Swift 5.9以上

## 🚀 使い方

詳細な使い方は[ヘルプドキュメント](docs/HELP.md)を参照してください。

### クイックスタート

1. アプリを起動
2. クリップボードアクセスの許可を承認
3. 自動的にPiPモードに入り、監視が開始されます
4. 他のアプリでテキストをコピーすると自動的に保存されます

### PiPモードについて

PiPモードは、アプリがバックグラウンドでもクリップボードにアクセスできるようにするための仕組みです。小さなビデオウィンドウが画面の隅に表示されますが、これによりiOS 16以降のクリップボード制限を回避しています。

### 共有シートから履歴に保存

1. 「ショートカット」アプリで新規ショートカットを作成し、「ClipKitに保存」と名前を付けます。編集画面が表示されていない場合は「エディタ」を開きます。
2. ClipKitの「ClipKitに保存」アクションを追加します。
3. ショートカットの詳細で「共有シートに表示」をオンにします。エディタで共有シートから受け取る種類を「テキスト」と「URL」に設定し、保存アクションの「テキストまたはリンク」に「ショートカットの入力」を指定します。入力候補が見えない場合は、キーボード上の候補を横にスクロールしてください。
4. Safariのページや他のアプリで選択したテキストの共有シートを開き、「ClipKitに保存」を実行します。保存した内容はClipKitの履歴で確認できます。

### iPhoneの背面タップでコピーした内容を保存

1. 「ショートカット」アプリで新規ショートカットを作り、「クリップボードを取得」→ ClipKitの「ClipKitに保存」の順に追加します。
2. 「ClipKitに保存」の「テキストまたはリンク」に、直前のアクションの出力「クリップボード」を指定します。
3. iPhoneの「設定」→「アクセシビリティ」→「タッチ」→「背面タップ」→「ダブルタップ」で、作成したショートカットを選びます。
4. 別のアプリでテキストやWebリンクをコピーし、iPhoneの背面を2回タップすると、ClipKitの履歴に保存できます。

クリップボードへのアクセス時はiOSが貼り付け確認を表示する場合があります。共有に対応するアプリでは、上記の共有シートを使うとクリップボードを経由せずに保存できます。

## 🔧 開発環境のセットアップ

1. リポジトリをクローン
```bash
git clone https://github.com/yourusername/copyPaste.git
cd copyPaste
```

2. Xcodeでプロジェクトを開く
```bash
open copyPaste.xcodeproj
```

3. 依存関係の解決
   - Xcodeが自動的にSwift Package Managerの依存関係を解決します
   - 主な依存関係：
     - [The Composable Architecture](https://github.com/pointfreeco/swift-composable-architecture)

4. Firebase設定ファイルの配置
   - `GoogleService-Info.plist` はセキュリティ上の理由でgit管理から除外されています
   - [Firebase Console](https://console.firebase.google.com/) でプロジェクトを選択し、iOSアプリの設定から `GoogleService-Info.plist` をダウンロードしてください
   - ダウンロードしたファイルを `ios/copyPaste/GoogleService-Info.plist` に配置してください

5. 実機で実行
   - PiP機能はシミュレーターでは動作しません
   - 実機で実行してください

## 🏗️ プロジェクト構成

```
copyPaste/
├── copyPasteApp.swift          # アプリエントリーポイント
├── ContentView.swift           # メインビュー
├── Features/
│   ├── ClipboardHistory/      # クリップボード履歴機能
│   │   ├── ClipboardHistoryFeature.swift  # TCA Reducer
│   │   ├── ClipboardHistoryView.swift     # UI
│   │   ├── ClipboardItem.swift            # データモデル
│   │   ├── ClipboardItemRow.swift         # リスト行コンポーネント
│   │   └── ImagePreviewView.swift         # 画像プレビュー
│   ├── VideoPlayerView.swift  # PiP用ビデオプレイヤー
│   └── PiPManager.swift        # PiP管理（レガシー、使用していない）
├── Resources/
│   └── transparent_with_audio.mp4  # PiP用ビデオファイル
└── Info.plist                  # アプリ設定
```

## 🎯 技術的な特徴

### PiPによるバックグラウンド監視

iOS 16以降、バックグラウンドでのクリップボードアクセスは厳しく制限されています。このアプリは`AVPlayerViewController`を使用してPiPモードに入ることで、アプリを「準アクティブ」状態に保ち、クリップボードへのアクセスを可能にしています。

**実装の要点:**
- AVPlayerViewControllerのPiPサポートを活用
- 音声付き透明ビデオの継続再生
- PiP状態のデリゲート監視
- AVAudioSessionの適切な設定

### TCAアーキテクチャ

The Composable Architectureを使用することで：
- 状態管理の一元化
- 副作用（Effect）の明確な分離
- テストしやすいコード
- 予測可能な状態遷移

## 📝 ドキュメント

- [使い方ガイド](docs/HELP.md)
- [Issue: クリップボード履歴管理](docs/issues/001-clipboard-history.md)
- [Issue: バックグラウンド監視](docs/issues/002-background-monitoring.md)
- [Issue: 画像・ファイルサポート](docs/issues/006-image-support.md)

## 🤝 コントリビューション

プルリクエストを歓迎します！大きな変更の場合は、まずIssueを開いて変更内容を議論してください。

## 📄 ライセンス

MIT License

## 🙏 謝辞

- [Yoink](https://apps.apple.com/jp/app/yoink-improved-drag-and-drop/id1260915283) - インスピレーション元
- [The Composable Architecture](https://github.com/pointfreeco/swift-composable-architecture) - アーキテクチャフレームワーク

## 📞 サポート

問題が発生した場合は、[Issues](https://github.com/yourusername/copyPaste/issues)で報告してください。
