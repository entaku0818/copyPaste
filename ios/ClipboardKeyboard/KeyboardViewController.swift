//
//  KeyboardViewController.swift
//  ClipboardKeyboard
//
//  Created by 遠藤拓弥 on 2026/01/27.
//

import UIKit

/// クリップボード履歴を表示するカスタムキーボード
class KeyboardViewController: UIInputViewController {

    // MARK: - UI Parts

    private let contentView = UIView()
    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private let controlBar = UIView()
    private let nextKeyboardButton = UIButton(type: .system)
    private let modeSegmentedControl = UISegmentedControl(items: [
        String(localized: "keyboard.tab.history", defaultValue: "履歴"),
        String(localized: "keyboard.tab.snippets", defaultValue: "定型文"),
        String(localized: "keyboard.tab.related", defaultValue: "Related"),
    ])

    // MARK: - State

    /// 表示モード（履歴 / 定型文）
    private enum DisplayMode {
        case history
        case snippets
        case related
    }

    private var displayMode: DisplayMode = .history
    private enum HistoryLoadState {
        case loading
        case loaded
        case failed
    }
    private var historyLoadState: HistoryLoadState = .loading
    private var historyLoadGeneration = UUID()
    private var clipboardItems: [ClipboardItem] = []
    private var snippets: [Snippet] = []
    private var isProUser = false
    private lazy var featureMeasurement = KeyboardFeatureMeasurementSession { [weak self] event in
        guard let self else { return .unavailable }
        return KeyboardUsageCounter.shared.enqueue(event, source: .keyboard, hasFullAccess: self.hasFullAccess)
    }
    private var lastFeatureQueueStatus: String { featureMeasurement.lastQueueStatus?.rawValue ?? "not_requested" }
#if DEBUG
    private weak var contextDiagnosticLabel: UILabel?
#endif


    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        KeyboardLogger.log(.launch, "KeyboardViewController.viewDidLoad - Extension起動成功")

        updatePrimaryLanguage()

        checkProStatus()
        setupUI()
        loadClipboardHistory()
        loadSnippets()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updatePrimaryLanguage()
        checkProStatus()
        if displayMode == .related { beginRelatedMeasurementActivation() }
        loadClipboardHistory()
        loadSnippets()
        refreshCards()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        if displayMode == .related { refreshCards() }
    }

    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        if displayMode == .related { refreshCards() }
    }

    /// The extension serves users in many languages, so report the host text
    /// field's active input language instead of a Japanese-only plist value.
    private func updatePrimaryLanguage() {
        primaryLanguage = textDocumentProxy.documentInputMode?.primaryLanguage
            ?? Locale.preferredLanguages.first
    }

    // MARK: - Pro Status

    private func checkProStatus() {
        isProUser = SharedConstants.sharedDefaults?.bool(forKey: SharedConstants.proStatusKey) ?? false
        KeyboardLogger.log(.proCheck, "isProUser=\(isProUser)")
    }

    // MARK: - UI Setup

    private func setupUI() {
        view.backgroundColor = UIColor.systemBackground

        setupControlBar()
        setupContentArea()
    }

    private func setupControlBar() {
        controlBar.backgroundColor = UIColor.systemBackground
        controlBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(controlBar)

        NSLayoutConstraint.activate([
            controlBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            controlBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            controlBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            controlBar.heightAnchor.constraint(equalToConstant: 44),
        ])

        // 履歴/定型文の切り替え
        modeSegmentedControl.accessibilityIdentifier = "keyboard.mode"
        modeSegmentedControl.selectedSegmentIndex = 0
        modeSegmentedControl.selectedSegmentTintColor = .systemBackground
        modeSegmentedControl.setTitleTextAttributes([.foregroundColor: KeyboardColor.indigo], for: .selected)
        modeSegmentedControl.addTarget(self, action: #selector(modeChanged(_:)), for: .valueChanged)
        modeSegmentedControl.translatesAutoresizingMaskIntoConstraints = false
        controlBar.addSubview(modeSegmentedControl)

        NSLayoutConstraint.activate([
            modeSegmentedControl.leadingAnchor.constraint(equalTo: controlBar.leadingAnchor, constant: 16),
            modeSegmentedControl.centerYAnchor.constraint(equalTo: controlBar.centerYAnchor),
            modeSegmentedControl.heightAnchor.constraint(equalToConstant: 32),
        ])

        // 地球儀ボタンは複数キーボードがある時のみ表示
        if needsInputModeSwitchKey {
            nextKeyboardButton.setImage(UIImage(systemName: "globe"), for: .normal)
            nextKeyboardButton.tintColor = .label
            nextKeyboardButton.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
            nextKeyboardButton.translatesAutoresizingMaskIntoConstraints = false
            controlBar.addSubview(nextKeyboardButton)

            NSLayoutConstraint.activate([
                nextKeyboardButton.trailingAnchor.constraint(equalTo: controlBar.trailingAnchor, constant: -16),
                nextKeyboardButton.centerYAnchor.constraint(equalTo: controlBar.centerYAnchor),
                nextKeyboardButton.widthAnchor.constraint(equalToConstant: 44),
                nextKeyboardButton.heightAnchor.constraint(equalToConstant: 44),
            ])
        }
    }

    private func setupContentArea() {
        setupHistoryView()
    }

    // MARK: - 履歴ビュー

    private func setupHistoryView() {
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.delaysContentTouches = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.backgroundColor = UIColor.secondarySystemBackground
        view.addSubview(scrollView)

        stackView.axis = .horizontal
        stackView.spacing = 12
        stackView.alignment = .center
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: controlBar.topAnchor),
            scrollView.heightAnchor.constraint(equalToConstant: 100),

            stackView.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 10),
            stackView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -10),
            stackView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 12),
            stackView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -12),
            stackView.heightAnchor.constraint(equalTo: scrollView.heightAnchor, constant: -20),
        ])

        // ロード中プレースホルダー
        let loadingIndicator = UIActivityIndicatorView(style: .medium)
        loadingIndicator.startAnimating()
        stackView.addArrangedSubview(loadingIndicator)
    }

    @objc private func modeChanged(_ sender: UISegmentedControl) {
        switch sender.selectedSegmentIndex {
        case 1: displayMode = .snippets
        case 2: displayMode = .related
        default: displayMode = .history
        }
        if displayMode == .related { beginRelatedMeasurementActivation() }
        if displayMode != .snippets { loadClipboardHistory() }
        else { refreshCards() }
    }

    /// 無料版は直近3件＋アップグレードカード、Proは10件表示
    private var maxVisibleItems: Int { isProUser ? 10 : 3 }

    /// 無料版の定型文は3件まで表示（登録上限も3件。Pro解約で超過した分はPro再開で表示）
    private var maxVisibleSnippets: Int { isProUser ? Int.max : 3 }

    /// 現在の表示モードに応じてカード列を作り直す
    private func refreshCards() {
        // 既存のカードを削除
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
#if DEBUG
        addContextDiagnostic()
#endif

        switch displayMode {
        case .history:
            refreshHistoryCards()
        case .snippets:
            refreshSnippetCards()
        case .related:
            refreshRelatedCards()
        }
    }

#if DEBUG
    private func addContextDiagnostic() {
        let label = UILabel()
        let proxy = textDocumentProxy
        let before = proxy.documentContextBeforeInput.map { String($0.count) } ?? "nil"
        let after = proxy.documentContextAfterInput.map { String($0.count) } ?? "nil"
        let selected = proxy.selectedText.map { String($0.count) } ?? "nil"
        label.text = "before=\(before) after=\(after) selected=\(selected) fullAccess=\(hasFullAccess) queue=\(lastFeatureQueueStatus)"
        contextDiagnosticLabel = label
        label.accessibilityIdentifier = "keyboard.contextDiagnostic"
        label.font = .monospacedSystemFont(ofSize: 10, weight: .regular)
        label.numberOfLines = 0
        label.widthAnchor.constraint(equalToConstant: 130).isActive = true
        stackView.addArrangedSubview(label)
    }
#endif

    private func refreshHistoryCards() {
        guard showHistoryLoadStateIfNeeded() == false else { return }
        if clipboardItems.isEmpty {
            let label = UILabel()
            label.text = String(localized: "keyboard.history.empty")
            label.textColor = .secondaryLabel
            label.font = .systemFont(ofSize: 14)
            stackView.addArrangedSubview(label)
        } else {
            for item in clipboardItems.prefix(maxVisibleItems) {
                let card = makeHistoryCard(item)
                stackView.addArrangedSubview(card)
            }
        }

        if !isProUser && clipboardItems.count > maxVisibleItems {
            stackView.addArrangedSubview(makeUpgradeCard())
        }
    }

    // MARK: - Input-related URL / image suggestions

    private func refreshRelatedCards() {
        guard showHistoryLoadStateIfNeeded() == false else { return }
        // Read only the selection or nearby preceding fragment supplied by the host.
        // Do not persist, log or transmit any proxy text. No full-document access is assumed.
        let selected = textDocumentProxy.selectedText
        let context = selected?.isEmpty == false ? selected : textDocumentProxy.documentContextBeforeInput
        guard let context, !context.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            measureRelatedResult(count: 0, outcome: .noContext)
            showRelatedMessage(String(localized: "keyboard.related.noContext", defaultValue: "Input context is unavailable. Enter or select a word, then open Related."))
            return
        }
        do {
            let catalog = try ContentCatalogStore().load()
            let matches = catalog.relatedItems(context: context, items: clipboardItems, limit: maxVisibleItems)
            measureRelatedResult(count: matches.count, outcome: .success)
            guard !matches.isEmpty else {
                showRelatedMessage(String(localized: "keyboard.related.empty", defaultValue: "No related URLs or images. Edit categories and keywords in ClipKit."))
                return
            }
            matches.forEach { stackView.addArrangedSubview(makeHistoryCard($0)) }
        } catch {
            measureRelatedResult(count: 0, outcome: .loadFailed)
            showRelatedMessage(String(localized: "keyboard.related.loadFailed", defaultValue: "Could not load categories. Open ClipKit to check them."))
        }
    }

    private func showRelatedMessage(_ message: String) {
        let label = UILabel()
        label.accessibilityIdentifier = "keyboard.message"
        label.text = message
        label.textColor = .secondaryLabel
        label.font = .preferredFont(forTextStyle: .caption1)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        label.widthAnchor.constraint(equalToConstant: 240).isActive = true
        stackView.addArrangedSubview(label)
    }

    // MARK: - 定型文ビュー

    private func refreshSnippetCards() {
        if snippets.isEmpty {
            let label = UILabel()
            label.text = String(localized: "keyboard.snippets.empty")
            label.textColor = .secondaryLabel
            label.font = .systemFont(ofSize: 14)
            stackView.addArrangedSubview(label)
            return
        }

        for snippet in snippets.prefix(maxVisibleSnippets) {
            stackView.addArrangedSubview(makeSnippetCard(snippet))
        }

        if !isProUser && snippets.count > maxVisibleSnippets {
            stackView.addArrangedSubview(makeUpgradeCard(message: String(localized: "keyboard.upgrade.unlimited")))
        }
    }

    private func makeSnippetCard(_ snippet: Snippet) -> UIView {
        let card = UIButton(type: .system)
        card.backgroundColor = UIColor.systemBackground
        card.layer.cornerRadius = 8
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.1
        card.layer.shadowRadius = 2
        card.layer.shadowOffset = CGSize(width: 0, height: 1)
        card.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            card.widthAnchor.constraint(equalToConstant: 120),
            card.heightAnchor.constraint(equalToConstant: 80),
        ])

        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 4
        vStack.alignment = .leading
        vStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vStack)
        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            vStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 8),
            vStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
        ])

        let titleLabel = UILabel()
        titleLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.text = snippet.displayTitle

        let contentLabel = UILabel()
        contentLabel.font = .systemFont(ofSize: 11)
        contentLabel.textColor = .secondaryLabel
        contentLabel.numberOfLines = 2
        contentLabel.lineBreakMode = .byTruncatingTail
        contentLabel.text = snippet.content

        vStack.addArrangedSubview(titleLabel)
        vStack.addArrangedSubview(contentLabel)

        // サブビューのタッチをボタンに透過させる
        vStack.isUserInteractionEnabled = false
        titleLabel.isUserInteractionEnabled = false
        contentLabel.isUserInteractionEnabled = false

        card.addTarget(self, action: #selector(cardTouchDown(_:)), for: .touchDown)
        card.addTarget(self, action: #selector(snippetCardTapped(_:)), for: .touchUpInside)
        card.addTarget(self, action: #selector(cardCancelled(_:)), for: [.touchUpOutside, .touchCancel])
        card.accessibilityIdentifier = snippet.id.uuidString
        return card
    }

    @objc private func snippetCardTapped(_ sender: UIButton) {
        hideCardLoading(sender)
        setAllCardsEnabled(true)
        guard let idStr = sender.accessibilityIdentifier,
              let uuid = UUID(uuidString: idStr),
              let snippet = snippets.first(where: { $0.id == uuid }) else { return }
        // {日付} {時刻} 等のプレースホルダを貼り付け時点の値に展開する
        textDocumentProxy.insertText(SnippetVariableExpander.expand(snippet.content))
        // スニペットのタイトルもユーザーが入力した内容なのでログに残さない（issue #69）
        KeyboardLogger.log(.paste, "snippet")
        KeyboardUsageCounter.shared.recordInsertRequested(hasFullAccess: hasFullAccess)
    }

    private func makeHistoryCard(_ item: ClipboardItem) -> UIView {
        let card = UIButton(type: .system)
        card.backgroundColor = UIColor.systemBackground
        card.layer.cornerRadius = 8
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.1
        card.layer.shadowRadius = 2
        card.layer.shadowOffset = CGSize(width: 0, height: 1)
        card.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            card.widthAnchor.constraint(equalToConstant: 120),
            card.heightAnchor.constraint(equalToConstant: 80),
        ])

        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 4
        vStack.alignment = .leading
        vStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vStack)
        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            vStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 8),
            vStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
        ])

        let iconImageView = UIImageView()
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconImageView.widthAnchor.constraint(equalToConstant: 16),
            iconImageView.heightAnchor.constraint(equalToConstant: 16),
        ])

        let textLabel = UILabel()
        textLabel.font = .systemFont(ofSize: 11)
        textLabel.textColor = .label
        textLabel.numberOfLines = 2
        textLabel.lineBreakMode = .byTruncatingTail

        switch item.type {
        case .text:
            iconImageView.image = UIImage(systemName: "doc.text")
            iconImageView.tintColor = KeyboardColor.indigo
            textLabel.text = item.textContent ?? ""
        case .url:
            iconImageView.image = UIImage(systemName: "link")
            iconImageView.tintColor = KeyboardColor.badgeBlueFg
            textLabel.text = item.url?.host ?? item.url?.absoluteString ?? ""
        case .image:
            iconImageView.image = UIImage(systemName: "photo")
            iconImageView.tintColor = KeyboardColor.badgeAmberFg
            textLabel.text = String(localized: "keyboard.image.copy", defaultValue: "Copy image")
            card.accessibilityHint = String(localized: "keyboard.image.hint", defaultValue: "After copying, use Paste in an app that supports images.")
            if let thumbnail = item.thumbnail { iconImageView.image = thumbnail }
        case .file:
            iconImageView.image = UIImage(systemName: "doc")
            iconImageView.tintColor = .secondaryLabel
            textLabel.text = item.fileName ?? String(localized: "item.file")
        }

        vStack.addArrangedSubview(iconImageView)
        vStack.addArrangedSubview(textLabel)

        // サブビューのタッチをボタンに透過させる
        vStack.isUserInteractionEnabled = false
        iconImageView.isUserInteractionEnabled = false
        textLabel.isUserInteractionEnabled = false

        card.addTarget(self, action: #selector(cardTouchDown(_:)), for: .touchDown)
        card.addTarget(self, action: #selector(cardTapped(_:)), for: .touchUpInside)
        card.addTarget(self, action: #selector(cardCancelled(_:)), for: [.touchUpOutside, .touchCancel])
        card.accessibilityIdentifier = item.id.uuidString

        // 長押しで「変換して貼付け」メニュー（テキスト・URLのみ）
        if let menu = makeTransformMenu(for: item) {
            card.menu = menu
        }
        return card
    }

    private func makeTransformMenu(for item: ClipboardItem) -> UIMenu? {
        let sourceText: String?
        switch item.type {
        case .text: sourceText = item.textContent
        case .url: sourceText = item.url?.absoluteString
        case .image, .file: sourceText = nil
        }
        guard let sourceText, !sourceText.isEmpty else { return nil }

        let actions = TextTransform.allCases.map { transform in
            // Pro限定の変換は無料では王冠を付け、選ぶとアプリのペイウォールへ（issue #117）。
            // 以前はアプリ内では Pro 限定なのに、キーボードの長押しからは無料で使えていた
            if transform.requiresPro && !isProUser {
                return UIAction(
                    title: transform.displayName,
                    subtitle: String(localized: "keyboard.transform.proOnly", defaultValue: "Pro限定・タップでアップグレード"),
                    image: UIImage(systemName: "crown.fill")?.withTintColor(KeyboardColor.crown, renderingMode: .alwaysOriginal)
                ) { [weak self] _ in
                    KeyboardLogger.log(.paste, "transform_locked(\(transform.rawValue))")
                    self?.openContainingApp(Self.upgradeURL(source: "keyboard_transform"))
                }
            }
            return UIAction(
                title: transform.displayName,
                image: UIImage(systemName: transform.systemImageName)
            ) { [weak self] _ in
                guard let self else { return }
                if self.displayMode == .related && item.type == .url {
                    self.measureFeature(.relatedURL(action: .selected, outcome: .requested))
                }
                self.textDocumentProxy.insertText(transform.apply(to: sourceText))
                KeyboardUsageCounter.shared.recordAction(hasFullAccess: self.hasFullAccess)
                if self.displayMode == .related && item.type == .url {
                    self.measureFeature(.relatedURL(action: .insertRequested, outcome: .requested))
                }
                KeyboardLogger.log(.paste, "transform(\(transform.rawValue))")
            }
        }
        return UIMenu(
            title: String(localized: "transform.menu.paste", defaultValue: "変換して貼付け"),
            children: actions
        )
    }

    private var isPasting = false

    // タッチ開始: ローディング表示 + 他カード無効化
    @objc private func cardTouchDown(_ sender: UIButton) {
        guard !isPasting else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        setAllCardsEnabled(false)
        showCardLoading(sender)
    }

    // 指を離した: 貼り付け実行
    @objc private func cardTapped(_ sender: UIButton) {
        hideCardLoading(sender)
        setAllCardsEnabled(true)
        guard let idStr = sender.accessibilityIdentifier,
              let uuid = UUID(uuidString: idStr),
              let item = clipboardItems.first(where: { $0.id == uuid }) else { return }
        if displayMode == .related && item.type == .url {
            measureFeature(.relatedURL(action: .selected, outcome: .requested))
        }
        insertItem(item)
        KeyboardLogger.log(.paste, "\(item.type)")
    }

    // キャンセル: ローディング解除 + 有効化
    @objc private func cardCancelled(_ sender: UIButton) {
        hideCardLoading(sender)
        setAllCardsEnabled(true)
    }

    private func setAllCardsEnabled(_ enabled: Bool) {
        isPasting = !enabled
        stackView.arrangedSubviews.forEach { $0.isUserInteractionEnabled = enabled }
    }

    private func showCardLoading(_ button: UIButton) {
        button.backgroundColor = KeyboardColor.indigo.withAlphaComponent(0.15)
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.tag = 9999
        spinner.startAnimating()
        spinner.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: button.centerYAnchor),
        ])
    }

    private func hideCardLoading(_ button: UIButton) {
        button.backgroundColor = UIColor.systemBackground
        button.viewWithTag(9999)?.removeFromSuperview()
    }

    // MARK: - Free: アップグレードカード

    /// 無料版のカード列末尾に表示する「もっと見る」カード
    private func makeUpgradeCard(message: String = String(localized: "keyboard.upgrade.tenItems")) -> UIView {
        let card = UIButton(type: .system)
        card.backgroundColor = UIColor.systemBackground
        card.layer.cornerRadius = 8
        card.layer.borderWidth = 1
        card.layer.borderColor = KeyboardColor.crown.cgColor
        card.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            card.widthAnchor.constraint(equalToConstant: 120),
            card.heightAnchor.constraint(equalToConstant: 80),
        ])

        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 4
        vStack.alignment = .center
        vStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vStack)
        NSLayoutConstraint.activate([
            vStack.centerXAnchor.constraint(equalTo: card.centerXAnchor),
            vStack.centerYAnchor.constraint(equalTo: card.centerYAnchor),
        ])

        let crownImageView = UIImageView(image: UIImage(systemName: "crown.fill"))
        crownImageView.tintColor = KeyboardColor.crown
        crownImageView.contentMode = .scaleAspectFit
        crownImageView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            crownImageView.widthAnchor.constraint(equalToConstant: 20),
            crownImageView.heightAnchor.constraint(equalToConstant: 20),
        ])

        let textLabel = UILabel()
        textLabel.text = message
        textLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        textLabel.textColor = .label
        textLabel.textAlignment = .center
        textLabel.numberOfLines = 2

        vStack.addArrangedSubview(crownImageView)
        vStack.addArrangedSubview(textLabel)

        vStack.isUserInteractionEnabled = false
        crownImageView.isUserInteractionEnabled = false
        textLabel.isUserInteractionEnabled = false

        card.addTarget(self, action: #selector(upgradeButtonTapped), for: .touchUpInside)
        return card
    }

    @objc private func upgradeButtonTapped() {
        openContainingApp(Self.upgradeURL(source: "keyboard"))
    }

    /// アプリのペイウォールを開くURL。source はアプリ側の PaywallSource の rawValue
    static func upgradeURL(source: String) -> URL {
        URL(string: "clipkit://subscription?source=\(source)")!
    }

    /// キーボード拡張から本体アプリを開く（issue #117）。
    ///
    /// 拡張からは UIApplication.shared を使えないので、レスポンダーチェーンを辿って
    /// UIApplication を見つける。以前は `openURL:`（単引数・iOS 10で非推奨）を
    /// perform していたが、iOS 18 からこれは何もせず false を返すようになり
    /// アップグレードカードを押しても何も起きなかった。`open(_:options:completionHandler:)` を使う。
    private func openContainingApp(_ url: URL) {
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url, options: [:]) { success in
                    KeyboardLogger.log(.launch, "openContainingApp success=\(success)")
                }
                return
            }
            responder = current.next
        }
        KeyboardLogger.log(.error, "openContainingApp: UIApplication not found in responder chain")
    }

    // MARK: - Opt-in, content-free feature measurement

    private func beginRelatedMeasurementActivation() {
        featureMeasurement.activate()
        updateMeasurementDiagnostic()
    }

    private func measureRelatedResult(count: Int, outcome: FeatureMeasurementEvent.Outcome) {
        featureMeasurement.results(count: count, outcome: outcome)
        updateMeasurementDiagnostic()
    }

    private func measureFeature(_ event: FeatureMeasurementEvent) {
        featureMeasurement.action(event)
        updateMeasurementDiagnostic()
    }

    private func updateMeasurementDiagnostic() {
#if DEBUG
        if let label = contextDiagnosticLabel {
            let prefix = label.text?.components(separatedBy: " queue=").first ?? ""
            label.text = prefix + " queue=" + lastFeatureQueueStatus
        }
#endif
    }

    // MARK: - Clipboard History Load

    private func loadClipboardHistory() {
        let generation = UUID()
        historyLoadGeneration = generation
        historyLoadState = .loading
        if displayMode != .snippets { refreshCards() }
        Task {
            do {
#if DEBUG && targetEnvironment(simulator)
                if ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("ClipKit-Growth") == true,
                   SharedConstants.sharedDefaults?.bool(forKey: "keyboardVerification.forceHistoryFailure") == true {
                    throw CocoaError(.fileReadUnknown)
                }
#endif
                // A missing App Group must not silently open an empty private store.
                guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedConstants.appGroupID) != nil else {
                    throw CocoaError(.fileReadNoPermission)
                }
                let items = try await ClipboardStorageManager.shared.load()
                await MainActor.run {
                    guard self.historyLoadGeneration == generation else { return }
                    self.clipboardItems = items
                    self.historyLoadState = .loaded
                    if self.displayMode != .snippets {
                        self.refreshCards()
                    }
                }
            } catch {
                await MainActor.run {
                    guard self.historyLoadGeneration == generation else { return }
                    self.clipboardItems = []
                    self.historyLoadState = .failed
                    self.measureFeature(.historyLoadFailed)
                    if self.displayMode == .related { self.measureRelatedResult(count: 0, outcome: .loadFailed) }
                    KeyboardLogger.log(.error, "履歴読込失敗: \(error.localizedDescription)")
                    if self.displayMode != .snippets { self.refreshCards() }
                }
            }
        }
    }

    /// Keep load failure distinct from an empty history or a valid query with no match.
    private func showHistoryLoadStateIfNeeded() -> Bool {
        switch historyLoadState {
        case .loaded:
            return false
        case .loading:
            showRelatedMessage(String(localized: "keyboard.history.loading", defaultValue: "Loading history…"))
        case .failed:
            showRelatedMessage(String(localized: "keyboard.history.loadFailed", defaultValue: "Could not load history. Check ClipKit and Full Access settings, then select History or Related again."))
        }
        return true
    }

    private func loadSnippets() {
        Task {
            do {
                let snippets = try await SnippetStorageManager.shared.load()
                await MainActor.run {
                    self.snippets = snippets
                    if self.displayMode == .snippets {
                        self.refreshCards()
                    }
                }
            } catch {
                KeyboardLogger.log(.error, "定型文読込失敗: \(error.localizedDescription)")
            }
        }
    }

    private func showImageCopyNotice(_ message: String) {
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
#if DEBUG
        addContextDiagnostic()
#endif
        showRelatedMessage(message)
        UIAccessibility.post(notification: .announcement, argument: message)
    }

    // MARK: - Insert

    private func insertItem(_ item: ClipboardItem) {
        switch item.type {
        // クリップボードの中身そのものはログに残さない（issue #69）。
        // KeyboardLoggerはApp GroupのUserDefaults（ディスク上のplist）へ
        // 平文で最大200件永続化されるため、パスワードや2FAコードが
        // バックアップやフォレンジックで読める状態になっていた。
        // 診断に必要な「種別」と「長さ」だけを残す。
        case .text:
            if let text = item.textContent {
                KeyboardLogger.log(.paste, "text(\(text.count)chars)")
                textDocumentProxy.insertText(text)
                KeyboardUsageCounter.shared.recordAction(hasFullAccess: hasFullAccess)
            }
        case .url:
            if let url = item.url {
                KeyboardLogger.log(.paste, "url")
                textDocumentProxy.insertText(url.absoluteString)
                KeyboardUsageCounter.shared.recordAction(hasFullAccess: hasFullAccess)
                if displayMode == .related {
                    // insertText returns void. This measures the request only,
                    // never a successful insertion observed in the host.
                    measureFeature(.relatedURL(action: .insertRequested, outcome: .requested))
                }
            }
        case .image:
            // UITextDocumentProxy has no image insertion API. Copy only, then let
            // the user invoke Paste in a host that supports image attachments.
            guard hasFullAccess else {
                if displayMode == .related { measureFeature(.relatedImage(.denied)) }
                showImageCopyNotice(String(localized: "keyboard.image.fullAccess", defaultValue: "Allow Full Access in Settings to copy images."))
                return
            }
            guard let source = item.imageData else {
                if displayMode == .related { measureFeature(.relatedImage(.readFailed)) }
                showImageCopyNotice(String(localized: "keyboard.image.unavailable", defaultValue: "Could not read this image. Open ClipKit to check it."))
                return
            }
            guard let data = UIImage(data: source)?.pngData() else {
                if displayMode == .related { measureFeature(.relatedImage(.invalid)) }
                showImageCopyNotice(String(localized: "keyboard.image.unavailable", defaultValue: "Could not read this image. Open ClipKit to check it."))
                return
            }
            UIPasteboard.general.setItems([["public.png": data]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(300)])
            guard UIPasteboard.general.data(forPasteboardType: "public.png") == data else {
                if displayMode == .related { measureFeature(.relatedImage(.failure)) }
                showImageCopyNotice(String(localized: "keyboard.image.copyFailed", defaultValue: "Could not copy this image. Open ClipKit to check it."))
                return
            }
            KeyboardUsageCounter.shared.recordAction(hasFullAccess: hasFullAccess)
            // A verified pasteboard write is not an observed host paste.
            if displayMode == .related { measureFeature(.relatedImage(.success)) }
            showImageCopyNotice(String(localized: "keyboard.image.copied", defaultValue: "Image copied. Choose Paste in the destination app. Fields that do not support images cannot paste it."))
        case .file:
            if let fileName = item.fileName {
                KeyboardLogger.log(.paste, "file")
                textDocumentProxy.insertText(fileName)
                KeyboardUsageCounter.shared.recordAction(hasFullAccess: hasFullAccess)
            }
        }
    }
}
