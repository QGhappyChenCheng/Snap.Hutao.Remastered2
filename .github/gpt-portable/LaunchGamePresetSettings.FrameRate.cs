// Licensed under the MIT license.

using Snap.Hutao.Remastered.Service.Game.Launching.Handler;

namespace Snap.Hutao.Remastered.Service.Game.Preset;

// Keep missing members of old presets on the same defaults as a fresh profile.
// Explicit opt-ins survive a round trip through the serializer.
public sealed partial class LaunchGamePresetSettings
{
    public bool IsSetFieldOfViewEnabled { get; set; }

    public bool DisablePlayerPerspective { get; set; }

    public bool IsSetTargetFrameRateEnabled { get; set; } = true;

    public int TargetFps
    {
        get;
        set => field = FpsUnlockerStateFormatter.ClampFps(value);
    } = FpsUnlockerStateFormatter.DefaultFps;

    public bool IsBackgroundFrameRateEnabled { get; set; }

    public int BackgroundTargetFps
    {
        get;
        set => field = FpsUnlockerStateFormatter.ClampFps(value);
    } = FpsUnlockerStateFormatter.MinFps;
}
