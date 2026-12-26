// Licensed under the MIT license.

using Snap.Hutao.Remastered.Core;
using Snap.Hutao.Remastered.Core.LifeCycle.Startup;
using Snap.Hutao.Remastered.Core.Setting;
using System.IO;

namespace Snap.Hutao.Remastered.Test.RuntimeBehavior;

[TestClass]
[DoNotParallelize]
public sealed class AdministratorStartupTest
{
    [TestCleanup]
    public void Cleanup()
    {
        LocalSetting.Values.Remove(SettingKeys.AutoRestartAsAdmin);
    }

    [TestMethod]
    public void FreshStartupRequestsConsentOnlyWhenNotAlreadyElevated()
    {
        LocalSetting.Values.Remove(SettingKeys.AutoRestartAsAdmin);
        Assert.IsTrue(AdministratorRestart.IsEnabled);
        Assert.IsTrue(AdministratorRestart.ShouldRestart(false));
        Assert.IsFalse(AdministratorRestart.ShouldRestart(true));
    }

    [TestMethod]
    public void SavedAdminChoiceSurvivesRestartAndCanBeChanged()
    {
        LocalSetting.Set(SettingKeys.AutoRestartAsAdmin, false);
        Assert.IsFalse(AdministratorRestart.IsEnabled);
        Assert.IsFalse(AdministratorRestart.ShouldRestart(false));
        Assert.IsFalse(AdministratorRestart.ShouldRestart(true));
        LocalSetting.Set(SettingKeys.AutoRestartAsAdmin, true);
        Assert.IsTrue(AdministratorRestart.ShouldRestart(false));
        Assert.IsFalse(AdministratorRestart.ShouldRestart(true));
    }

    [TestMethod]
    public void UnreadableSettingDoesNotTriggerElevation()
    {
        LocalSetting.Values[SettingKeys.AutoRestartAsAdmin] = new object();
        Assert.IsFalse(AdministratorRestart.ShouldRestart(false));
    }

    [TestMethod]
    public void ElevatedRestartRecoversOnlyItsOwnPortableProfile()
    {
        DirectoryInfo root = Directory.CreateTempSubdirectory("Hutao portable ");
        try
        {
            string executable = Path.Combine(root.FullName, "App", "Snap.Hutao.Remastered.exe");
            string profile = Path.Combine(root.FullName, "Snap.Hutao.Data");
            string custom = Path.Combine(root.FullName, "Custom Profile");
            File.WriteAllText(Path.Combine(root.FullName, "Snap.Hutao.Portable.exe"), "");
            File.WriteAllText(Path.Combine(root.FullName, "portable-version.txt"), "0.2.8.261226");
            Assert.IsNull(PortableProfile.Resolve(null, executable));
            Directory.CreateDirectory(profile);
            Assert.AreEqual(profile, PortableProfile.Resolve(null, executable));
            Assert.AreEqual(profile, PortableProfile.Resolve(" ", executable));
            Assert.AreEqual(custom, PortableProfile.Resolve(custom + Path.DirectorySeparatorChar, executable));
            Assert.IsNull(PortableProfile.Resolve(null, Path.Combine(root.FullName, "Other", "Snap.Hutao.Remastered.exe")));
            Assert.IsNull(PortableProfile.Resolve(null, Path.Combine(root.FullName, "App", "Other.exe")));
            Assert.IsNull(PortableProfile.Resolve(null, Path.Combine("App", "Snap.Hutao.Remastered.exe")));
            Assert.IsNull(PortableProfile.Resolve(null, null));
            File.Delete(Path.Combine(root.FullName, "Snap.Hutao.Portable.exe"));
            Assert.IsNull(PortableProfile.Resolve(null, executable));
            File.WriteAllText(Path.Combine(root.FullName, "Snap.Hutao.Portable.exe"), "");
            File.Delete(Path.Combine(root.FullName, "portable-version.txt"));
            Assert.IsNull(PortableProfile.Resolve(null, executable));
        }
        finally
        {
            root.Delete(true);
        }
    }

    [TestMethod]
    public void RelativeProfileOverrideIsRejected()
    {
        Assert.ThrowsExactly<ArgumentException>(() => PortableProfile.Resolve("relative", null));
    }
}
