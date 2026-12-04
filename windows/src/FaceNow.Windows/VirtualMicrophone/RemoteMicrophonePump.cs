//
//  RemoteMicrophonePump.cs
//  FaceNow
//
//  Author: 翁跃庭 (Yueting Weng)
//  GitHub: https://github.com/Xmax-AI/FaceNow-Windows
//
//  Copyright (c) 2026 XMAX.AI PTE. LTD.
//

using System.Buffers;
using System.Buffers.Binary;
using System.Runtime.InteropServices;
using FaceNow.Windows.Media;
using FaceNow.Windows.VirtualCamera;
using Xmax.SDK;

namespace FaceNow.Windows.VirtualMicrophone;

internal sealed class RemoteMicrophonePump : IAsyncDisposable
{
    private readonly MeetingOutputQueue<RealtimeAudioFrame> frames;
    private readonly CancellationTokenSource lifetime = new();
    private readonly Task worker;

    internal RemoteMicrophonePump(
        MeetingOutputTiming timing,
        Action<Exception> faulted
    )
    {
        frames = new(timing, audio: true);
        worker = Task.Run(() => PlayAsync(faulted));
    }

    internal bool TrySubmit(
        RealtimeAudioFrame frame,
        long presentation
    ) => frames.TryWrite(
        frame,
        presentation,
        0,
        frame.IsDiscontinuous
    );

    internal void OffsetChanged() => frames.OffsetChanged();

    internal void ResetTiming() => frames.Reset();

    private async Task PlayAsync(
        Action<Exception> faulted
    )
    {
        VbCablePlayback? playback = null;
        StreamingMicrophoneConverter? converter = null;
        bool audible = false;
        long packets = 0;
        int? playbackEpoch = null;
        long playbackDelay = 0;
        double? expectedSourceTime = null;
        try
        {
            while (await frames.ReadAsync(lifetime.Token, MicrophonePlayoutBuffer.ReadAheadMilliseconds) is { } frame)
            {
                using var packet = frame.Packet;
                if (lifetime.IsCancellationRequested)
                    break;
                int count = StreamingMicrophoneConverter.PacketByteCount(
                    packet.SampleRate, packet.Channels, packet.SamplesPerChannel
                );
                byte[] pcm = ArrayPool<byte>.Shared.Rent(count);
                try
                {
                    packet.ReadPcm16((pointer, size) =>
                    {
                        if (pointer == 0 || size != count)
                            throw new InvalidDataException("Invalid SDK audio frame.");
                        Marshal.Copy(pointer, pcm, 0, count);
                    });
                    if (!frames.IsCurrent(frame.Epoch))
                        continue;
                    playback ??= new(error => frames.Complete(error));
                    converter ??= new(playback.Format.SampleRate, playback.Format.Channels);
                    bool resetTimeline = playbackEpoch != frame.Epoch || playbackDelay != frame.Delay;
                    double? sourceTime = packet.PresentationTime.Seconds;
                    if (sourceTime is not > 0 || !double.IsFinite(sourceTime.Value))
                        sourceTime = null;
                    bool timestampGap = !resetTimeline && sourceTime is double time &&
                        expectedSourceTime is double expected && Math.Abs(time - expected) > 0.002;
                    var (converted, discontinuous) = converter.Convert(
                        new(pcm, 0, count), packet.SampleRate, packet.Channels, resetTimeline || frame.Discontinuous || timestampGap
                    );
                    if (!frames.IsCurrent(frame.Epoch))
                        continue;

                    playbackEpoch = frame.Epoch;
                    playbackDelay = frame.Delay;
                    expectedSourceTime = sourceTime + packet.SamplesPerChannel / (double)packet.SampleRate;
                    if (!playback.Write(converted, frame.Presentation, resetTimeline, discontinuous))
                        continue;
                    packets++;
                    if (!audible && IsAudible(converted.AsSpan()))
                    {
                        audible = true;
                        CameraDiagnostics.Write("Virtual microphone: generated PCM reached VB-CABLE.");
                    }
                }
                finally
                {
                    ArrayPool<byte>.Shared.Return(pcm);
                }
            }
        }
        catch (OperationCanceledException) when (lifetime.IsCancellationRequested) { }
        catch (Exception error)
        {
            if (!lifetime.IsCancellationRequested)
                faulted(error);
        }
        finally
        {
            frames.Complete();
            if (playback is not null)
            {
                playback.Dispose();
                var (rebuffered, seams, dropped) = playback.Diagnostics;
                CameraDiagnostics.Write($"Virtual microphone stopped; packets={packets}; audible={audible}.");
                CameraDiagnostics.Write($"Virtual microphone playout; rebuffered={rebuffered}; seams={seams}; dropped={dropped}.");
            }
        }
    }

    private static bool IsAudible(
        ReadOnlySpan<byte> pcm
    )
    {
        for (int index = 0; index < pcm.Length; index += 2)
            if (Math.Abs((int)BinaryPrimitives.ReadInt16LittleEndian(pcm[index..])) >= 64)
                return true;
        return false;
    }

    public async ValueTask DisposeAsync()
    {
        lifetime.Cancel();
        frames.Complete();
        try
        {
            await worker;
        }
        finally
        {
            lifetime.Dispose();
        }
    }
}
