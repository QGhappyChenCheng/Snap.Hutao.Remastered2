// Licensed under the MIT license.

using System.Text.Json.Serialization;
using Snap.Hutao.Remastered.Service.Game.Launching.Handler;

namespace Snap.Hutao.Remastered.Service.Game.Preset;

public sealed partial class LaunchGamePresetSettings : IJsonOnDeserializing, IJsonOnDeserialized
{
    // Old JSON has no marker. Read both values before applying the old master
    // rule, independent of member ordering. All newly written presets opt out
    // of the migration, including FPS-on / master-off configurations.
    public bool HasIndependentFrameRateSwitch { get; set; } = true;

    public bool IsIslandEnabled { get; set; }

    public bool IsSetFieldOfViewEnabled { get; set; }

    public bool DisablePlayerPerspective { get; set; }

    public bool IsSetTargetFrameRateEnabled { get; set; }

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

    void IJsonOnDeserializing.OnDeserializing()
    {
        HasIndependentFrameRateSwitch = false;
        IsSetTargetFrameRateEnabled = true;
    }

    void IJsonOnDeserialized.OnDeserialized()
    {
        if (!HasIndependentFrameRateSwitch)
        {
            IsSetTargetFrameRateEnabled = FrameRatePreference.FromPrevious(IsIslandEnabled, IsSetTargetFrameRateEnabled);
            HasIndependentFrameRateSwitch = true;
        }
    }
}
