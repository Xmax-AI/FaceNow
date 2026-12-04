//
//  Program.cs
//  FaceNow
//

using FaceNow.Core.Media;
using FaceNow.Core.Product;
using FaceNow.Core.Localization;
using FaceNow.Windows.Media;
using FaceNow.Windows.VirtualCamera;
using FaceNow.Windows.VirtualMicrophone;
using System.Diagnostics;
using System.Runtime.InteropServices;
using NAudio.Wave;
using Xmax.SDK;

int passed = 0;
void Check(bool value, string label) { if (!value) throw new Exception(label); ++passed; Console.WriteLine("PASS " + label); }
var domestic = new ProductProfile(ProductEdition.Domestic); var overseas = new ProductProfile(ProductEdition.Overseas);
Check(domestic.ApiOrigin.Host == "cloud.xmax.22duck.cn" && overseas.ApiOrigin.Host == "api.xmax.cloud", "Regional API endpoints");
Check(domestic.CredentialPrefix != overseas.CredentialPrefix && domestic.DataDirectory != overseas.DataDirectory && domestic.RegistryPath != overseas.RegistryPath, "Credentials, settings and caches isolated");
Check(AppText.GetFor("Start Camera", domestic) == "启动摄像头" && AppText.GetFor("Start Camera", overseas) == "Start Camera", "Explicit Chinese and English resources");
Check(overseas.ResolveLink("https://platform.xmaxsi.com/credits") == "https://platform.xmax.ai/credits" && domestic.ResolveLink("https://platform.xmax.ai/usage") == "https://platform.xmaxai.com/usage", "All browser links follow edition");
Check(overseas.ResolveAsset("https://cdn.22duck.cn/test.jpg") == "https://cdn.xmax.ai/test.jpg", "Regional preset assets");
Check(GenerationPrompts.ForMode("charx", overseas) == "Become the character in the reference image" && GenerationPrompts.ForMode("vibex", domestic).StartsWith("参考图角色"), "Generation modes have regional default prompts");
var defaultBeauty = new BeautySettings();
defaultBeauty.Validate();
Check(defaultBeauty == new BeautySettings(false, 0, 0, 0, 0), "Beauty is off with zero default strengths");
try { new BeautySettings(true, float.NaN).Validate(); throw new Exception("NaN accepted"); } catch (ArgumentOutOfRangeException) { Check(true, "Invalid beauty strengths rejected"); }

var timing = new MeetingOutputTiming(0);
long arrival = Stopwatch.GetTimestamp();
var (videoTime, startsStream) = timing.Map(1, 900d, arrival);
var (audioTime, _) = timing.Map(1, 900.025, arrival + MeetingOutputTiming.Ticks(70));
Check(startsStream && audioTime - videoTime == MeetingOutputTiming.Ticks(25) && timing.Delay(true) == timing.Delay(false),
    "Audio and video share SDK presentation time even when callbacks arrive at different times");
var (newTime, newStream) = timing.Map(2, 12d, arrival);
Check(newStream && newTime == videoTime, "A replacement stream starts a new output timeline");
timing.SetOffset(200);
Check(timing.Delay(true) == MeetingOutputTiming.Ticks(200) && timing.Delay(false) == 0, "Positive offset delays audio alone");
timing.SetOffset(-5000);
Check(timing.Delay(false) == MeetingOutputTiming.Ticks(5000) && timing.Delay(true) == 0, "Negative offset delays video alone");

var delayedVideo = new MeetingOutputQueue<TestPacket>(timing, audio: false);
var retained = new List<TestPacket>();
for (int i = 0; i <= 150; i++)
{
    var packet = new TestPacket();
    if (delayedVideo.TryWrite(packet, arrival + MeetingOutputTiming.Ticks(i * 33), 1920 * 1080 * 4, i == 0)) retained.Add(packet);
    else packet.Dispose();
}
Check(retained.Count is > 1 and <= 32 && retained.All(packet => !packet.Disposed),
    "A five-second video delay retains a bounded set without evicting the earliest frame before it is due");
delayedVideo.Reset();
Check(retained.All(packet => packet.Disposed), "Clearing delayed output releases every retained frame");
delayedVideo.Complete();

timing.SetOffset(5000);
var delayedAudio = new MeetingOutputQueue<TestPacket>(timing, audio: true);
using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(3));
using var scheduledAudio = new TestPacket();
long due = Stopwatch.GetTimestamp() + MeetingOutputTiming.Ticks(100);
Check(delayedAudio.TryWrite(scheduledAudio, due, 0, false), "Audio is admitted during a live offset");
var reading = delayedAudio.ReadAsync(timeout.Token).AsTask();
Check(!reading.IsCompleted, "Audio waits for its scheduled time");
timing.SetOffset(0);
delayedAudio.OffsetChanged();
var played = await reading;
Check(played?.Packet == scheduledAudio && Stopwatch.GetTimestamp() >= due, "Reset reschedules pending audio and wakes its worker");
delayedAudio.Complete();

static byte[] EncodeSamples(short[] samples) => MemoryMarshal.AsBytes(samples.AsSpan()).ToArray();

Check(StreamingMicrophoneConverter.PacketByteCount(44100, 2, 441) == 1764,
    "The remote audio reader accepts 44.1 kHz stereo PCM16 packets");
var passthrough = new StreamingMicrophoneConverter(48000, 1);
var unchanged = EncodeSamples([1234, -2345, 3456]);
var (same, _) = passthrough.Convert(new(unchanged), 48000, 1, false);
Check(ReferenceEquals(unchanged, same.Array) && same.AsSpan().SequenceEqual(unchanged),
    "Unchanged microphone formats pass through as PCM16");
var stereoToMono = new StreamingMicrophoneConverter(48000, 1);
var opposing = EncodeSamples([16000, -16000, 4000, 8000]);
var (mono, _) = stereoToMono.Convert(new(opposing), 48000, 2, false);
Check(MemoryMarshal.Cast<byte, short>(mono.AsSpan()).SequenceEqual(new short[] { 0, 6000 }),
    "Stereo is downmixed when the Windows endpoint is mono");

var signal = EncodeSamples(Enumerable.Range(0, 4000)
    .Select(i => (short)(Math.Sin(i * .13) * 11000)).ToArray());
var combined = new StreamingMicrophoneConverter(48000, 2);
var expected = combined.Convert(new(signal), 44100, 1, false).Pcm.AsSpan().ToArray();
var packetized = new StreamingMicrophoneConverter(48000, 2);
using var joined = new MemoryStream();
int inputOffset = 0;
foreach (int frames in new[] { 21, 780, 2, 1197, 2000 })
{
    int bytes = frames * sizeof(short);
    var (output, _) = packetized.Convert(new(signal, inputOffset, bytes), 44100, 1, false);
    joined.Write(output.AsSpan());
    inputOffset += bytes;
}
var expectedSamples = MemoryMarshal.Cast<byte, short>(expected.AsSpan());
var actualSamples = MemoryMarshal.Cast<byte, short>(joined.ToArray().AsSpan());
bool joinedCorrectly = actualSamples.Length == expectedSamples.Length && actualSamples.Length > 0;
for (int i = 0; joinedCorrectly && i < actualSamples.Length; i++)
    joinedCorrectly = Math.Abs(actualSamples[i] - expectedSamples[i]) <= 1 &&
        ((i & 1) == 0 || actualSamples[i] == actualSamples[i - 1]);
Check(joinedCorrectly, "Irregular packets preserve resampling phase and duplicate mono into both output channels");

var downsampler = new StreamingMicrophoneConverter(44100, 1);
var downsamplePacket = EncodeSamples(Enumerable.Repeat((short)12000, 479).ToArray());
int total = 0;
for (int i = 0; i < 100; i++)
    total += downsampler.Convert(new(downsamplePacket), 48000, 1, false).Pcm.Count / sizeof(short);
int expectedCount = (int)(100L * 479 * 44100 / 48000);
Check(total >= expectedCount - 64 && total <= expectedCount + 1,
    "A continuous 48 kHz stream stays on the 44.1 kHz sample clock");
var silence = new byte[downsamplePacket.Length];
var (afterGap, gapReset) = downsampler.Convert(new(silence), 48000, 1, true);
Check(gapReset && afterGap.Count > 0 && !afterGap.AsSpan().ContainsAnyExcept((byte)0),
    "A stream gap flushes old resampler history");
var (afterChange, formatReset) = downsampler.Convert(new(silence), 32000, 1, false);
var fresh = new StreamingMicrophoneConverter(44100, 1);
Check(formatReset && afterChange.AsSpan().SequenceEqual(fresh.Convert(new(silence), 32000, 1, false).Pcm.AsSpan()),
    "An input sample rate change starts a fresh conversion");

async Task VerifyMicrophonePlayout()
{
    var clock = new PlayoutTestClock();
    var format = new WaveFormat(1000, 16, 1); // One sample per millisecond for these timing checks.
    byte[] constant(int frames, short value) => EncodeSamples(Enumerable.Repeat(value, frames).ToArray());
    short[] read(MicrophonePlayoutBuffer buffer, int frames)
    {
        byte[] result = new byte[frames * sizeof(short)];
        buffer.Read(result, 0, result.Length);
        return MemoryMarshal.Cast<byte, short>(result.AsSpan()).ToArray();
    }

    var readyAudio = new MeetingOutputQueue<TestPacket>(new(0), audio: true);
    using var playoutTimeout = new CancellationTokenSource(TimeSpan.FromSeconds(3));
    using var early = new TestPacket();
    long start = Stopwatch.GetTimestamp() + MeetingOutputTiming.Ticks(80);
    Check(readyAudio.TryWrite(early, start, 0, false) &&
        (await readyAudio.ReadAsync(playoutTimeout.Token, 100))?.Presentation == start,
        "Audio enters the playback buffer early while retaining its scheduled presentation time");
    readyAudio.Complete();

    var continuous = new MicrophonePlayoutBuffer(format, clock);
    continuous.Write(new(constant(10, 8000)), 100, false, false);
    var initialSilence = read(continuous, 29);
    clock.Timestamp = 29;
    continuous.Write(new(constant(10, 12000)), 110, false, false);
    var moreSilence = read(continuous, 12);
    clock.Timestamp = 41;
    continuous.Write(new(constant(10, 6000)), 120, false, false);
    var uninterrupted = initialSilence.Concat(moreSilence).Concat(read(continuous, 89)).ToArray();
    clock = new PlayoutTestClock();
    Check(uninterrupted[..100].All(sample => sample == 0) &&
        uninterrupted[109] == 8000 && uninterrupted[110] == 12000 &&
        uninterrupted[119] == 12000 && uninterrupted[120] == 6000 && continuous.Diagnostics.Seams == 0,
        "Unbroken PCM stays contiguous at full gain despite uneven callback arrivals");

    var seam = new MicrophonePlayoutBuffer(format, clock);
    seam.Write(new(constant(10, 8000)), 0, false, false);
    seam.Write(new(constant(10, 12000)), 18, false, true);
    var smoothed = read(seam, 20);
    Check(smoothed[7] == 8000 && smoothed[8] == 8000 && smoothed[9] == 0 &&
        smoothed[10] == 0 && smoothed[11] == 12000 && seam.Diagnostics.Seams == 1,
        "An SDK gap fades the seam without clearing valid queued audio");

    var restart = new MicrophonePlayoutBuffer(format, clock);
    restart.Write(new(constant(10, 8000)), 0, false, false);
    var drained = read(restart, 30);
    restart.Write(new(constant(10, 12000)), 10, false, false);
    var recovered = read(restart, 110);
    Check(drained[8] == 8000 && drained[9] == 0 &&
        recovered[..101].All(sample => sample == 0) && recovered[101] == 12000 &&
        restart.Diagnostics.Rebuffered == 1, "An underrun gets a new pre-roll and fades back in");

    var reset = new MicrophonePlayoutBuffer(format, clock);
    reset.Write(new(constant(10, 8000)), 80, false, false);
    reset.Write(new(constant(10, 12000)), 100, true, true);
    var rebased = read(reset, 110);
    Check(rebased[..101].All(sample => sample == 0) && rebased[101] == 12000,
        "A new playback timeline discards samples queued for the old offset or stream");

    var overfull = new MicrophonePlayoutBuffer(format, clock);
    overfull.Write(new(constant(100, 8000)), 100, false, false);
    overfull.Write(new(constant(100, 8000)), 200, false, false);
    bool accepted = overfull.Write(new(constant(10, 12000)), 300, false, false);
    var retainedAudio = read(overfull, 250);
    Check(!accepted && retainedAudio[150] == 8000 && retainedAudio[249] == 8000 && overfull.Diagnostics.Dropped == 1,
        "A full playout buffer rejects the incoming packet without skipping already scheduled audio");
}
await VerifyMicrophonePlayout();

if (args.Length > 0)
{
    if (args.Length > 1) Check(ProductProfile.Current.Edition.ToString() == args[1], "Compiled edition matches requested artifact");
    NativeLibrary.Load(Path.Combine(args[0], "FaceNow.FrameEffects.dll"));
    using (var raw = new ResultFrame(320, 180, 321, Guid.NewGuid()))
    {
        raw.Pixels.Span.Fill(80);
        using var canvas = new FrameCompositor(640, 360).Compose(raw);
        Check(canvas.Width == 640 && canvas.Height == 360 && canvas.Pixels.Span[(180 * 640 + 320) * 4] == 80, "Output canvas fills without stretching or changing center pixels");
        byte[] cn = WatermarkRasterizer.Create(640, 360, "AI 生成"), en = WatermarkRasterizer.Create(640, 360, "AI Generation");
        Check(cn.Where((v, i) => i % 4 == 3).Any(v => v > 0) && !cn.SequenceEqual(en), "Chinese and English artwork rasterized into output pixels");
        Check(canvas.Pixels.Span[..(640 * 70 * 4)].ToArray().Any(v => v != 80), "Readable watermark survives final canvas composition");
        Check(raw.Pixels.Span.ToArray().All(v => v == 80), "Watermark composition does not mutate the result source");
    }
    foreach (var (width, height) in new[] { (90, 160), (100, 100), (90, 120), (120, 90) })
    {
        using var raw = new ResultFrame(width, height, 321, Guid.NewGuid());
        raw.Pixels.Span.Fill(80);
        raw.Pixels.Span[..raw.Stride].Fill(50);
        raw.Pixels.Span[^raw.Stride..].Fill(90);
        using var canvas = new FrameCompositor(width * 4, height * 4).Compose(raw);
        var centerRow = canvas.Pixels.Span.Slice(canvas.Height / 2 * canvas.Stride, canvas.Stride);
        int center = canvas.Width / 2 * 4;
        Check(canvas.Width == width * 4 && canvas.Height == height * 4 &&
            centerRow[0] == 80 && centerRow[^4] == 80 &&
            canvas.Pixels.Span[center] == 50 &&
            canvas.Pixels.Span[(canvas.Height - 1) * canvas.Stride + center] == 90,
            $"{width}×{height} fills the selected output aspect with all edges intact");
    }
    using (var raw = new ResultFrame(160, 90, 321, Guid.NewGuid()))
    {
        raw.Pixels.Span.Fill(80);
        using var canvas = new FrameCompositor(180, 320).Compose(raw);
        var row = canvas.Pixels.Span.Slice(canvas.Height / 2 * canvas.Stride, canvas.Stride);
        var bottom = canvas.Pixels.Span[^canvas.Stride..];
        Check(row[0] == 80 && row[^4] == 80 && bottom[canvas.Width / 2 * 4] == 0,
            "A landscape result fits the portrait canvas with letterboxing");
    }
    string settingsPath = Path.Combine(Path.GetTempPath(), "FaceNow-effects-" + Guid.NewGuid().ToString("N"), "beauty.json");
    var settings = new GenerationEffectsController(settingsPath); int failures = 0;
    var configured = new System.Collections.Concurrent.ConcurrentQueue<RealtimeVideoBeautyOptions?>();
    await using (var binding = new SdkBeautyBinding(settings, options => {
        configured.Enqueue(options); return Task.CompletedTask;
    }, _ => failures++)) {
        await binding.Ready.WaitAsync(TimeSpan.FromSeconds(5));
        Check(configured.TryPeek(out var defaults) && defaults is null, "A fresh session starts with SDK beauty disabled");
        for (int i = 1; i <= 20; i++) settings.Update(new(true, i / 20f, .3f));
        await WaitUntil(() => !settings.IsApplying);
        Check(configured.Last() == new RealtimeVideoBeautyOptions(1, .3f) && configured.Count <= 3, "Slider changes coalesce into SDK configuration");
        settings.Update(new(false, 1, .3f)); await WaitUntil(() => configured.Last() is null);
        Check(configured.Last() is null, "Disabling beauty passes null to the SDK");
    }
    int calls = 0; settings.Update(new(true));
    await using (var binding = new SdkBeautyBinding(settings, options => {
        Interlocked.Increment(ref calls);
        return options is null ? Task.CompletedTask : Task.FromException(new IOException("Synthetic SDK configuration failure"));
    }, _ => Interlocked.Increment(ref failures))) {
        await WaitUntil(() => !settings.Settings.Enabled && failures == 1);
        await Task.Delay(250);
        Check(failures == 1 && calls <= 3, "SDK configuration failure disables only beauty without repeated retries");
    }
    settings.Update(new(true, .7f, .2f));
    int stopFailures = 0;
    await using (var binding = new SdkBeautyBinding(settings, options => {
        return Task.FromException(new ObjectDisposedException("Closed SDK session"));
    }, _ => stopFailures++)) {
        await binding.Ready.WaitAsync(TimeSpan.FromSeconds(5));
    }
    Check(settings.Settings.Enabled && settings.Settings.Smoothness == .7f && stopFailures == 0,
        "Closing a session preserves saved beauty preferences without a failure notice");
    await settings.FlushAsync();
    Check(new GenerationEffectsController(settingsPath).Settings == settings.Settings, "Only the latest beauty settings survive persistence");
    Directory.Delete(Path.GetDirectoryName(settingsPath)!, true);
    string leasePath = Path.Combine(Path.GetTempPath(), "FaceNow-producer-" + Guid.NewGuid().ToString("N"));
    using (var lease = CameraProducerLease.Acquire(leasePath))
    {
        try { using var competing = CameraProducerLease.Acquire(leasePath); throw new Exception("Concurrent producer allowed"); }
        catch (InvalidOperationException) { Check(true, "Regional apps cannot concurrently publish to their shared camera"); }
    }
    using (var recovered = CameraProducerLease.Acquire(leasePath)) Check(true, "Producer lease recovers after its owner exits");
    Directory.Delete(leasePath, true);

}
Console.WriteLine($"{passed} media/edition checks passed; no account, camera or cloud session used.");

static async Task WaitUntil(Func<bool> ready) {
    var deadline = DateTime.UtcNow.AddSeconds(5);
    while (!ready()) { if (DateTime.UtcNow >= deadline) throw new TimeoutException("SDK preference binding timed out"); await Task.Delay(10); }
}

sealed class TestPacket : IDisposable
{
    internal bool Disposed { get; private set; }
    public void Dispose() => Disposed = true;
}


sealed class PlayoutTestClock : TimeProvider
{
    public long Timestamp;
    public override long TimestampFrequency => 1000;
    public override long GetTimestamp() => Timestamp;
}
