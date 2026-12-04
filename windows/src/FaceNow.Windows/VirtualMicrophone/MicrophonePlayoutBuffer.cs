//
//  MicrophonePlayoutBuffer.cs
//  FaceNow
//

using System.Runtime.InteropServices;
using NAudio.Wave;

namespace FaceNow.Windows.VirtualMicrophone;

/// <summary>Schedules unbroken PCM on the playback sample clock and smooths boundaries after gaps.</summary>
internal sealed class MicrophonePlayoutBuffer : IWaveProvider
{
    internal const int ReadAheadMilliseconds = 100;
    private const int CapacityMilliseconds = 300;
    private const int FadeMilliseconds = 2;
    private readonly object gate = new();
    private readonly TimeProvider clock;
    private readonly short[] samples;
    private readonly int channels, capacity, recoveryFrames, fadeFrames;
    private long? renderedThrough;
    private long firstFrame, nextFrame, lastPacketStart;
    private bool scheduled, pendingSeam;
    private int rebuffered, seams, dropped;

    internal MicrophonePlayoutBuffer(
        WaveFormat format,
        TimeProvider? clock = null
    )
    {
        WaveFormat = format;
        this.clock = clock ?? TimeProvider.System;
        channels = format.Channels;
        capacity = format.SampleRate * CapacityMilliseconds / 1000;
        recoveryFrames = format.SampleRate * ReadAheadMilliseconds / 1000;
        fadeFrames = Math.Max(1, format.SampleRate * FadeMilliseconds / 1000);
        samples = new short[capacity * channels];
    }

    public WaveFormat WaveFormat { get; }

    internal (int Rebuffered, int Seams, int Dropped) Diagnostics
    {
        get { lock (gate) return (rebuffered, seams, dropped); }
    }

    internal bool Write(
        ArraySegment<byte> packet,
        long presentation,
        bool resetTimeline,
        bool discontinuous
    )
    {
        lock (gate)
        {
            if (resetTimeline)
            {
                scheduled = false;
                pendingSeam = false;
            }
            pendingSeam |= discontinuous;
            if (packet.Count == 0)
                return false;

            var pcm = MemoryMarshal.Cast<byte, short>(packet.AsSpan());
            int frames = pcm.Length / channels;
            long writableFrom = renderedThrough ?? ToFrame(clock.GetTimestamp());
            bool continuous = scheduled && nextFrame >= writableFrom;
            long start = continuous ? nextFrame : ToFrame(presentation);
            if (!continuous && (scheduled || start < writableFrom))
                start = Math.Max(start, writableFrom + recoveryFrames);
            long end = start + frames;
            if (end - writableFrom > capacity)
            {
                ++dropped;
                pendingSeam = true;
                return false;
            }

            if (!continuous)
            {
                if (scheduled)
                    ++rebuffered;
                firstFrame = start;
            }
            else if (pendingSeam)
            {
                long fadeStart = Math.Max(writableFrom, start - Math.Min(fadeFrames, (start - lastPacketStart) / 2));
                Fade(fadeStart, start, fadeIn: false);
                ++seams;
            }

            int offset = Index(start);
            int first = Math.Min(pcm.Length, samples.Length - offset);
            pcm[..first].CopyTo(samples.AsSpan(offset));
            pcm[first..].CopyTo(samples);
            if (!continuous || pendingSeam)
                Fade(start, start + Math.Min(fadeFrames, Math.Max(1, frames / 2)), fadeIn: true);

            nextFrame = end;
            lastPacketStart = start;
            pendingSeam = false;
            scheduled = true;
            return true;
        }
    }

    public int Read(
        byte[] buffer,
        int offset,
        int count
    )
    {
        var bytes = buffer.AsSpan(offset, count);
        bytes.Clear();
        lock (gate)
        {
            long readFrom = renderedThrough ?? ToFrame(clock.GetTimestamp());
            long readUntil = readFrom + count / WaveFormat.BlockAlign;
            renderedThrough = readUntil;
            long start = Math.Max(readFrom, firstFrame);
            long end = Math.Min(readUntil, nextFrame);
            if (!scheduled || end <= start)
                return count;

            // If this render request runs past the last packet, finish its tail smoothly.
            if (readUntil > nextFrame)
            {
                long fadeStart = Math.Max(start, end - Math.Min(fadeFrames, (end - lastPacketStart) / 2));
                Fade(fadeStart, end, fadeIn: false);
            }

            var output = MemoryMarshal.Cast<byte, short>(bytes).Slice(
                (int)(start - readFrom) * channels, (int)(end - start) * channels
            );
            int source = Index(start);
            int first = Math.Min(output.Length, samples.Length - source);
            samples.AsSpan(source, first).CopyTo(output);
            samples.AsSpan(0, output.Length - first).CopyTo(output[first..]);
        }
        return count;
    }

    private void Fade(
        long start,
        long end,
        bool fadeIn
    )
    {
        long frames = end - start;
        for (long i = 0; i < frames; ++i)
        {
            float progress = frames == 1 ? 1 : (float)i / (frames - 1);
            float gain = fadeIn ? progress : 1 - progress;
            int sample = Index(start + i);
            for (int channel = 0; channel < channels; ++channel)
                samples[sample + channel] = (short)MathF.Round(samples[sample + channel] * gain);
        }
    }

    private int Index(long frame) => (int)(frame % capacity) * channels;

    private long ToFrame(long timestamp) =>
        (long)Math.Round(timestamp * (double)WaveFormat.SampleRate / clock.TimestampFrequency);
}
