//
//  VirtualMicrophoneOutput.swift
//  FaceNow
//

@preconcurrency import AVFoundation
import AudioUnit
import CoreAudio
import Foundation
import os
#if canImport(AudioTimelineBuffer)
    import AudioTimelineBuffer
#endif
#if canImport(CameraCore)
    import CameraCore
#endif

/// Serializes device and converter ownership; only the C ring crosses into the realtime callback.
final class VirtualMicrophoneOutput: @unchecked Sendable {

    /// Stable identity for this app edition, preserved across driver upgrades.
    static let deviceUID = VirtualMicrophoneConfiguration.deviceUID

    /// The hidden output endpoint used only to deliver generated audio to the public microphone.
    static let writerDeviceUID = VirtualMicrophoneConfiguration.writerDeviceUID

    /// Matches the gain cap enforced by the render callback's timeline.
    static let maximumGain = Float(AUDIO_TIMELINE_BUFFER_MAX_OUTPUT_GAIN)

    /// Retains native failure codes for troubleshooting without exposing PCM or account data.
    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.xmax.facenow",
        category: "VirtualMicrophone"
    )

    /// Owns format conversion, lifecycle changes, and all non-realtime work.
    private let worker = DispatchQueue(label: "ai.xmax.microphone.output", qos: .userInitiated)

    /// Bounds retained packets before dispatching format conversion to the worker.
    private let pendingLock = NSLock()

    /// The producer admitted to PCM playback, absent outside an active session.
    private var admittedProducer: UUID?

    private struct Packet {
        let data: Data
        let sourceRate: Int
        let channels: Int
        let samplesPerChannel: Int
        let presentation: TimeInterval
        let sourceTime: TimeInterval?
        let discontinuous: Bool
    }

    /// A bounded FIFO shared with the SDK callback. Only the worker consumes packets.
    private var pending: [Packet] = []
    private var lastPresentation: TimeInterval?
    private var lostPackets = false
    private var resetsPendingTiming = false

    /// One timer wakes the worker when the head enters the native buffer's 100 ms window.
    private var packetTimer: DispatchSourceTimer?

    /// Places consecutive PCM on the device clock once video provides the initial sync point.
    struct PlaybackSchedule {
        enum Placement {
            case waitingForVideo
            case queueFull
            case scheduled(time: TimeInterval, rebuffered: Bool)
        }

        /// Small startup and underrun hold, measured beyond the last claimed render slice.
        private let preroll: TimeInterval = 0.10

        /// Bounds queued PCM ahead of the device read cursor.
        private let maximumLead: TimeInterval = 0.30

        private var nextTime: TimeInterval?

        mutating func reset() { nextTime = nil }

        mutating func place(
            duration: TimeInterval,
            now: TimeInterval,
            renderedThrough: TimeInterval,
            videoAnchor: TimeInterval?
        ) -> Placement {
            guard nextTime != nil || videoAnchor?.isFinite == true else { return .waitingForVideo }

            let writableFrom = renderedThrough > 0 ? renderedThrough : now
            let limit = writableFrom + maximumLead
            let due: TimeInterval
            let rebuffered: Bool
            if let nextTime, nextTime >= writableFrom {
                due = nextTime
                rebuffered = false
            } else {
                let anchor = videoAnchor.flatMap { $0.isFinite ? $0 : nil } ?? writableFrom
                due = nextTime != nil || anchor < writableFrom ? max(anchor, writableFrom + preroll) : anchor
                rebuffered = nextTime != nil
            }
            guard due + duration <= limit + 0.000_001 else { return .queueFull }
            nextTime = due + duration
            return .scheduled(time: due, rebuffered: rebuffered)
        }
    }

    /// Aggregates admission and scheduling without retaining PCM in diagnostic output.
    private struct Statistics {
        /// PCM packets entering the application output, before admission checks.
        var received = 0
        /// Packets copied into the current device's playback timeline.
        var scheduled = 0
        /// Converted sample frames scheduled in each stereo channel.
        var frames = 0
        /// The largest absolute scheduled sample value, without retaining audio content.
        var peak: Float = 0
        /// Packets rejected because their PCM format or byte count is invalid.
        var invalid = 0
        /// Packets rejected by the bounded worker queue.
        var overflow = 0
        /// Packets belonging to a stopped, disabled, or replaced producer.
        var inactive = 0
        var late = 0
        var seams = 0
        /// Packets rejected because the playback queue is full.
        var queueFull = 0
        /// Times the device consumed the queue before another packet could be placed.
        var rebuffered = 0
    }

    /// Uses the admission lock because SDK delivery and transport work update different counters.
    private var statistics = Statistics()

    /// Reports idle input as well as active scheduling during an enabled generation session.
    private var statisticsTimer: DispatchSourceTimer?

    /// Rejects packets from a previous generation session on the worker.
    private var producer: UUID?

    /// The output intent owned by the worker.
    private var enabled = false

    /// The saved linear output gain, applied after any timing delay.
    private var outputGain: Float = 1

    /// The running Core Audio unit, owned by the worker.
    private var unit: AudioUnit?

    /// The playback timeline shared with the Core Audio callback while the unit runs.
    private var ring: OpaquePointer?

    /// The current output sample rate in hertz.
    private var sampleRate: Double = 48_000

    /// The active Core Audio endpoint, or zero before output opens.
    private var device: AudioDeviceID = 0

    /// Converts incoming PCM to the output format on the worker.
    private let converter = AudioPCMConverter()

    /// The continuous playback schedule owned by the output worker.
    private var playbackSchedule = PlaybackSchedule()
    private var expectedSourceTime: TimeInterval?
    private var pendingSeam = false

    /// The additional playback hold in seconds, independent of automatic timestamp placement.
    private var playbackDelay: TimeInterval = 0

    /// Publishes transport state without invoking UI from the realtime callback.
    var onStatus: (@Sendable (Result<Bool, Error>) -> Void)?

    /// Returns the installed device by immutable UID without changing the system defaults.
    static func installedDevice() -> AudioDeviceID? {
        device(withUID: deviceUID)
    }

    /// Uses the hidden writer, retaining compatibility until an installed duplex driver is upgraded.
    static func installedWriterDevice() -> AudioDeviceID? {
        if let writer = device(withUID: writerDeviceUID) { return writer }
        guard let legacy = installedDevice() else { return nil }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(legacy, &address, 0, nil, &size) == noErr,
            size > 0
        else { return nil }
        return legacy
    }

    /// Resolves hidden devices through the system UID translation API instead of normal enumeration.
    private static func device(
        withUID identifier: String
    ) -> AudioDeviceID? {
        var uid: CFString = identifier as CFString
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslateUIDToDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var result: AudioDeviceID = 0
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = withUnsafePointer(to: &uid) { pointer in
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject),
                &address,
                UInt32(MemoryLayout<CFString>.size),
                pointer,
                &size,
                &result
            )
        }
        return status == noErr && result != kAudioObjectUnknown ? result : nil
    }

    /// Updates the generation identity and explicitly invalidates queued audio on the worker.
    func reset(
        producer: UUID?,
        playbackDelay: TimeInterval = 0
    ) {
        worker.async { [self] in
            stopStatistics()
            stopUnit()
            setProducer(producer)
            self.playbackDelay = playbackDelay.isFinite ? min(5, max(0, playbackDelay)) : 0
            prepareOutput()
        }
    }

    /// Adjusts the render read position while retaining buffered audio and rejecting old sessions.
    func setPlaybackDelay(
        _ delay: TimeInterval,
        producer: UUID
    ) {
        worker.async { [self] in
            guard self.producer == producer else { return }
            let delay = delay.isFinite ? min(5, max(0, delay)) : 0
            guard playbackDelay != delay else { return }
            playbackDelay = delay
            resetPlayout()
            drainPackets()
        }
    }

    /// Updates final output gain without rewriting buffered PCM or starting an audio device.
    func setOutputGain(
        _ gain: Float
    ) {
        guard gain.isFinite else { return }
        worker.async { [self] in
            outputGain = min(Self.maximumGain, max(0, gain))
            AudioTimelineBufferSetOutputGain(ring, outputGain)
        }
    }

    /// Changes the saved output intent independently of SDK playback volume and microphone capture.
    func setEnabled(
        _ enabled: Bool
    ) {
        worker.async { [self] in
            guard self.enabled != enabled else { return }
            self.enabled = enabled
            setProducer(producer)
            if enabled {
                prepareOutput()
            } else {
                stopStatistics()
                stopUnit()
            }
        }
    }

    /// Copies owned PCM through a bounded queue and schedules it on the current device clock.
    func submit(
        data: Data,
        sourceRate: Int,
        channels: Int,
        samplesPerChannel: Int,
        producer: UUID,
        discontinuous: Bool,
        presentationTime: TimeInterval?,
        sourceTime: TimeInterval? = nil
    ) {
        let valid =
            (8_000...192_000).contains(sourceRate) && (1...2).contains(channels)
            && samplesPerChannel > 0 && samplesPerChannel <= sourceRate / 10
            && data.count == samplesPerChannel * channels * 2
        let now = AVAudioTime.seconds(forHostTime: mach_absolute_time())
        let presentation = presentationTime.flatMap { $0.isFinite ? $0 : nil } ?? now + 0.08
        pendingLock.lock()
        guard admittedProducer == producer else {
            pendingLock.unlock()
            return
        }
        statistics.received += 1
        guard valid else {
            statistics.invalid += 1
            pendingLock.unlock()
            return
        }
        var signal = pending.isEmpty
        if let lastPresentation, presentation < lastPresentation, discontinuous {
            clearPackets()
            resetsPendingTiming = true
            signal = true
        }
        if let lastPresentation, presentation <= lastPresentation {
            statistics.invalid += 1
            pendingLock.unlock()
            return
        }
        if pending.count >= 1024 {
            pending.removeFirst()
            lostPackets = true
            statistics.overflow += 1
        }
        pending.append(Packet(
            data: data, sourceRate: sourceRate, channels: channels, samplesPerChannel: samplesPerChannel,
            presentation: presentation, sourceTime: sourceTime, discontinuous: discontinuous
        ))
        lastPresentation = presentation
        pendingLock.unlock()
        if signal { worker.async { [self] in drainPackets() } }
    }

    /// Invalidates both queued PCM and rendered history on a shared-clock epoch change.
    func resetTiming(
        producer: UUID
    ) {
        pendingLock.withLock {
            guard admittedProducer == producer else { return }
            clearPackets()
            resetsPendingTiming = true
        }
        worker.async { [self] in drainPackets() }
    }

    /// Applies the Windows ingress window before converting packets into the native output buffer.
    private func drainPackets() {
        guard let packetTimer, enabled, producer != nil else { return }
        while true {
            let now = AVAudioTime.seconds(forHostTime: mach_absolute_time())
            pendingLock.lock()
            if resetsPendingTiming {
                resetsPendingTiming = false
                pendingLock.unlock()
                resetPlayout()
                continue
            }
            guard let head = pending.first else {
                pendingLock.unlock()
                packetTimer.schedule(deadline: .distantFuture)
                return
            }
            let remaining = head.presentation + playbackDelay - now
            if remaining > 0.1 {
                pendingLock.unlock()
                packetTimer.schedule(deadline: .now() + .milliseconds(Int(ceil((remaining - 0.1) * 1000))))
                return
            }
            let packet = pending.removeFirst()
            if remaining < -0.25 {
                lostPackets = true
                statistics.late += 1
                pendingLock.unlock()
                continue
            }
            let discontinuous = packet.discontinuous || lostPackets
            lostPackets = false
            pendingLock.unlock()
            do {
                try play(packet, discontinuous: discontinuous)
            } catch {
                failOutput(error)
                return
            }
        }
    }

    private func play(
        _ packet: Packet,
        discontinuous: Bool
    ) throws {
        try startUnitIfNeeded()
        guard let ring else { return }
        let sourceTime = packet.sourceTime.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        let timestampGap = sourceTime.flatMap { time in
            expectedSourceTime.map { abs(time - $0) > 0.002 }
        } ?? false
        expectedSourceTime = sourceTime.map { $0 + Double(packet.samplesPerChannel) / Double(packet.sourceRate) }
        if discontinuous || timestampGap {
            pendingSeam = true
            converter.reset()
        }
        let output = try converter.convert(
            data: packet.data,
            sourceRate: packet.sourceRate,
            channels: packet.channels,
            samplesPerChannel: packet.samplesPerChannel,
            outputRate: sampleRate
        )
        guard output.frameLength > 0, let samples = output.floatChannelData?[0] else { return }
        guard !pendingLock.withLock({ resetsPendingTiming }) else { return }
        // The virtual driver's capture side adds 512 frames of loopback latency.
        let placement = playbackSchedule.place(
            duration: Double(output.frameLength) / sampleRate,
            now: AVAudioTime.seconds(forHostTime: mach_absolute_time()),
            renderedThrough: AudioTimelineBufferRenderedThrough(ring),
            videoAnchor: packet.presentation + playbackDelay - 512 / sampleRate
        )
        switch placement {
        case .waitingForVideo:
            return
        case .queueFull:
            pendingSeam = true
            record { $0.queueFull += 1 }
            return
        case .scheduled(let time, let rebuffered):
            AudioTimelineBufferSchedulePacket(ring, time, samples, output.frameLength, pendingSeam)
            if pendingSeam { record { $0.seams += 1 } }
            pendingSeam = false
            if rebuffered { record { $0.rebuffered += 1 } }
        }
        var peak: Float = 0
        for index in 0..<(Int(output.frameLength) * 2) { peak = max(peak, abs(samples[index])) }
        record {
            $0.scheduled += 1
            $0.frames += Int(output.frameLength)
            $0.peak = max($0.peak, peak)
        }
    }

    /// Waits for callback teardown before releasing the ring or returning from session cleanup.
    func stop() async {
        await withCheckedContinuation { continuation in
            worker.async { [self] in
                stopStatistics()
                stopUnit()
                setProducer(nil)
                continuation.resume()
            }
        }
    }

    /// Changes the worker-owned session and publishes admission to the SDK callback.
    private func setProducer(
        _ producer: UUID?
    ) {
        self.producer = producer
        pendingLock.lock()
        admittedProducer = enabled ? producer : nil
        clearPackets()
        resetsPendingTiming = false
        pendingLock.unlock()
    }

    /// Called with the admission lock held.
    private func clearPackets() {
        pending.removeAll(keepingCapacity: true)
        lastPresentation = nil
        lostPackets = false
    }

    private func resetPlayout() {
        AudioTimelineBufferReset(ring)
        converter.reset()
        playbackSchedule.reset()
        expectedSourceTime = nil
        pendingSeam = false
    }

    /// Opens the enabled session's endpoint before the first PCM packet, leaving idle samples silent.
    private func prepareOutput() {
        guard enabled, producer != nil else { return }
        do {
            try startUnitIfNeeded()
            if packetTimer == nil {
                let timer = DispatchSource.makeTimerSource(queue: worker)
                timer.schedule(deadline: .distantFuture)
                timer.setEventHandler { [weak self] in self?.drainPackets() }
                packetTimer = timer
                timer.resume()
            }
            guard statisticsTimer == nil else { return }
            let timer = DispatchSource.makeTimerSource(queue: worker)
            timer.schedule(deadline: .now() + 5, repeating: 5)
            timer.setEventHandler { [weak self] in self?.reportStatistics() }
            statisticsTimer = timer
            timer.resume()
        } catch {
            failOutput(error)
        }
    }

    /// Updates metadata only; audio samples never enter diagnostics.
    private func record(
        _ update: (inout Statistics) -> Void
    ) {
        pendingLock.lock()
        update(&statistics)
        pendingLock.unlock()
    }

    /// Separates absent SDK audio, clock rejection, and successfully scheduled output.
    private func reportStatistics() {
        pendingLock.lock()
        let values = statistics
        statistics = Statistics()
        pendingLock.unlock()
        let clippedSamples = AudioTimelineBufferTakeClippedSamples(ring)
        logger.notice(
            "Virtual microphone packets: received=\(values.received), scheduled=\(values.scheduled), frames=\(values.frames), peak=\(values.peak), gain=\(self.outputGain), clippedSamples=\(clippedSamples), late=\(values.late), seams=\(values.seams), queueFull=\(values.queueFull), rebuffered=\(values.rebuffered), invalid=\(values.invalid), overflow=\(values.overflow), inactive=\(values.inactive), running=\(self.unit != nil)"
        )
    }

    /// Flushes the final interval before session replacement or explicit disablement.
    private func stopStatistics() {
        packetTimer?.cancel()
        packetTimer = nil
        guard let timer = statisticsTimer else { return }
        timer.cancel()
        statisticsTimer = nil
        reportStatistics()
    }

    /// Preserves a nonfatal error while releasing the endpoint and preventing repeated starts.
    private func failOutput(
        _ error: any Error
    ) {
        logger.error("Virtual microphone output failed: \(String(describing: error), privacy: .public)")
        stopStatistics()
        stopUnit()
        enabled = false
        onStatus?(.failure(error))
    }

    /// Attaches AUHAL only to FaceNow's device, with no microphone input bus or default-device mutation.
    private func startUnitIfNeeded() throws {
        if let unit {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyNominalSampleRate,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            var current: Double = 0
            var size = UInt32(MemoryLayout<Double>.size)
            let result = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &current)
            if result == noErr && current == sampleRate { return }
            _ = unit
            stopUnit()
        }
        guard let device = Self.installedWriterDevice() else { throw OutputError.notInstalled }
        self.device = device
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size = UInt32(MemoryLayout<Double>.size)
        try check(AudioObjectGetPropertyData(device, &address, 0, nil, &size, &sampleRate))
        guard sampleRate == 44_100 || sampleRate == 48_000 else { throw OutputError.format }
        var description = AudioComponentDescription(
            componentType: kAudioUnitType_Output,
            componentSubType: kAudioUnitSubType_HALOutput,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0
        )
        guard let component = AudioComponentFindNext(nil, &description) else { throw OutputError.format }
        var instance: AudioComponentInstance?
        try check(AudioComponentInstanceNew(component, &instance))
        guard let instance else { throw OutputError.format }
        unit = instance
        do {
            var off: UInt32 = 0
            var on: UInt32 = 1
            var selectedDevice = device
            try check(
                AudioUnitSetProperty(instance, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Input, 1, &off, 4)
            )
            try check(
                AudioUnitSetProperty(instance, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Output, 0, &on, 4)
            )
            try check(
                AudioUnitSetProperty(
                    instance,
                    kAudioOutputUnitProperty_CurrentDevice,
                    kAudioUnitScope_Global,
                    0,
                    &selectedDevice,
                    UInt32(MemoryLayout<AudioDeviceID>.size)
                )
            )
            let format = AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: sampleRate,
                channels: 2,
                interleaved: true
            )!
            var asbd = format.streamDescription.pointee
            try check(
                AudioUnitSetProperty(
                    instance,
                    kAudioUnitProperty_StreamFormat,
                    kAudioUnitScope_Input,
                    0,
                    &asbd,
                    UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
                )
            )
            guard let ring = AudioTimelineBufferCreate(sampleRate) else { throw OutputError.format }
            self.ring = ring
            AudioTimelineBufferEnableSeamSmoothing(ring)
            AudioTimelineBufferSetOutputGain(ring, outputGain)
            var callback = AURenderCallbackStruct(
                inputProc: AudioTimelineBufferRender,
                inputProcRefCon: UnsafeMutableRawPointer(ring)
            )
            try check(
                AudioUnitSetProperty(
                    instance,
                    kAudioUnitProperty_SetRenderCallback,
                    kAudioUnitScope_Input,
                    0,
                    &callback,
                    UInt32(MemoryLayout<AURenderCallbackStruct>.size)
                )
            )
            try check(AudioUnitInitialize(instance))
            try check(AudioOutputUnitStart(instance))
            logger.notice("Virtual microphone output started: device=\(device), sampleRate=\(self.sampleRate)")
            onStatus?(.success(true))
        } catch {
            stopUnit()
            throw error
        }
    }

    /// Stops callbacks before freeing their context; delayed SDK packets cannot restart a stopped session.
    private func stopUnit() {
        if let unit {
            AudioOutputUnitStop(unit)
            AudioUnitUninitialize(unit)
            AudioComponentInstanceDispose(unit)
        }
        unit = nil
        if let ring { AudioTimelineBufferDestroy(ring) }
        ring = nil
        converter.reset()
        playbackSchedule.reset()
        expectedSourceTime = nil
        pendingSeam = false
        onStatus?(.success(false))
    }

    /// Preserves the native Core Audio failure for the localized presentation layer.
    private func check(
        _ status: OSStatus
    ) throws {
        if status != noErr { throw OutputError.coreAudio(status) }
    }

    /// Describes output preparation failures independently of generation or video transport.
    enum OutputError: Error {
        case notInstalled
        case format
        case coreAudio(OSStatus)
    }
}
