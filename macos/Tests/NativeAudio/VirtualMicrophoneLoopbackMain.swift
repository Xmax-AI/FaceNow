import AVFoundation
import CoreAudio
import Foundation

private final class OutputObservation: @unchecked Sendable {
    private let lock = NSLock()
    private var started = false
    private var failure: String?

    func receive(_ result: Result<Bool, any Error>) {
        lock.lock()
        defer { lock.unlock() }
        switch result {
        case .success(let running): started = started || running
        case .failure(let error): failure = String(describing: error)
        }
    }

    func snapshot() -> (started: Bool, failure: String?) {
        lock.lock()
        defer { lock.unlock() }
        return (started, failure)
    }
}

@main
struct VirtualMicrophoneLoopbackMain {
    static func main() async {
        do {
            try await verify()
        } catch {
            FileHandle.standardError.write(Data("Microphone loopback failed: \(error)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }

    private static func verify() async throws {
        try verifyInputOnlyDevice()
        let (expectedPeak, deviceRate) = try expectedTone()
        let probe = MicrophoneReadProbeStart()
        var reading = true
        defer { if reading { _ = MicrophoneReadProbeFinish(probe) } }
        guard MicrophoneReadProbeStatus(probe) == 0 else {
            throw failure(
                "The virtual device is busy or the local reader could not start (\(MicrophoneReadProbeStatus(probe))). No test tone was sent."
            )
        }
        let output = VirtualMicrophoneOutput()
        let observation = OutputObservation()
        let producer = UUID()
        output.onStatus = { observation.receive($0) }
        output.setEnabled(true)
        output.reset(producer: producer)
        try await Task.sleep(for: .milliseconds(100))
        let preparation = observation.snapshot()
        guard preparation.started, preparation.failure == nil else {
            await output.stop()
            throw failure(
                "Enabled output was not prepared before the first PCM packet: \(preparation.failure ?? "not running")"
            )
        }
        let timing = MeetingOutputClock()
        let clock = ContinuousClock()
        let start = clock.now
        for packet in 0..<200 {
            let sourceTime = 10 + Double(packet) * 0.01
            let due = timing.map(
                stream: producer,
                timestamp: sourceTime,
                arrival: AVAudioTime.seconds(forHostTime: mach_absolute_time())
            )
            let samples = (0..<480).map { index -> Int16 in
                let position = packet * 480 + index
                return Int16(sin(Double(position) * 2 * .pi * 440 / 48_000) * 8192)
            }
            output.submit(
                data: samples.withUnsafeBytes { Data($0) },
                sourceRate: 48_000,
                channels: 1,
                samplesPerChannel: 480,
                producer: producer,
                discontinuous: packet == 0,
                presentationTime: due.presentation,
                sourceTime: sourceTime
            )
            try await clock.sleep(until: start.advanced(by: .milliseconds((packet + 1) * 10)))
        }
        try await Task.sleep(for: .milliseconds(200))
        await output.stop()
        let captured = MicrophoneReadProbeFinish(probe)
        reading = false
        let rms = captured.frames > 0 ? sqrt(captured.energy / Double(captured.frames)) : 0
        guard captured.status == 0, Double(captured.nonzero) >= deviceRate * 4 * 0.95,
            rms > expectedPeak * 0.4, abs(Double(captured.peak) - expectedPeak) < expectedPeak * 0.05
        else {
            throw failure(
                "Actual system input did not match the synthetic tone: status=\(captured.status), samples=\(captured.frames), nonzero=\(captured.nonzero), peak=\(captured.peak), RMS=\(rms)"
            )
        }

        let staleProbe = MicrophoneReadProbeStart()
        guard MicrophoneReadProbeStatus(staleProbe) == 0 else {
            let result = MicrophoneReadProbeFinish(staleProbe)
            throw failure("Could not verify silence after stop: \(result.status)")
        }
        output.submit(
            data: [Int16](repeating: 8192, count: 480).withUnsafeBytes { Data($0) },
            sourceRate: 48_000,
            channels: 1,
            samplesPerChannel: 480,
            producer: producer,
            discontinuous: false,
            presentationTime: AVAudioTime.seconds(forHostTime: mach_absolute_time()) + 0.03
        )
        try await Task.sleep(for: .milliseconds(150))
        await output.stop()
        let stopped = MicrophoneReadProbeFinish(staleProbe)
        guard stopped.status == 0, stopped.nonzero == 0 else {
            throw failure("A stopped session replayed audio or accepted a stale producer")
        }
        let report: [String: Any] = [
            "deviceUID": VirtualMicrophoneOutput.deviceUID,
            "writerDeviceUID": VirtualMicrophoneOutput.writerDeviceUID,
            "publicDeviceHasNoOutputStreams": true,
            "writerExcludedFromNormalDeviceList": true,
            "preparedBeforeFirstPCM": true,
            "clock": "production MeetingOutputClock",
            "expectedPeak": expectedPeak,
            "source": "synthetic 440 Hz PCM; no cloud generation or physical microphone capture",
            "packets": 200,
            "capturedSamples": captured.frames,
            "nonzeroSamples": captured.nonzero,
            "peak": captured.peak,
            "rms": rms,
            "stoppedSessionNonzeroSamples": stopped.nonzero,
            "systemHALLoopbackPassed": true,
        ]
        let data = try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys])
        FileHandle.standardOutput.write(data)
        FileHandle.standardOutput.write(Data("\n".utf8))
    }

    /// Verifies at the user's current device gain without changing system audio settings.
    private static func expectedTone() throws -> (peak: Double, rate: Double) {
        guard let microphone = VirtualMicrophoneOutput.installedDevice(),
            let writer = VirtualMicrophoneOutput.installedWriterDevice()
        else { throw failure("Missing loopback endpoints") }

        func decibels(_ device: AudioDeviceID, scope: AudioObjectPropertyScope) throws -> Double {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeDecibels,
                mScope: scope,
                mElement: kAudioObjectPropertyElementMain
            )
            var gain: Float32 = 0
            var size = UInt32(MemoryLayout<Float32>.size)
            guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &gain) == noErr
            else { throw failure("Could not read current virtual device volume") }
            return Double(gain)
        }

        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var rate: Double = 0
        var size = UInt32(MemoryLayout<Double>.size)
        guard AudioObjectGetPropertyData(writer, &address, 0, nil, &size, &rate) == noErr
        else { throw failure("Could not read the device sample rate") }
        let gain = try decibels(microphone, scope: kAudioObjectPropertyScopeInput)
            + decibels(writer, scope: kAudioObjectPropertyScopeOutput)
        let peak = 0.25 * pow(10, gain / 20)
        guard peak > 0.02 else { throw failure("Current virtual microphone gain is too low to verify the probe") }
        return (peak, rate)
    }

    /// Requires the upgraded topology before sending any synthetic audio through the system.
    private static func verifyInputOnlyDevice() throws {
        guard let microphone = VirtualMicrophoneOutput.installedDevice(),
            let writer = VirtualMicrophoneOutput.installedWriterDevice(), writer != microphone
        else { throw failure("Install and reload the input-only microphone driver before running this probe.") }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(microphone, &address, 0, nil, &size) == noErr, size == 0 else {
            throw failure("The public microphone still exposes speaker output streams.")
        }
        address.mSelector = kAudioDevicePropertyIsHidden
        address.mScope = kAudioObjectPropertyScopeGlobal
        var hidden: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(writer, &address, 0, nil, &size, &hidden) == noErr, hidden == 1 else {
            throw failure("The internal writer is not marked as hidden.")
        }
        address.mSelector = kAudioHardwarePropertyDevices
        size = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size) == noErr,
            size >= MemoryLayout<AudioDeviceID>.size
        else {
            throw failure("Could not read the normal device list.")
        }
        var devices = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        let status = devices.withUnsafeMutableBytes { buffer -> OSStatus in
            guard let storage = buffer.baseAddress else { return kAudioHardwareBadPropertySizeError }
            return AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, storage)
        }
        guard status == noErr, devices.contains(microphone), !devices.contains(writer) else {
            throw failure("The microphone must be listed while its writer remains hidden.")
        }
    }

    private static func failure(_ message: String) -> NSError {
        NSError(domain: "VirtualMicrophoneSystemLoopback", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
