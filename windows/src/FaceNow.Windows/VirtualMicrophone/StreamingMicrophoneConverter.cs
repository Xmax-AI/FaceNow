//
//  StreamingMicrophoneConverter.cs
//  FaceNow
//

using System.Runtime.InteropServices;
using NAudio.Dsp;

namespace FaceNow.Windows.VirtualMicrophone;

/// <summary>Converts PCM16 on the audio worker and retains the resampler between packets.</summary>
internal sealed class StreamingMicrophoneConverter
{
    private readonly int outputRate, outputChannels;
    private readonly WdlResampler resampler = new();
    private uint inputRate, inputChannels;
    private float[] samples = [];
    private byte[] pcm = [];

    internal StreamingMicrophoneConverter(
        int outputRate,
        int outputChannels
    )
    {
        this.outputRate = outputRate;
        this.outputChannels = outputChannels;
        resampler.SetMode(interp: false, filtercnt: 0, sinc: true);
        resampler.SetFeedMode(true);
    }

    internal static int PacketByteCount(
        uint sampleRate,
        uint channels,
        uint frames
    )
    {
        // Keep each packet within 100 ms so it fits the bounded playback buffer.
        if (sampleRate is < 8000 or > 192000 || channels is < 1 or > 2 || frames == 0 || frames > sampleRate / 10)
            throw new InvalidDataException("Unexpected SDK audio format.");
        return (int)(frames * channels * sizeof(short));
    }

    /// <summary>The returned bytes are valid until the next conversion on this worker.</summary>
    internal (ArraySegment<byte> Pcm, bool ResetPlayback) Convert(
        ArraySegment<byte> source,
        uint sampleRate,
        uint channels,
        bool discontinuous
    )
    {
        bool reset = discontinuous || inputRate != sampleRate || inputChannels != channels;
        if (reset)
        {
            resampler.Reset();
            inputRate = sampleRate;
            inputChannels = channels;
            resampler.SetRates(sampleRate, outputRate);
        }

        if (sampleRate == outputRate && channels == outputChannels)
            return (source, reset);

        var input = MemoryMarshal.Cast<byte, short>(source.AsSpan());
        int frameCount = input.Length / (int)channels;
        if (sampleRate == outputRate)
        {
            EnsureCapacity(ref samples, input.Length);
            CopySamples(input, samples);
        }
        else
        {
            int requested = resampler.ResamplePrepare(frameCount, (int)channels, out var destination, out int offset);
            if (requested != frameCount)
                throw new InvalidDataException("The resampler could not accept the complete audio packet.");
            CopySamples(input, destination.AsSpan(offset));
            int capacity = (int)Math.Ceiling(frameCount * (double)outputRate / sampleRate) + 1;
            EnsureCapacity(ref samples, capacity * (int)channels);
            frameCount = resampler.ResampleOut(samples, 0, frameCount, capacity, (int)channels);
        }

        int length = frameCount * outputChannels * sizeof(short);
        EnsureCapacity(ref pcm, length);
        var output = MemoryMarshal.Cast<byte, short>(pcm.AsSpan(0, length));
        for (int frame = 0; frame < frameCount; ++frame)
        {
            int sourceIndex = frame * (int)channels;
            float left = samples[sourceIndex];
            float right = channels == 2 ? samples[sourceIndex + 1] : left;
            if (outputChannels == 1)
                output[frame] = ToPcm16((left + right) * 0.5f);
            else
            {
                output[frame * 2] = ToPcm16(left);
                output[frame * 2 + 1] = ToPcm16(right);
            }
        }
        return (new(pcm, 0, length), reset);
    }

    private static void CopySamples(
        ReadOnlySpan<short> source,
        Span<float> destination
    )
    {
        for (int i = 0; i < source.Length; ++i)
            destination[i] = source[i] / 32768f;
    }

    private static short ToPcm16(
        float sample
    ) => (short)Math.Clamp(MathF.Round(sample * 32768f), short.MinValue, short.MaxValue);

    private static void EnsureCapacity<T>(
        ref T[] buffer,
        int minimum
    )
    {
        if (buffer.Length < minimum)
            buffer = new T[minimum];
    }
}
