// Licensed under the MIT license.

namespace Snap.Hutao.Remastered.Service.Game.Launching.Handler;

public static class FrameRatePreference
{
    // Used only for profiles and presets written before the separate FPS switch.
    public static bool FromPrevious(bool masterEnabled, bool frameRateEnabled)
    {
        return masterEnabled && frameRateEnabled;
    }
}
