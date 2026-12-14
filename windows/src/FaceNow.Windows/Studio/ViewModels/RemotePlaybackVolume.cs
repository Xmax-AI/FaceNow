//
//  RemotePlaybackVolume.cs
//  FaceNow
//

namespace FaceNow.Windows.Studio.ViewModels;

/// <summary>UI-thread playback control for one SDK session.</summary>
internal sealed class RemotePlaybackVolume(Func<Task<float>> read, Func<float, Task> write)
{
    private int revision;
    private bool generationStarted, writing;
    private int? applied;

    internal int? Percent { get; private set; }

    internal Task BeginGenerationAsync(bool usesVideoFile)
    {
        // Reconnecting or changing the reference may repeat the same state notifications.
        if (generationStarted)
            return Task.CompletedTask;
        generationStarted = true;
        return SetAsync(usesVideoFile ? 100 : 0);
    }

    internal async Task RefreshAsync()
    {
        if (writing)
            return;
        int current = ++revision;
        float volume = await read();
        if (current == revision)
            Percent = applied = (int)Math.Round(Math.Clamp(volume, 0f, 1f) * 100);
    }

    internal async Task SetAsync(int percent)
    {
        ++revision;
        Percent = Math.Clamp(percent, 0, 100);
        if (writing)
            return;

        // SDK calls may finish out of order. While one is in flight, retain only the latest drag position.
        writing = true;
        try
        {
            while (Percent is int target && target != applied)
            {
                await write(target / 100f);
                applied = target;
            }
        }
        catch
        {
            Percent = applied;
            throw;
        }
        finally
        {
            writing = false;
        }
    }
}
