// Licensed under the MIT license.

using Snap.Hutao.Remastered.Core.Property;
using Snap.Hutao.Remastered.Core.Setting;
using Snap.Hutao.Remastered.Service.Game.Launching.Handler;

namespace Snap.Hutao.Remastered.Service.Game;

public sealed partial class LaunchOptions
{
    // Initialize both properties together. This snapshots the old effective
    // preference before the user or a preset can change either switch.
    private System.Threading.Lock SwitchesLock { get; } = new();

    [field: MaybeNull]
    private LaunchSwitches Switches
    {
        get
        {
            lock (SwitchesLock)
            {
                return field ??= ReadSwitches();
            }
        }
    }

    public IObservableProperty<bool> IsIslandEnabled { get => Switches.Island; }

    public IObservableProperty<bool> IsSetTargetFrameRateEnabled { get => Switches.FrameRate; }

    public bool UsesExternalFpsUnlocker { get => IsSetTargetFrameRateEnabled.Value; }

    private LaunchSwitches ReadSwitches()
    {
        IObservableProperty<bool> island = CreateProperty(SettingKeys.LaunchIsIslandEnabled, false);
        IObservableProperty<string?> stored = CreateProperty(SettingKeys.LaunchIndependentFrameRateEnabled);
        if (stored.Value is null)
        {
            // Prior releases defaulted the FPS child to true under a disabled
            // master. Persist once, including false, and leave the old key intact.
            string? child = CreateProperty(SettingKeys.LaunchIsSetTargetFrameRateEnabled).Value;
            bool enabled = FrameRatePreference.FromPrevious(island.Value, child is null || (bool.TryParse(child, out bool value) && value));
            stored.Value = enabled ? bool.TrueString : bool.FalseString;
        }

        return new(island, CreateProperty(SettingKeys.LaunchIndependentFrameRateEnabled, false));
    }

    private sealed record LaunchSwitches(IObservableProperty<bool> Island, IObservableProperty<bool> FrameRate);
}
