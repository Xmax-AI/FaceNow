//
//  OnboardingLandingView.swift
//  FaceNow
//

import Factory
import Combine
import AppKit
import SnapKit
import UniformTypeIdentifiers
import XmaxSDK

/// Presents the initial camera-start experience without owning a generation session.
@MainActor
final class OnboardingLandingView: Canvas {

    /// The first-launch content supplied by the module's data boundary.
    @Injected(\.onboardingRepo) private var onboardingRepo: OnboardingRepository

    /// Starts generation with the chosen input and current appearance.
    var onStart: ((GenerationRepository.Input, GenerationReference) -> Void)?

    /// Reports a reference image that could not be imported or approved.
    var onReferenceImportError: ((String) -> Void)?

    /// Reports the current typed notice action to the home coordinator.
    var onCameraAction: ((CameraNoticeAction) -> Void)?

    /// Opens camera-permission guidance from the physical-input selector.
    var onShowCameraSetup: (() -> Void)?

    /// Opens microphone-permission guidance through the home coordinator.
    var onShowMicrophoneSetup: (() -> Void)?

    /// Shows confirmed permission or device failures above the camera canvas.
    private lazy var setupReminder: CameraStatusBannerView = {
        let view = CameraStatusBannerView()
        view.onAction = { [weak self] action in self?.onCameraAction?(action) }
        return view
    }()

    /// Positions the canvas directly after the headline when no warning is present.
    private var normalCanvasTop: Constraint?

    /// Positions the canvas after the persistent warning while preparation is blocked.
    private var warningCanvasTop: Constraint?

    /// The scroll viewport width used for responsive typography and spacing.
    var viewportWidth: CGFloat = 1360 { didSet { needsLayout = true } }

    /// The product headline displayed above the startup canvas.
    private lazy var titleLabel: NSTextField = {
        let view = makeLabel(
            onboardingRepo.headline,
            size: 32,
            weight: .medium
        )
        view.alignment = .center
        return view
    }()

    /// The startup canvas containing capture controls and the service notice.
    private lazy var checkerboard: OnboardingCheckerboardView = {
        let view = OnboardingCheckerboardView()
        return view
    }()

    /// Centers the inputs, appearance selector, and start action.
    private lazy var startControls: NSView = {
        let view = NSView()
        return view
    }()

    /// Keeps the existing aspect-ratio controls in their visual order.
    private static let resolutionOptions: [(title: String, ratio: Double)] = [
        ("16:9", 16.0 / 9),
        ("9:16", 9.0 / 16),
        ("1:1", 1),
        ("3:4", 3.0 / 4),
        ("4:3", 4.0 / 3),
    ]

    /// The SDK model whose format choices are currently displayed.
    private var displayedModel: RealtimeModel?

    /// The SDK camera format selected by each available aspect-ratio control.
    private var cameraFormats: [Int: RealtimeVideoFormat] = [:]

    /// Shared selection and upload state for the strip and its catalog dialog.
    let referenceModel = HomeReferenceViewModel()
    var onShowReferenceCatalog: (() -> Void)?
    var onReferenceImported: ((GenerationMode) -> Void)?
    private var referenceObservation: AnyCancellable?
    private var referenceImport: Task<Void, Never>?
    private var isStarting = false

    /// Only one file sheet can be active for the landing page at a time.
    private var filePanel: NSOpenPanel?

    private lazy var appearancePicker: NSView = {
        let view = NSView()
        [moreReferences, referenceList].forEach { view.addSubview($0) }
        return view
    }()

    private lazy var moreReferences: HomeReferenceMoreButton = {
        let view = HomeReferenceMoreButton()
        view.onClick = { [weak self] in self?.onShowReferenceCatalog?() }
        return view
    }()

    private lazy var referenceList: GenerationReferenceListView = {
        let view = GenerationReferenceListView(singleRow: true)
        view.onSelect = { [weak self] reference in self?.referenceModel.select(reference) }
        return view
    }()

    /// Requests capture after the coordinator validates extension readiness.
    private lazy var startButton: Button = {
        let view = Button(
            OnboardingStrings.landingStartCamera,
            icon: .camera,
            style: .primary
        )
        view.iconSize = 20
        view.iconSpacing = 10
        view.centersTitleVisually = true
        view.loadingOpacity = 0.65
        view.onClick = { [weak self] in
            guard let self, self.referenceModel.canEdit,
                let index = self.resolutionPicker.selectedIndex, let format = self.cameraFormats[index]
            else { return }
            self.onStart?(
                .camera(
                    videoFormat: format,
                    rotation: self.rotationPicker.rotation
                ),
                self.referenceModel.selected
            )
        }
        return view
    }()

    /// Opens the local video picker beside Start Camera.
    private lazy var videoFileButton: Button = {
        let view = Button(style: .plain)
        view.symbolName = "arrow.up"
        view.iconSize = 20
        view.centersSymbolVisually = true
        view.foregroundColor = Palette.videoControlText
        view.layer?.backgroundColor = Palette.videoControlSurface.cgColor
        view.layer?.borderColor = Palette.videoControlBorder.cgColor
        view.layer?.borderWidth = 1
        view.hoverBackgroundColor = Palette.videoControlHover
        view.toolTip = OnboardingStrings.landingUploadVideo
        view.setAccessibilityLabel(OnboardingStrings.landingUploadVideo)
        view.onClick = { [weak self] in self?.chooseLocalVideo() }
        return view
    }()

    /// Centers both input actions as one row above the device selectors.
    private lazy var startActions: NSStackView = {
        let view = NSStackView(views: [startButton, videoFileButton])
        view.orientation = .horizontal
        view.alignment = .centerY
        view.spacing = 10
        return view
    }()

    /// Selects the physical input beneath the primary capture action.
    private lazy var cameraPicker: HomeInputPickerView = {
        let view = HomeInputPickerView()
        view.onShowCameraSetup = { [weak self] in self?.onShowCameraSetup?() }
        return view
    }()

    /// Selects the system microphone, a named input, or disabled capture before starting.
    private lazy var microphonePicker: HomeInputPickerView = {
        let view = HomeInputPickerView(input: .microphone)
        view.onShowMicrophoneSetup = { [weak self] in self?.onShowMicrophoneSetup?() }
        return view
    }()

    /// Centers both input selectors with consistent spacing beneath the start action.
    private lazy var inputPickers: NSStackView = {
        let view = NSStackView(views: [cameraPicker, microphonePicker])
        view.orientation = .horizontal
        view.alignment = .centerY
        view.spacing = 10
        return view
    }()

    /// Selects one resolution before the camera session starts.
    private lazy var resolutionPicker: TabSwitcher = {
        let view = TabSwitcher(
            titles: Self.resolutionOptions.map { $0.title },
            style: .videoOverlay
        )
        view.horizontalPadding = 12
        return view
    }()

    private lazy var rotationPicker: HomeCameraRotationView = {
        let view = HomeCameraRotationView()
        return view
    }()

    private lazy var formatPickers: NSStackView = {
        let view = NSStackView(views: [resolutionPicker, rotationPicker])
        view.orientation = .horizontal
        view.alignment = .centerY
        view.spacing = 10
        return view
    }()

    /// The selectable service notice with independent terms and privacy links.
    private lazy var serviceNotice: NSTextView = {
        let view = NSTextView()
        view.isEditable = false
        view.isSelectable = true
        view.drawsBackground = false
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        #if OVERSEA
            let underlineStyle = NSUnderlineStyle.single.rawValue
        #else
            let underlineStyle = 0
        #endif
        view.linkTextAttributes = [
            .foregroundColor: NSColor(
                srgbRed: 0.765,
                green: 0.776,
                blue: 0.8,
                alpha: 1
            ),
            .underlineStyle: underlineStyle,
            .cursor: NSCursor.pointingHand,
        ]
        return view
    }()

    /// The open-source notice below the start canvas.
    private lazy var copyright: NSTextField = {
        let view = makeLabel(
            OnboardingStrings.openSourceNotice,
            size: 13,
            color: Palette.secondary
        )
        view.alignment = .center
        return view
    }()

    /// Shares the headline's spacing to the canvas or preparation notice with page measurement.
    private var headlineGap: CGFloat {
        if !setupReminder.isHidden {
            return min(22, max(14, viewportWidth * 0.006 + 8))
        }
        return min(32, max(18, viewportWidth * 0.011 + 9))
    }

    /// Composes the startup view from its configured native controls.
    init() {
        super.init()
        [titleLabel, setupReminder, checkerboard, copyright].forEach(addSubview)
        [startControls, serviceNotice].forEach(checkerboard.addSubview)
        [startActions, inputPickers, formatPickers, appearancePicker].forEach(startControls.addSubview)
        configureLayout()
        referenceObservation = referenceModel.objectWillChange.sink { [weak self] in
            DispatchQueue.main.async { [weak self] in self?.updateReferenceSelection() }
        }
        updateReferenceSelection()
    }

    /// Storyboard decoding is unsupported for this programmatic view.
    required init?(
        coder: NSCoder
    ) { fatalError("init(coder:) has not been implemented") }

    /// Suspends native link activation and pressure previews while the setup overlay covers the page.
    func setServiceNoticeInteractionEnabled(
        _ enabled: Bool
    ) {
        guard serviceNotice.isSelectable != enabled else { return }
        serviceNotice.isSelectable = enabled
    }

    /// Shares the responsive canvas width between page measurement and actual layout.
    private func preferredStageWidth(
        contentWidth: CGFloat
    ) -> CGFloat {
        min(contentWidth, min(1040, max(640, viewportWidth * 0.55)))
    }

    /// Measures the headline, video-shaped placeholder, and copyright line.
    func preferredHeight(
        contentWidth: CGFloat
    ) -> CGFloat {
        let titleSize = min(45, max(27, viewportWidth * 0.01 + 18))
        let titleGap = headlineGap
        let titleHeight = ceil(
            Typography.size(
                titleLabel.stringValue,
                font: Typography.font(
                    size: titleSize,
                    weight: .medium
                )
            ).height
        )
        copyright.font = Typography.font(size: min(14, max(11.5, viewportWidth * 0.0028 + 9)))
        let copyrightHeight = ceil(
            Typography.size(
                copyright.stringValue,
                font: copyright.font!
            ).height
        )
        let stageWidth = preferredStageWidth(contentWidth: contentWidth)
        let stageHeight =
            stageWidth * CGFloat(VirtualCameraConfiguration.height) / CGFloat(VirtualCameraConfiguration.width)
        let warningHeight = setupReminder.preferredHeight(width: stageWidth)
        return titleHeight + titleGap + (warningHeight > 0 ? warningHeight + 12 : 0)
            + stageHeight + 16 + copyrightHeight
    }

    /// Updates capture formats while retaining the selected aspect ratio when the model supports it.
    func updateCameraModel(
        _ model: RealtimeModel
    ) {
        guard model != displayedModel else { return }
        displayedModel = model
        cameraFormats = Self.cameraFormats(for: model)

        for (index, control) in resolutionPicker.selectionControls.enumerated() {
            let format = cameraFormats[index]
            control.toolTip = format.map { "\($0.width) × \($0.height)" }
            resolutionPicker.setEnabled(format != nil, at: index)
        }
        if resolutionPicker.selectedIndex.flatMap({ cameraFormats[$0] }) == nil {
            resolutionPicker.selectedIndex = Self.resolutionOptions.indices.first {
                cameraFormats[$0] == model.defaultCameraVideoFormat
            } ?? cameraFormats.keys.min()
        }
    }

    /// Uses SDK dimensions and frame rates, including canvas sizes rounded for model alignment.
    private static func cameraFormats(
        for model: RealtimeModel
    ) -> [Int: RealtimeVideoFormat] {
        let supported = model.supportedVideoFormats
        let formats = supported.isEmpty ? [model.defaultCameraVideoFormat] : supported
        return formats.reduce(into: [:]) { options, format in
            let ratio = Double(format.width) / Double(format.height)
            let index = resolutionOptions.indices.min {
                abs(ratio / resolutionOptions[$0].ratio - 1) < abs(ratio / resolutionOptions[$1].ratio - 1)
            } ?? 0
            if options[index] == nil || format == model.defaultCameraVideoFormat {
                options[index] = format
            }
        }
    }

    /// Keeps unavailable starts clickable for coordinator feedback while blocking duplicate startup requests.
    func update(
        isStarting: Bool,
        usesVideoFile: Bool,
        canStart: Bool,
        unavailableMessage: String
    ) {
        let startingChanged = self.isStarting != isStarting
        self.isStarting = isStarting
        let startingCamera = isStarting && !usesVideoFile
        startButton.title = startingCamera ? OnboardingStrings.landingStarting : OnboardingStrings.landingStartCamera
        startButton.loading = startingCamera
        videoFileButton.loading = isStarting && usesVideoFile
        startButton.toolTip = canStart ? OnboardingStrings.landingStartCamera : unavailableMessage
        if startingChanged {
            referenceModel.isStarting = isStarting
            updateReferenceSelection()
        }
        resolutionPicker.isEnabled = !isStarting
        rotationPicker.isEnabled = !isStarting
        cameraPicker.update()
        microphonePicker.update()
    }

    /// Clears account-owned drafts and rejects late upload completion after navigation.
    func resetMediaSelection() {
        referenceImport?.cancel()
        referenceImport = nil
        filePanel?.cancel(nil)
        filePanel = nil
        referenceModel.reset()
        updateReferenceSelection()
    }

    private func updateReferenceSelection() {
        referenceList.update(
            references: referenceModel.references,
            selectedID: referenceModel.selected.id,
            enabled: referenceModel.canEdit,
            dimmed: isStarting
        )
        moreReferences.isEnabled = referenceModel.canEdit
        startButton.isEnabled = referenceModel.canEdit
        videoFileButton.isEnabled = referenceModel.canEdit
    }

    /// Presents a single-file sheet and ignores responses after an account or page change.
    private func chooseFile(
        allowedContentTypes: [UTType],
        onSelection: @escaping (URL) -> Void
    ) {
        guard referenceModel.canEdit, filePanel == nil, let window, window.attachedSheet == nil else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = allowedContentTypes
        panel.allowsMultipleSelection = false
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        filePanel = panel
        panel.beginSheetModal(for: window) { [weak self] response in
            guard let self, self.filePanel === panel else { return }
            self.filePanel = nil
            guard response == .OK, let url = panel.url, url.isFileURL,
                self.referenceModel.canEdit, !self.isHiddenOrHasHiddenAncestor
            else { return }
            onSelection(url)
        }
    }

    /// Hands the original file URL to the SDK flow without applying camera format or rotation.
    private func chooseLocalVideo() {
        chooseFile(allowedContentTypes: [.movie, .video]) { [weak self] url in
            guard let self else { return }
            self.onStart?(.videoFile(url), self.referenceModel.selected)
        }
    }

    /// The native sheet grants file access while the categorized modal remains mounted.
    func chooseReferenceImage(
        mode: GenerationMode
    ) {
        chooseFile(allowedContentTypes: [.image]) { [weak self] url in
            guard let self else { return }
            self.referenceImport = Task { [weak self] in
                guard let self else { return }
                let imported = await self.referenceModel.importImage(at: url, mode: mode)
                guard !Task.isCancelled else { return }
                self.referenceImport = nil
                if imported {
                    self.onReferenceImported?(mode)
                } else if let error = self.referenceModel.error {
                    self.onReferenceImportError?(error)
                }
            }
        }
    }

    /// Opens the relocated selector for the shared Choose Camera action.
    func showCameraPicker() { cameraPicker.showPicker() }

    /// Closes native selection before navigation, account changes, or application cleanup.
    func closeCameraPicker() {
        cameraPicker.closePicker()
        microphonePicker.closePicker()
        rotationPicker.closePicker()
    }

    /// Shows a persistent reason only for denied permissions or confirmed device unavailability.
    func updatePreparation(
        presentation: CameraNoticePresentation?
    ) {
        guard setupReminder.update(presentation: presentation) else { return }
        if presentation == nil {
            warningCanvasTop?.deactivate()
            normalCanvasTop?.activate()
        } else {
            normalCanvasTop?.deactivate()
            warningCanvasTop?.activate()
        }
        needsLayout = true
    }

    /// Installs the headline, canvas, and centered startup controls once.
    private func configureLayout() {
        titleLabel.snp.makeConstraints { make in
            make.leading.trailing.top.equalToSuperview()
            make.height.equalTo(40)
        }
        checkerboard.snp.makeConstraints { make in
            make.centerX.equalToSuperview()
            normalCanvasTop = make.top.equalTo(titleLabel.snp.bottom).offset(headlineGap).constraint
            make.width.equalTo(640)
            make.height.equalTo(checkerboard.snp.width).multipliedBy(
                CGFloat(VirtualCameraConfiguration.height) / CGFloat(VirtualCameraConfiguration.width)
            )
        }
        copyright.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.top.equalTo(checkerboard.snp.bottom).offset(16)
            make.height.equalTo(18)
        }
        startControls.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().offset(20)
            make.centerY.equalToSuperview().priority(490)
            make.bottom.lessThanOrEqualTo(serviceNotice.snp.top).offset(-12)
        }
        startActions.snp.makeConstraints { make in
            make.centerX.top.equalToSuperview()
        }
        startButton.snp.makeConstraints { make in
            make.width.equalTo(200)
            make.height.equalTo(54)
        }
        videoFileButton.snp.makeConstraints { make in
            make.height.equalTo(startButton.snp.height)
            make.width.equalTo(videoFileButton.snp.height)
        }
        inputPickers.snp.makeConstraints { make in
            make.centerX.equalToSuperview()
            make.top.equalTo(startActions.snp.bottom).offset(16)
            make.leading.greaterThanOrEqualToSuperview().offset(16)
            make.trailing.lessThanOrEqualToSuperview().inset(16)
        }
        resolutionPicker.snp.makeConstraints { make in
            make.width.equalTo(resolutionPicker.preferredWidth)
            make.height.equalTo(34)
        }
        formatPickers.snp.makeConstraints { make in
            make.centerX.equalToSuperview()
            make.top.equalTo(inputPickers.snp.bottom).offset(14)
            make.leading.greaterThanOrEqualToSuperview().offset(16)
            make.trailing.lessThanOrEqualToSuperview().inset(16)
            make.height.equalTo(34)
        }
        configureAppearanceLayout()
        setupReminder.snp.makeConstraints { make in
            make.centerX.equalToSuperview()
            make.top.equalTo(titleLabel.snp.bottom).offset(headlineGap)
            make.width.equalTo(640)
            make.height.equalTo(44)
        }
        checkerboard.snp.prepareConstraints { make in
            warningCanvasTop = make.top.equalTo(setupReminder.snp.bottom).offset(12).constraint
        }
        serviceNotice.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(20)
            make.bottom.equalToSuperview().inset(30)
            make.height.equalTo(20)
        }
    }

    /// Fits a whole number of avatar cells at the preferred strip width.
    private func configureAppearanceLayout() {
        let listWidth = GenerationReferenceListView.singleRowWidth(itemCount: 5)
        appearancePicker.snp.makeConstraints { make in
            make.centerX.bottom.equalToSuperview()
            make.top.equalTo(formatPickers.snp.bottom).offset(16)
            make.leading.greaterThanOrEqualToSuperview().offset(24)
            make.trailing.lessThanOrEqualToSuperview().inset(24)
            make.width.equalTo(56 + 8 + listWidth).priority(490)
            make.height.equalTo(GenerationReferenceListView.singleRowHeight)
        }
        moreReferences.snp.makeConstraints { make in
            make.leading.centerY.equalToSuperview()
            make.width.equalTo(56)
            make.height.equalTo(52)
        }
        referenceList.snp.makeConstraints { make in
            make.leading.equalTo(moreReferences.snp.trailing).offset(8)
            make.trailing.top.bottom.equalToSuperview()
        }
    }

    /// Arranges the startup controls using the shared media aspect ratio.
    override func layout() {
        guard bounds.width > 40 else {
            super.layout()
            return
        }
        let titleSize = min(45, max(27, viewportWidth * 0.01 + 18))
        let titleGap = headlineGap
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        titleLabel.attributedStringValue = NSAttributedString(
            string: onboardingRepo.headline,
            attributes: [
                .font: Typography.font(
                    size: titleSize,
                    weight: .medium
                ),
                .foregroundColor: Palette.text, .kern: -titleSize * 0.03, .paragraphStyle: paragraph,
            ]
        )
        let titleHeight = ceil(
            Typography.size(
                titleLabel.stringValue,
                font: Typography.font(
                    size: titleSize,
                    weight: .medium
                )
            ).height
        )
        let stageWidth = preferredStageWidth(contentWidth: bounds.width)
        titleLabel.snp.updateConstraints { make in make.height.equalTo(titleHeight) }
        normalCanvasTop?.update(offset: titleGap)
        checkerboard.snp.updateConstraints { make in make.width.equalTo(stageWidth) }
        setupReminder.snp.updateConstraints { make in
            make.top.equalTo(titleLabel.snp.bottom).offset(titleGap)
            make.width.equalTo(stageWidth)
            make.height.equalTo(max(44, setupReminder.preferredHeight(width: stageWidth)))
        }
        layoutStartControls(
            viewportWidth: viewportWidth,
            stageWidth: stageWidth
        )
        let copyrightHeight = ceil(
            Typography.size(
                copyright.stringValue,
                font: copyright.font!
            ).height
        )
        copyright.snp.updateConstraints { make in make.height.equalTo(copyrightHeight) }
        // Resolve the canvas and its children together using the current viewport dimensions.
        super.layout()
    }

    /// Measures the stable-width start button and the linked service notice.
    private func layoutStartControls(
        viewportWidth width: CGFloat,
        stageWidth: CGFloat
    ) {
        let fontSize = min(18, max(15, width * 0.003 + 12))
        let smallSize = min(15, max(12, width * 0.0028 + 9.5))
        startButton.font = Typography.font(
            size: fontSize,
            weight: .semibold
        )
        startButton.trailingPadding = min(40, max(25, width * 0.0075 + 18))
        startButton.leadingPadding = startButton.trailingPadding - 2
        let buttonHeight =
            max(
                20,
                ceil(
                    Typography.size(
                        startButton.title,
                        font: startButton.font!
                    ).height
                )
            ) + min(16, max(12, width * 0.0028 + 9)) * 2
        // Reserve the longest state label so startup never shrinks the button.
        let labelWidth =
            [OnboardingStrings.landingStartCamera, OnboardingStrings.landingStarting].map {
                Typography.size(
                    $0,
                    font: startButton.font!
                ).width
            }.max() ?? 0
        let buttonWidth = ceil(
            labelWidth + startButton.iconSize + startButton.iconSpacing + startButton.leadingPadding
                + startButton.trailingPadding
        )
        startButton.snp.updateConstraints { make in
            make.width.equalTo(buttonWidth)
            make.height.equalTo(buttonHeight)
        }
        videoFileButton.layer?.cornerRadius = buttonHeight / 2
        let text = onboardingRepo.serviceNotice
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attributed = NSMutableAttributedString(
            string: text,
            attributes: [
                .font: Typography.font(size: smallSize), .paragraphStyle: paragraph,
                .foregroundColor: NSColor(
                    srgbRed: 0.612,
                    green: 0.639,
                    blue: 0.686,
                    alpha: 1
                ),
            ]
        )
        attributed.addAttribute(
            .link,
            value: onboardingRepo.termsURL,
            range: serviceNoticeLinkRange(OnboardingStrings.termsOfUse, in: text)
        )
        attributed.addAttribute(
            .link,
            value: onboardingRepo.privacyURL,
            range: serviceNoticeLinkRange(OnboardingStrings.privacyPolicy, in: text)
        )
        let hintWidth = max(1, stageWidth - 40)
        let hintHeight = ceil(
            attributed.boundingRect(
                with: NSSize(
                    width: hintWidth,
                    height: 100
                ),
                options: [.usesLineFragmentOrigin, .usesFontLeading]
            ).height
        )
        serviceNotice.snp.updateConstraints { make in make.height.equalTo(hintHeight) }
        if !serviceNotice.attributedString().isEqual(to: attributed) {
            serviceNotice.textStorage?.setAttributedString(attributed)
        }
    }

    /// Includes Chinese book-title marks in each document's link appearance and click target.
    private func serviceNoticeLinkRange(
        _ title: String,
        in text: String
    ) -> NSRange {
        let value = text as NSString
        let wrappedRange = value.range(of: "《\(title)》")
        return wrappedRange.location == NSNotFound ? value.range(of: title) : wrappedRange
    }

}
