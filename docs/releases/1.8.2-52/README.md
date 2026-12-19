# ClipKit iOS 1.8.2（52）

2026-12-19の作業開始時、日本ストアの公開版は1.8.1（51）。App Store Connectでも1.8.1はREADY_FOR_SALE、最新アップロードは51だった。

## ソースと検証

コピー取り込み修正は `31aee9a7cbef6927c0b4881a376cf5c18248b3f1`。このコミットの[通常CI](https://github.com/entaku0818/copyPaste/actions/runs/50203244545)と[iOS CI](https://github.com/entaku0818/copyPaste/actions/runs/50203244447)はいずれも成功。リリースコミット `e8f55e4` は版番号、ビルド番号、リリースノートのみを更新。git archiveで展開し、本番設定とFirebase設定を追加してビルドした。作業ツリーに残っていた変更は含まない。

[修正検証の記録](../../bugfixes/2026-12-18-clipboard-import/README.md)ではiOS 27 Simulatorで回帰14件・UI起動1件・Debug buildが成功。前回のローカル全体テストは途中停止。報告端末のiOS 26.6.2では未確認。

## 審査提出

署名付きRelease archive・App Store用IPA exportに成功。アーカイブの署名を検証し、IPAの本体・キーボード・ウィジェットがすべて1.8.2（52）であることを確認した。fastlaneでアップロードし、Apple側のビルド処理はVALID。日本語の更新内容と他言語向けの英語更新内容を登録し、2026-12-19 17:09 JSTにfastlane deliverで審査提出した。

提出後、ASC APIで対象バージョンがWAITING_FOR_REVIEW、選択ビルド52、公開設定AFTER_APPROVALであることを確認。Chrome拡張の接続ホストが利用できなかったため、Chrome本体で配信画面の「1.8.2 審査待ち」を目視確認した。[提出画面のスクリーンショット](asc-waiting-for-review.png)

残件はAppleの審査と承認後のストア反映、報告端末での修正確認。リリースコミットの[通常CI](https://github.com/entaku0818/copyPaste/actions/runs/50462063013)は成功、[iOS CI](https://github.com/entaku0818/copyPaste/actions/runs/50462062971)は提出時点で実行中。
