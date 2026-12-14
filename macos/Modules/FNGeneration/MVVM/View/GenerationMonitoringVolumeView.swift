//
//  GenerationMonitoringVolumeView.swift
//  FaceNow
//

import AppKit
import SnapKit

/// Controls the local playback of generated audio for the current session.
@MainActor
final class GenerationMonitoringVolumeView: Canvas {

    /// Reports user edits as a normalized volume from zero through one.
    var onChange: ((Float) -> Void)?

    /// Names the local playback setting.
    private lazy var titleLabel: NSTextField = {
        let view = NSTextField(labelWithString: GenerationStrings.monitoringVolume)
        view.font = .systemFont(
            ofSize: 14,
            weight: .semibold
        )
        view.textColor = Palette.text
        return view
    }()

    /// Explains the scope of the local playback setting.
    private lazy var detailLabel: NSTextField = {
        let view = NSTextField(wrappingLabelWithString: GenerationStrings.monitoringVolumeDescription)
        view.font = .systemFont(ofSize: 12)
        view.textColor = Palette.secondary
        view.preferredMaxLayoutWidth = 260
        return view
    }()

    /// Displays the current playback level alongside the heading.
    private lazy var valueLabel: NSTextField = {
        let view = NSTextField(labelWithString: "")
        view.font = .systemFont(
            ofSize: 14,
            weight: .medium
        )
        view.textColor = Palette.accent
        view.alignment = .right
        return view
    }()

    /// Tracks percent changes using the same styling as the meeting output slider.
    private lazy var slider: NSSlider = {
        let view = NSSlider()
        view.cell = GenerationAdjustmentSliderCell()
        view.minValue = 0
        view.maxValue = 100
        view.isContinuous = true
        view.target = self
        view.action = #selector(volumeChanged)
        view.setAccessibilityLabel(GenerationStrings.monitoringVolume)
        view.setAccessibilityHelp(GenerationStrings.monitoringVolumeDescription)
        return view
    }()

    /// Creates local monitoring controls for the supplied percentage.
    init(
        percent: Int
    ) {
        super.init(color: .white)
        [titleLabel, valueLabel, slider, detailLabel].forEach(addSubview)
        configureLayout()
        update(percent: percent)
    }

    /// Storyboard decoding is unsupported for this programmatic view.
    required init?(
        coder: NSCoder
    ) { fatalError("init(coder:) has not been implemented") }

    /// Sizes the transient card around its localized labels and slider.
    private func configureLayout() {
        titleLabel.snp.makeConstraints { make in
            make.top.leading.equalToSuperview().inset(16)
            make.trailing.lessThanOrEqualTo(valueLabel.snp.leading).offset(-8)
        }
        valueLabel.snp.makeConstraints { make in
            make.lastBaseline.equalTo(titleLabel.snp.lastBaseline)
            make.trailing.equalToSuperview().inset(16)
        }
        slider.snp.makeConstraints { make in
            make.top.equalTo(titleLabel.snp.bottom).offset(10)
            make.leading.trailing.equalToSuperview().inset(16)
            make.height.equalTo(24)
        }
        detailLabel.snp.makeConstraints { make in
            make.top.equalTo(slider.snp.bottom).offset(8)
            make.leading.trailing.bottom.equalToSuperview().inset(16)
            make.width.equalTo(detailLabel.preferredMaxLayoutWidth)
        }
    }

    /// Keeps the slider synchronized without interrupting native tracking.
    func update(
        percent: Int
    ) {
        if Int(slider.doubleValue.rounded()) != percent { slider.integerValue = percent }
        let value = GenerationStrings.volumePercentage(value: percent)
        guard valueLabel.stringValue != value else { return }
        valueLabel.stringValue = value
        slider.setAccessibilityValueDescription(value)
    }

    /// Updates the readout immediately, even during continuous pointer tracking.
    @objc private func volumeChanged() {
        let percent = Int(slider.doubleValue.rounded())
        update(percent: percent)
        onChange?(Float(percent) / 100)
    }
}
