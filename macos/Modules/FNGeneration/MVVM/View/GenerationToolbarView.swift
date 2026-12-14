//
//  GenerationToolbarView.swift
//  FaceNow
//

import Factory
import AppKit
import SnapKit

/// Owns generation actions, statistics visibility, and elapsed time.
@MainActor
final class GenerationToolbarView: Canvas {

    /// Requests parent layout only when a control's measured width changes.
    var onWidthChange: (() -> Void)?

    /// Requests the workspace-owned result overlay without retaining a separate popover.
    var onToggleBeauty: (() -> Void)?

    /// Opens the centered live translation configuration.
    var onConfigureTranslation: (() -> Void)?

    /// Keeps statistics next to interpolation when camera input hides the playback control.
    private(set) lazy var monitoringControls: NSStackView = {
        let view = NSStackView(views: [statisticsButton, volumeButton])
        view.orientation = .horizontal
        view.alignment = .centerY
        view.spacing = ToolbarControlMetrics.spacing
        view.detachesHiddenViews = true
        return view
    }()

    /// Lets the header place interpolation before the other result controls.
    var interpolationControl: ToolbarButton { interpolationButton }

    /// Lets the header place beauty between interpolation and live translation.
    var beautyControl: ToolbarButton { beautyButton }

    /// Lets the header place live translation before the credit capsule.
    var translationControl: ToolbarButton { translationButton }

    /// The generation state and commands represented by this toolbar.
    @Injected(\.generationRepo) private var generationRepo: GenerationRepository

    /// Toggles statistics visibility without stopping metric collection.
    private lazy var statisticsButton: ToolbarButton = {
        let view = ToolbarButton(
            content: .icon(.vector(.statistics), accessibilityLabel: GenerationStrings.controlsShowStatistics),
            role: .toggle,
            tone: .accent
        )
        view.onClick = { [weak self] in self?.generationRepo.statisticsVisible.toggle() }
        return view
    }()

    /// Opens the local playback slider independently of the meeting output controls.
    private lazy var volumeButton: ToolbarButton = {
        let view = ToolbarButton(
            content: .icon(
                .vector(.muted),
                accessibilityLabel: GenerationStrings.monitoringVolume
            ),
            role: .menu,
            tone: .accent
        )
        view.toolTip = GenerationStrings.monitoringVolume
        view.onClick = { [weak self] in self?.toggleVolumePopover() }
        return view
    }()

    /// Holds the transient slider while the generation toolbar is visible.
    private var volumePopover: NSPopover?

    /// The local monitoring level rounded to whole percentage points.
    private var monitoringPercent: Int {
        Int((generationRepo.remoteAudioVolume * 100).rounded())
    }

    /// Toggles SDK frame interpolation and displays its pending state.
    private lazy var interpolationButton: ToolbarButton = {
        let view = ToolbarButton(
            content: .labeled(GenerationStrings.controls2x, icon: .vector(.lightning)),
            role: .toggle,
            tone: .warm
        )
        view.setAccessibilityLabel(GenerationStrings.controlsFrameInterpolation)
        view.onClick = { [weak self] in
            Task { [weak self] in await self?.generationRepo.toggleInterpolation() }
        }
        return view
    }()

    /// Opens result beauty controls without changing generation or camera input.
    private lazy var beautyButton: ToolbarButton = {
        let view = ToolbarButton(
            content: .labeled(GenerationStrings.beauty, icon: .system("sparkles")),
            role: .toggle,
            tone: .warm
        )
        view.onClick = { [weak self] in self?.onToggleBeauty?() }
        return view
    }()

    /// Opens the live translation dialog and reflects the current capture state.
    private lazy var translationButton: ToolbarButton = {
        let view = ToolbarButton(
            content: .labeled(GenerationStrings.translation, icon: .system("captions.bubble")),
            role: .toggle,
            tone: .warm
        )
        view.onClick = { [weak self] in self?.onConfigureTranslation?() }
        return view
    }()

    /// The passive elapsed-session label using the same proportional font as the toolbar.
    private lazy var elapsed: ToolbarButton = {
        let view = ToolbarButton(content: .text("00:00"), role: .status)
        return view
    }()

    /// Closes the active session and reflects asynchronous cleanup.
    private lazy var stopButton: ToolbarButton = {
        let view = ToolbarButton(
            content: .labeled(GenerationStrings.controlsStopSession, icon: .vector(.stop)),
            tone: .danger
        )
        view.onClick = { [weak self] in Task { [weak self] in await self?.generationRepo.close() } }
        return view
    }()

    /// Creates persistent controls and binds their session actions.
    init() {
        super.init()
        controls.forEach(addSubview)
        var previous: ToolbarButton?
        for button in controls {
            button.snp.makeConstraints { make in
                make.top.bottom.equalToSuperview()
                make.width.equalTo(button.preferredWidth)
                if let previous {
                    make.leading.equalTo(previous.snp.trailing).offset(ToolbarControlMetrics.spacing)
                } else {
                    make.leading.equalToSuperview()
                }
            }
            previous = button
        }
    }

    /// Storyboard decoding is unsupported for this programmatic view.
    required init?(
        coder: NSCoder
    ) { fatalError("init(coder:) has not been implemented") }

    /// The persistent controls shared by measurement and constraint updates.
    private var controls: [ToolbarButton] {
        [elapsed, stopButton]
    }

    /// The complete action row width including the gaps between controls.
    var preferredWidth: CGFloat {
        elapsed.preferredWidth + ToolbarControlMetrics.spacing + stopButton.preferredWidth
    }

    /// Applies the latest generation state without replacing controls.
    func update() {
        let previousWidth = preferredWidth
        let previousTranslationWidth = translationButton.preferredWidth
        beautyButton.isSelected = generationRepo.beautyEnabled
        beautyButton.isEnabled = generationRepo.sessionActive && !generationRepo.isClosing
        beautyButton.toolTip = GenerationStrings.beautyDescription
        beautyButton.setAccessibilityValue(generationRepo.beautyEnabled ? GenerationStrings.on : GenerationStrings.off)
        statisticsButton.isSelected = generationRepo.statisticsVisible
        statisticsButton.toolTip =
            generationRepo.statisticsVisible
            ? GenerationStrings.controlsHideStatisticsCollectionAndLoggingContinue
            : GenerationStrings.controlsShowStatistics
        statisticsButton.setAccessibilityValue(
            generationRepo.statisticsVisible ? GenerationStrings.on : GenerationStrings.off
        )
        updateVolume()
        interpolationButton.isSelected = generationRepo.interpolationEnabled
        interpolationButton.isLoading = generationRepo.interpolationSwitching
        interpolationButton.isEnabled = !generationRepo.isBusy
        interpolationButton.toolTip =
            generationRepo.interpolationSwitching
            ? GenerationStrings.controlsSwitchingFrameInterpolation
            : generationRepo.interpolationEnabled
                ? GenerationStrings.controls2FrameInterpolationIsOnClickToTurnOff
                : GenerationStrings.controlsFrameInterpolationIsOffClickToTurnOn
        interpolationButton.setAccessibilityValue(
            generationRepo.interpolationSwitching
                ? GenerationStrings.controlsSwitching
                : generationRepo.interpolationEnabled ? GenerationStrings.on : GenerationStrings.off
        )
        updateTranslation()
        let stopTitle =
            generationRepo.isClosing ? GenerationStrings.controlsStopping : GenerationStrings.controlsStopSession
        stopButton.content = .labeled(stopTitle, icon: .vector(.stop))
        stopButton.isLoading = generationRepo.isClosing
        stopButton.isEnabled = !generationRepo.isClosing
        updateElapsed()
        needsLayout = true
        if preferredWidth != previousWidth || translationButton.preferredWidth != previousTranslationWidth {
            onWidthChange?()
        }
    }

    /// Reflects mute and playback level, including a rejected SDK adjustment.
    private func updateVolume() {
        let available = generationRepo.sessionActive && generationRepo.usesVideoFile && !generationRepo.isClosing
        volumeButton.isHidden = !available
        guard available else {
            closeVolumePopover()
            return
        }
        let percent = monitoringPercent
        let icon: Icon.Kind = percent == 0 ? .muted : percent <= 50 ? .volumeLow : .volume
        volumeButton.content = .icon(
            .vector(icon),
            accessibilityLabel: GenerationStrings.monitoringVolume
        )
        volumeButton.isSelected = percent > 0
        volumeButton.setAccessibilityValue(GenerationStrings.volumePercentage(value: percent))
        if let content = volumePopover?.contentViewController?.view as? GenerationMonitoringVolumeView {
            content.update(percent: percent)
        }
    }

    /// Opening the slider never changes the current session's volume.
    private func toggleVolumePopover() {
        if volumePopover?.isShown == true {
            closeVolumePopover()
            return
        }
        guard volumeButton.isEnabled, volumeButton.window != nil, !volumeButton.isHiddenOrHasHiddenAncestor else {
            return
        }
        let content = GenerationMonitoringVolumeView(percent: monitoringPercent)
        content.onChange = { [weak self] volume in self?.generationRepo.setRemoteAudioVolume(volume) }
        let controller = NSViewController()
        controller.view = content
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        popover.appearance = NSAppearance(named: .aqua)
        popover.contentViewController = controller
        popover.contentSize = content.fittingSize
        volumePopover = popover
        popover.show(
            relativeTo: volumeButton.bounds,
            of: volumeButton,
            preferredEdge: .maxY
        )
    }

    /// Releases the popover without cancelling the last edit.
    private func closeVolumePopover() {
        volumePopover?.close()
        volumePopover = nil
    }

    /// Closes the slider when leaving generation.
    override func viewDidHide() {
        super.viewDidHide()
        closeVolumePopover()
    }

    /// Detaches the slider when the containing window closes.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { closeVolumePopover() }
    }

    /// Shows setup progress while keeping the configuration entry available.
    private func updateTranslation() {
        let state = generationRepo.translationState
        translationButton.isEnabled =
            generationRepo.sessionActive && !generationRepo.isClosing && !generationRepo.usesVideoFile
        translationButton.isSelected = state != .off
        translationButton.content = .labeled(
            state == .downloadingLanguages
                ? GenerationStrings.translationDownloadingLanguages
                : GenerationStrings.translation,
            icon: .system("captions.bubble")
        )
        let status =
            generationRepo.usesVideoFile
            ? GenerationStrings.translationUnavailableForVideo
            : GenerationTranslationViewModel.status(for: generationRepo).detail
        translationButton.isLoading =
            state == .preparing || state == .waitingForMicrophone || state == .downloadingLanguages
        translationButton.toolTip = status
        translationButton.setAccessibilityValue(status)
    }

    /// Places the controls within the header-provided action row.
    override func layout() {
        for button in controls {
            button.snp.updateConstraints { make in make.width.equalTo(button.preferredWidth) }
        }
        super.layout()
    }

    /// Refreshes the elapsed-session label using the current start time.
    private func updateElapsed() {
        let seconds = max(0, Int(Date().timeIntervalSince(generationRepo.sessionStartedAt ?? Date())))
        let title = String(
            format: "%02d:%02d",
            seconds / 60,
            seconds % 60
        )
        elapsed.content = .text(title)
    }

}
