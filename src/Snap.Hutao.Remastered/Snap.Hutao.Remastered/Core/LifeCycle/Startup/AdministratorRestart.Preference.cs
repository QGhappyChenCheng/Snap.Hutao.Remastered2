// Licensed under the MIT license.

using Snap.Hutao.Remastered.Core.Setting;

namespace Snap.Hutao.Remastered.Core.LifeCycle.Startup;

internal static partial class AdministratorRestart
{
    // Bootstrap runs before SQLite. Use this same value when the settings
    // page has no database entry yet, including an explicit local opt-out.
    public static bool IsEnabled
    {
        get
        {
            try
            {
                return LocalSetting.Get(SettingKeys.AutoRestartAsAdmin, true);
            }
            catch
            {
                // A settings failure is not permission to elevate.
                return false;
            }
        }
    }

    internal static bool ShouldRestart(bool isElevated)
    {
        return !isElevated && IsEnabled;
    }
}
