# 再制作手順

## 収録

- Xcode と iOS 27.0 Simulator、ffmpeg / ffprobe、Python Pillowを使用。
- 共有端末を停止せず、専用 iPhone 17 Pro Simulator を作る。
- App ID: `com.entaku.clipkit`。日本語、ダークモード、9:41、Wi-Fi、バッテリー100%。
- `ClipKitUITests.testAppPreviewCapture` は本番画面をXCTestから操作する収録ドライバー。製品コードへの変更や模擬画面はない。
- 空の専用端末で1回だけ実行する。再実行は専用端末のClipKitだけを再インストールしてデータを空にする。個人端末では実行しない。

```sh
xcrun simctl create ClipKit-AppPreview-20261203 com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro com.apple.CoreSimulator.SimRuntime.iOS-27-0
# 出力されたUDIDを指定
xcrun simctl boot "$PREVIEW_UDID"
xcrun simctl bootstatus "$PREVIEW_UDID"
xcrun simctl status_bar "$PREVIEW_UDID" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 --batteryState charged --batteryLevel 100
xcodebuild -project ios/copyPaste.xcodeproj -scheme ClipKit -configuration Debug -destination "platform=iOS Simulator,id=$PREVIEW_UDID" -derivedDataPath build/app-preview build-for-testing CODE_SIGNING_ALLOWED=NO
xcrun simctl io "$PREVIEW_UDID" recordVideo --codec=h264 build/app-preview-artifacts/raw.mov
# 別プロセスで実行。録画はテストの前から開始し、完了後にSIGINTで終了。
xcodebuild -project ios/copyPaste.xcodeproj -scheme ClipKit -destination "platform=iOS Simulator,id=$PREVIEW_UDID" -derivedDataPath build/app-preview test-without-building -only-testing:ClipKitUITests/ClipKitUITests/testAppPreviewCapture -parallel-testing-enabled NO
```

ビルド済み設定を直接指定する場合は `xcodebuild test-without-building -xctestrun build/app-preview/Build/Products/ClipKit_ClipKit_iphonesimulator27.1-arm64.xctestrun -destination "platform=iOS Simulator,id=$PREVIEW_UDID" -only-testing:ClipKitUITests/ClipKitUITests/testAppPreviewCapture -parallel-testing-enabled NO` を利用できる。

## 編集・検証

録画から一覧・追加・保存・再表示の連続した実操作を選択。待ち時間と入力の間だけを短縮し、機能の挙動を変えない。元画面を886×1920いっぱいにscaleし、外側のpadは追加しない。字幕は透明PNGで画面内の空白（y=1110〜1210、文字中心y=1160）へオーバーレイする。

成果物は生成アセットをGitに置かない既存方針に合わせて `build/app-preview-artifacts/` に保存し、手順・検証記録のみをGitで管理する。ハブレビュー前に動画をこのパスから回収すること。`build/` はGit対象外のため別マシンへのcloneでは復元されない。

最終確認: 全編デコード、ffprobe、先頭・中間・末尾と各場面の抽出画像、全編の目視再生。ASCへのアップロードと受入処理は別作業。

編集コマンド: `python3 docs/app-preview/render.py docs/app-preview/timeline.json`。元録画を `build/app-preview-artifacts/raw.mov` に置く。今回の録画はVFRで長い静止区間があるため、スクリプトはfps正規化後にtrimする。入力側の高速seekに置き換えると静止区間が飛び、場面選択が崩れる。

音声はmacOSの `aac_at` 固定256kbpsで無音をエンコード。制限環境ではAudioToolboxへのアクセス許可が必要。映像には製品音声の機能がないため、ナレーションや音楽は付けていない。

```sh
ffprobe -v error -show_streams -show_format -of json build/app-preview-artifacts/ClipKit-AppPreview-ja.mp4
ffmpeg -v error -i build/app-preview-artifacts/ClipKit-AppPreview-ja.mp4 -f null -
```

`timeline.json` は今回のraw.mov専用。再収録時は時間位置を抽出画像で確認して更新する。ポスターは最終動画の19秒時点。
