//
//  GenerationAdjustmentSliderCell.swift
//  FaceNow
//

import AppKit

/// Draws generation adjustment sliders with a blue track and outlined white knob.
@MainActor
final class GenerationAdjustmentSliderCell: NSSliderCell {

    /// Draws the inactive track and the blue segment preceding the current value.
    override func drawBar(
        inside rect: NSRect,
        flipped: Bool
    ) {
        let track = NSRect(
            x: rect.minX,
            y: rect.midY - 3,
            width: rect.width,
            height: 6
        )
        NSColor(
            srgbRed: 0.84,
            green: 0.85,
            blue: 0.89,
            alpha: 1
        ).setFill()
        NSBezierPath(
            roundedRect: track,
            xRadius: 3,
            yRadius: 3
        ).fill()
        let progress = CGFloat((doubleValue - minValue) / (maxValue - minValue))
        let filled = NSRect(
            x: track.minX,
            y: track.minY,
            width: track.width * progress,
            height: track.height
        )
        Palette.accent.setFill()
        NSBezierPath(
            roundedRect: filled,
            xRadius: 3,
            yRadius: 3
        ).fill()
    }

    /// Draws a white thumb with the same blue outline as the filled track.
    override func drawKnob(
        _ knobRect: NSRect
    ) {
        let diameter: CGFloat = 18
        let rect = NSRect(
            x: knobRect.midX - diameter / 2,
            y: knobRect.midY - diameter / 2,
            width: diameter,
            height: diameter
        )
        let path = NSBezierPath(ovalIn: rect)
        NSColor.white.setFill()
        path.fill()
        Palette.accent.setStroke()
        path.lineWidth = 1.5
        path.stroke()
    }
}
